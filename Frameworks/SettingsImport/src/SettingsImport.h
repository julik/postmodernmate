// On the first launch, take over the settings and bundles of TextMate.

// Copies TextMate’s settings if this app has none. Must run before anything
// reads settings. Returns YES if it copied something.
BOOL ImportSettingsFromTextMateOnFirstLaunch ();

// Tells the user what the function above did, if anything.
void ShowSettingsImportResult ();

// ===================
// = Exposed to tests =
// ===================

// The preferences worth copying
NSDictionary* ImportablePreferences (NSDictionary* preferences);

// Copies a support folder to one that does not exist yet or, on error, leaves nothing.
// Downloaded bundles that are also in shippedBundles are skipped: ours would win anyway.
BOOL CopySupportFolder (NSURL* source, NSURL* destination, NSURL* shippedBundles, NSError** error);

NSUInteger CountBundles (NSURL* supportFolder);
