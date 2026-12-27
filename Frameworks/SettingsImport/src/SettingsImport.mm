#import "SettingsImport.h"
#import <sqlite3.h>

static NSString* const kTextMateIdentifier = @"com.macromates.TextMate"; // The one reference to it that bin/check_identity allows
static NSString* const kTextMateName       = @"TextMate";

static BOOL didImport;
static NSUInteger numberOfBundles;
static NSError* importError;

NSDictionary* ImportablePreferences (NSDictionary* preferences)
{
	NSMutableDictionary* res = [preferences mutableCopy];
	[res removeObjectsForKeys:@[
		@"mateInstallPath", @"mateInstallVersion", // we would update, and offer to uninstall, TextMate’s mate
		@"rmateServerPort",                        // both can’t listen on the same port
	]];
	return res;
}

static BOOL ShouldCopy (NSString* name)
{
	// Session: both apps would open, and autosave, the same documents.
	// Ruby: TextMate’s own (1.8, for Intel); ours keeps gems in a folder of that name.
	return ![name hasPrefix:@"Session"] && ![name isEqualToString:@"Ruby"] && ![name isEqualToString:@".DS_Store"];
}

// TextMate may be running, a plain copy could then catch a database halfway through a change
static BOOL CopyDatabase (NSURL* source, NSURL* destination)
{
	sqlite3* src = nullptr;
	sqlite3* dst = nullptr;
	int rc = sqlite3_open_v2(source.fileSystemRepresentation, &src, SQLITE_OPEN_READONLY, nullptr);
	if(rc == SQLITE_OK)
		rc = sqlite3_open(destination.fileSystemRepresentation, &dst);
	if(rc == SQLITE_OK)
	{
		sqlite3_busy_timeout(src, 2000);
		if(sqlite3_backup* backup = sqlite3_backup_init(dst, "main", src, "main"))
		{
			sqlite3_backup_step(backup, -1);
			rc = sqlite3_backup_finish(backup);
		}
		else
		{
			rc = sqlite3_errcode(dst);
		}
	}
	sqlite3_close(src);
	sqlite3_close(dst);
	return rc == SQLITE_OK;
}

static NSDictionary<NSString*, NSURL*>* BundlesByUUID (NSURL* folder)
{
	NSMutableDictionary* res = [NSMutableDictionary dictionary];
	for(NSURL* url in [NSFileManager.defaultManager contentsOfDirectoryAtURL:folder includingPropertiesForKeys:nil options:0 error:nil])
	{
		if([url.pathExtension.lowercaseString isEqualToString:@"tmbundle"])
		{
			if(NSString* uuid = [NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"info.plist"] error:nil][@"uuid"])
				res[uuid.uppercaseString] = url;
		}
	}
	return res;
}

BOOL CopySupportFolder (NSURL* source, NSURL* destination, NSURL* shippedBundles, NSError** error)
{
	NSFileManager* fm = NSFileManager.defaultManager;

	NSArray<NSURL*>* items = [fm contentsOfDirectoryAtURL:source includingPropertiesForKeys:nil options:0 error:error];
	if(!items)
		return NO;

	NSURL* temporary = [destination.URLByDeletingLastPathComponent URLByAppendingPathComponent:[NSString stringWithFormat:@".%@.%@", destination.lastPathComponent, NSUUID.UUID.UUIDString] isDirectory:YES];
	BOOL ok = [fm createDirectoryAtURL:temporary withIntermediateDirectories:YES attributes:nil error:error];
	for(NSURL* item in items)
	{
		NSString* name = item.lastPathComponent;
		if(!ok)
			break;
		if(!ShouldCopy(name) || [name hasSuffix:@".db-wal"] || [name hasSuffix:@".db-shm"] || [name hasSuffix:@".db-journal"])
			continue;

		NSURL* target = [temporary URLByAppendingPathComponent:name];
		if([name.pathExtension isEqualToString:@"db"])
		{
			// Clipboard history and recent projects: start with empty ones rather than fail
			if(!CopyDatabase(item, target))
			{
				os_log_error(OS_LOG_DEFAULT, "Unable to copy database ‘%{public}@’", item.path);
				[fm removeItemAtURL:target error:nil];
			}
		}
		else
		{
			ok = [fm copyItemAtURL:item toURL:target error:error];
		}
	}

	if(ok && shippedBundles)
	{
		NSDictionary* downloaded = BundlesByUUID([temporary URLByAppendingPathComponent:@"Managed/Bundles"]);
		for(NSString* uuid in BundlesByUUID(shippedBundles))
		{
			if(NSURL* url = downloaded[uuid])
				[fm removeItemAtURL:url error:nil];
		}
	}

	ok = ok && [fm moveItemAtURL:temporary toURL:destination error:error];
	if(!ok)
		[fm removeItemAtURL:temporary error:nil];
	return ok;
}

NSUInteger CountBundles (NSURL* supportFolder)
{
	NSMutableSet* names = [NSMutableSet set]; // a changed bundle can be in several of these
	for(NSString* folder in @[ @"Bundles", @"Pristine Copy/Bundles", @"Managed/Bundles" ])
	{
		for(NSString* name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:[supportFolder.path stringByAppendingPathComponent:folder] error:nil])
		{
			if([name.pathExtension.lowercaseString isEqualToString:@"tmbundle"])
				[names addObject:name];
		}
	}
	return names.count;
}

BOOL ImportSettingsFromTextMateOnFirstLaunch ()
{
	NSFileManager* fm        = NSFileManager.defaultManager;
	NSUserDefaults* defaults = NSUserDefaults.standardUserDefaults;

	NSURL* appSupport  = [fm URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
	NSURL* source      = [appSupport URLByAppendingPathComponent:kTextMateName isDirectory:YES];
	NSURL* destination = [appSupport URLByAppendingPathComponent:@APP_NAME isDirectory:YES];

	if([fm fileExistsAtPath:destination.path] || [defaults persistentDomainForName:@APP_IDENTIFIER].count)
		return NO;

	NSDictionary* preferences = [defaults persistentDomainForName:kTextMateIdentifier];
	BOOL hasFolder            = [fm fileExistsAtPath:source.path];
	if(!hasFolder && !preferences.count)
		return NO;

	NSError* error;
	if(hasFolder && !CopySupportFolder(source, destination, [NSBundle.mainBundle.sharedSupportURL URLByAppendingPathComponent:@"Bundles"], &error))
	{
		os_log_error(OS_LOG_DEFAULT, "Unable to copy TextMate’s settings: %{public}@", error);
		importError = error;
		return NO;
	}

	if(preferences.count)
		[defaults setPersistentDomain:ImportablePreferences(preferences) forName:@APP_IDENTIFIER];

	numberOfBundles = CountBundles(destination);
	return didImport = YES;
}

void ShowSettingsImportResult ()
{
	NSAlert* alert = [[NSAlert alloc] init];
	if(didImport)
	{
		NSString* bundles = numberOfBundles == 0 ? @"" : [NSString stringWithFormat:@", %lu bundle%s", numberOfBundles, numberOfBundles == 1 ? "" : "s"];
		alert.messageText     = @"Settings Copied from TextMate";
		alert.informativeText = [NSString stringWithFormat:@"" APP_NAME " had no settings yet, so it copied your preferences%@, recent projects and clipboard history from TextMate. The bundles it comes with are its own.\n\nTextMate itself was not changed. From now on each app has its own settings.", bundles];
	}
	else if(importError)
	{
		alert.alertStyle      = NSAlertStyleWarning;
		alert.messageText     = @"Could Not Copy Settings from TextMate";
		alert.informativeText = [NSString stringWithFormat:@"" APP_NAME " starts with its default settings.\n\n%@", importError.localizedDescription];
	}
	else
	{
		return;
	}
	didImport   = NO;
	importError = nil;
	[alert addButtonWithTitle:@"OK"];
	[alert runModal];
}
