#import <SettingsImport/SettingsImport.h>
#import <sqlite3.h>
#import <test/jail.h>

static NSURL* url (test::jail_t const& jail, char const* path) { return [NSURL fileURLWithPath:[NSString stringWithUTF8String:jail.path(path).c_str()]]; }
static bool exists (test::jail_t const& jail, char const* path) { return [NSFileManager.defaultManager fileExistsAtPath:url(jail, path).path]; }

void test_copies_settings_and_bundles ()
{
	test::jail_t jail;
	jail.set_content("TextMate/Global.tmProperties", "tabSize = 2\n");
	jail.set_content("TextMate/Managed/Bundles/Lua.tmbundle/info.plist", "lua");
	jail.set_content("TextMate/Managed/LocalIndex.plist", "index");
	jail.set_content("TextMate/Bundles/Lua.tmbundle/info.plist", "delta");
	jail.set_content("TextMate/Bundles/Mine.tmbundle/info.plist", "mine");

	NSError* error;
	OAK_ASSERT(CopySupportFolder(url(jail, "TextMate"), url(jail, "New"), nil, &error));
	OAK_ASSERT_EQ(path::content(jail.path("New/Global.tmProperties")), "tabSize = 2\n");
	OAK_ASSERT_EQ(path::content(jail.path("New/Bundles/Mine.tmbundle/info.plist")), "mine");
	OAK_ASSERT_EQ(path::content(jail.path("New/Managed/LocalIndex.plist")), "index");
	OAK_ASSERT_EQ(CountBundles(url(jail, "New")), 2);

	// The original stays, and nothing temporary is left
	OAK_ASSERT_EQ(path::content(jail.path("TextMate/Global.tmProperties")), "tabSize = 2\n");
	OAK_ASSERT_EQ([NSFileManager.defaultManager contentsOfDirectoryAtPath:url(jail, "").path error:nil].count, 2);
}

void test_leaves_out_session_and_ruby ()
{
	test::jail_t jail;
	jail.set_content("TextMate/Global.tmProperties", "");
	jail.set_content("TextMate/Session/Info.plist", "session");
	jail.set_content("TextMate/Session-backup/Info.plist", "session");
	jail.set_content("TextMate/Ruby/1.8.7/bin/ruby", "ruby");

	OAK_ASSERT(CopySupportFolder(url(jail, "TextMate"), url(jail, "New"), nil, nullptr));
	OAK_ASSERT(exists(jail, "New/Global.tmProperties"));
	OAK_ASSERT(!exists(jail, "New/Session"));
	OAK_ASSERT(!exists(jail, "New/Session-backup"));
	OAK_ASSERT(!exists(jail, "New/Ruby"));
}

void test_copies_database_that_is_in_use ()
{
	test::jail_t jail;
	jail.set_content("TextMate/broken.db", "this is not a database, but it must not stop the rest");

	sqlite3* db = nullptr;
	OAK_ASSERT_EQ(sqlite3_open(jail.path("TextMate/history.db").c_str(), &db), SQLITE_OK);
	OAK_ASSERT_EQ(sqlite3_exec(db, "PRAGMA journal_mode = wal; CREATE TABLE t (s TEXT); INSERT INTO t VALUES ('one'), ('two');", nullptr, nullptr, nullptr), SQLITE_OK);

	OAK_ASSERT(CopySupportFolder(url(jail, "TextMate"), url(jail, "New"), nil, nullptr));
	OAK_ASSERT(!exists(jail, "New/broken.db"));
	sqlite3_close(db);

	sqlite3* copy = nullptr;
	sqlite3_stmt* stmt = nullptr;
	OAK_ASSERT_EQ(sqlite3_open(jail.path("New/history.db").c_str(), &copy), SQLITE_OK);
	OAK_ASSERT_EQ(sqlite3_prepare_v2(copy, "SELECT COUNT(*) FROM t", -1, &stmt, nullptr), SQLITE_OK);
	OAK_ASSERT_EQ(sqlite3_step(stmt), SQLITE_ROW);
	OAK_ASSERT_EQ(sqlite3_column_int(stmt, 0), 2);
	sqlite3_finalize(stmt);
	sqlite3_close(copy);
}

void test_skips_downloaded_bundles_that_are_shipped ()
{
	auto info = [](char const* uuid){ return std::string("<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict><key>uuid</key><string>") + uuid + "</string></dict></plist>"; };

	test::jail_t jail;
	jail.set_content("TextMate/Managed/Bundles/Ruby.tmbundle/info.plist", info("467B298F-6227-11D9-BFB1-000D93589AF6"));
	jail.set_content("TextMate/Managed/Bundles/Lua.tmbundle/info.plist",  info("93017347-DFBE-456F-88EF-AF19B73BA0CB"));
	jail.set_content("TextMate/Bundles/Ruby.tmbundle/info.plist",         info("467B298F-6227-11D9-BFB1-000D93589AF6")); // the user’s changes
	jail.set_content("App/Ruby (renamed).tmbundle/info.plist",            info("467b298f-6227-11d9-bfb1-000d93589af6"));

	OAK_ASSERT(CopySupportFolder(url(jail, "TextMate"), url(jail, "New"), url(jail, "App"), nullptr));
	OAK_ASSERT(!exists(jail, "New/Managed/Bundles/Ruby.tmbundle"));
	OAK_ASSERT(exists(jail, "New/Managed/Bundles/Lua.tmbundle"));
	OAK_ASSERT(exists(jail, "New/Bundles/Ruby.tmbundle"));
	OAK_ASSERT(exists(jail, "TextMate/Managed/Bundles/Ruby.tmbundle"));
}

void test_failure_leaves_nothing_behind ()
{
	test::jail_t jail;
	jail.set_content("TextMate/Global.tmProperties", "new");
	jail.set_content("Existing/Global.tmProperties", "old");

	NSError* error;
	OAK_ASSERT(!CopySupportFolder(url(jail, "TextMate"), url(jail, "Existing"), nil, &error));
	OAK_ASSERT(error != nil);
	OAK_ASSERT_EQ(path::content(jail.path("Existing/Global.tmProperties")), "old");
	OAK_ASSERT_EQ([NSFileManager.defaultManager contentsOfDirectoryAtPath:url(jail, "").path error:nil].count, 2);
}

void test_preferences ()
{
	NSDictionary* res = ImportablePreferences(@{
		@"universalThemeUUID": @"A", @"environmentVariables": @[ @{ @"name": @"PATH" } ],
		@"mateInstallPath": @"/usr/local/bin/mate", @"mateInstallVersion": @"2.13", @"rmateServerPort": @"52698",
	});
	OAK_ASSERT_EQ(res.count, 2);
	OAK_ASSERT([res[@"universalThemeUUID"] isEqual:@"A"]);
	OAK_ASSERT([res[@"environmentVariables"] count] == 1);
}
