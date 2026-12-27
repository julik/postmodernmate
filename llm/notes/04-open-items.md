# Open items

- **Not checked by eye.** The app was launched, opened a file and ran a command,
  but nobody has looked at its windows yet.
- **Deprecated macOS APIs.** They work on macOS 15 and 26, and only cause
  warnings: `iconForFileType:`, `SecTransform*` (signatures of downloaded
  bundles), `FSEventStreamScheduleWithRunLoop`, `SCNetworkReachability*`,
  `bezeled`, `kUTTypeFileURL`, `setAllowedFileTypes:`. Replacing the FSEvents and
  signature ones changes behavior, so test those with care.
- **Obsolete `@available` checks** for macOS 10.13 to 13.3 can go.
- **Bundles that are not shipped** still come from `api.textmate.org`, unported.
  `ruby18` and `ruby20` run them on Ruby 4.1, which will not work for all. Some
  AppleScript templates use the system's Perl.
- **Vendored rcodetools** (Ruby bundle) is exempt from the source checks.
- **Ruby 4.2** removes `String#crypt`; 4.3 changes `alias` for methods of
  prepended modules and `Object`; 4.4 removes `ruby2_keywords`.
