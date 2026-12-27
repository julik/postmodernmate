# PostmodernMate: a separate app

The fork is called PostmodernMate so that it can run next to TextMate. It is a
personal build, not a competitor (see the README).

`APP_NAME` and `APP_IDENTIFIER` in `default.rave` define the identity. C++ gets
them as string literals (`"Library/Application Support/" APP_NAME`), plists and
entitlements as `${APP_NAME}`. `bin/build_ruby` and some bundle scripts repeat
them. `bin/check_identity` scans the built app for leftovers and is part of
`ninja test`: **after merging from the base, that is what tells you a new
hardcoded path came in.**

Source folders, the ninja target (`TextMate`) and framework names are unchanged
to keep merges small.

## Separate

- Bundle identifier, and with it preferences, caches and the Quick Look extensions.
- Support folder, also for gems of the embedded Ruby.
- `/tmp/com.stanquette.PostmodernMate-«uid».sock`, used by `pmate`.
- The privileged helper for saving protected files: own tool, launchd job, socket
  and authorization right. Shared, the app with the newer version would have
  replaced the other's.
- Keychain items for the license, and crash markers in the temporary folder
  (“skip session restore?”, “move plug-in to Trash?”).
- rmate listens on 52699. When a port is taken it no longer calls `listen()` on
  the unbound socket, which opened a random port. For remote machines:
  `ssh -R 52698:localhost:52699`.

## File types

The `com.macromates.textmate.*` types belong to TextMate, and its bundles are in
that format, so they are *imported* now instead of *exported*. All document
types have `LSHandlerRank` = `Alternate`, including the five that had none
(`public.data`, folders, `*`), which count as `Default`. So PostmodernMate is in
the Open With menu for everything and becomes the default for nothing by itself.

## URLs

Only `pmate://` is registered. Links that bundles print are still `txmt://`,
which keeps other people's bundles working. The HTML output window handles those
itself, so they never reach TextMate. A `txmt://` link clicked elsewhere, for example
in a page opened in a browser, goes to TextMate. `open -b
com.stanquette.PostmodernMate 'txmt://open?…'` works too.

## Bundle commands

- `TM_MATE` is `pmate`. A bare `mate` would find TextMate's in `/usr/local/bin`,
  so `Support/shared/override`, which only has a `mate` that calls `TM_MATE`, is
  first in `PATH`.
- `tell app "TextMate"` and `open -a TextMate` in shipped bundles now use
  `TM_APP_IDENTIFIER` and `TM_MATE`. Your own bundles that do this still
  reach TextMate.
- `test_own_app.rb` covers these.

## Crash reports

The app sent crash reports, with the user's full name, to MacroMates by default.
It no longer does, and the settings for it are gone. macOS keeps the reports in
`~/Library/Logs/DiagnosticReports`.

## Shared on purpose

`.tm_properties` files, `TM_*` variables, the JavaScript object `TextMate`, and
the extended attributes with caret position and bookmarks
(`com.macromates.selectionRange` etc.), so a file opens where the other app left it.

## Verified (2026-12-27)

Run next to a running TextMate 2.0.23: `pmate`, a `pmate://` link and `open -b`
with a `txmt://` link each opened their file in PostmodernMate, commands got its own
`mate`, gem folder and identifier, and AppleScript reached it. No file, socket or
preference of TextMate changed, and the default apps for 12 file types, folders
and `txmt://` stayed the same.

Settings are not carried over from TextMate. If you copy its preferences, leave
out `mateInstallPath` and `mateInstallVersion`: they make PostmodernMate manage
TextMate's `mate`.

## Icon

`Applications/TextMate/AppIcon/generate_app_icon.py` draws it: a writing tablet
with the broken pediment of the AT&T Building, and a pen that is a fluted column.
Few, large shapes on a plain background: a first version with a Memphis pattern
and black outlines was noise at Dock size. No artwork of TextMate is in it.

The Dock caches icons. If it shows an old one after a rebuild: `killall Dock`.
