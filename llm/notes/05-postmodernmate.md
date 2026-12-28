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

## Settings from TextMate

`Frameworks/SettingsImport`: without a support folder and without preferences
(a first launch), the app copies TextMate's and says so in an alert. To do it again,
quit, delete `~/Library/Application Support/PostmodernMate` and run
`defaults delete com.stanquette.PostmodernMate`. Left out:

- `mateInstallPath`, `mateInstallVersion`: we would manage TextMate's `mate`.
- `rmateServerPort`: they can't share a port.
- `Session*`: both apps would open and autosave the same documents.
- `Ruby`: TextMate's own Ruby 1.8. We keep gems in a folder of that name.
- Downloaded bundles that we ship. Ours take precedence, they would be dead weight.

Databases are copied with SQLite's backup API, as TextMate may be running.

A first launch was run with the real settings (2026-12-27): alert shown once, both databases
intact, no file or preference of TextMate changed.

## Bundles

The app ships julik's bundle set, all 39 that were installed in TextMate, in
`Applications/TextMate/support/Bundles`. 32 came with the base, already ported. Added from
the copies TextMate had downloaded, and ported to Ruby 4.1: AppleScript, Docker,
iCalendar, Lua, Tabular, Textile and YAML. The base dropped three commands of the
32: Google Calculator (Math), svnmerge.py (Subversion) and Update Notification (TextMate).

Changed in the seven, beyond the port:

- AppleScript: Run and Compile share `Support/lib/applescript_error.rb`; error
  positions count characters, not bytes. The Script Editor commands pass text as an
  argument and no longer lose non-MacRoman characters. Dead links point to Apple's archive.
- Lua: finds Homebrew's `lua` and `luac`; Run Script (Terminal) honours `TM_TERMINAL`.
  Check Syntax no longer prints a literal `${TM_LUAC:-luac}`, and also finds the error line
  when `luac` reports itself with its full path.
- Textile: RedCloth 3.0.4 closed nested lists in the wrong order and mangled `\1` in text.
- YAML: Convert to Ruby no longer creates arbitrary objects from the document; Add list
  item escapes `$`; Sort Keys copes with a missing final newline.

`BundlesTest::RunCommand` in `tests/bundles/helper.rb` runs a command as the app does,
with stubs for programs such as `open`.

## Icon

`Applications/TextMate/AppIcon/generate_app_icon.py` draws it: a cog and a
silver pen on plum, without a rim, which made it look small in the Dock. It is
modelled on an older TextMate-style icon julik likes, but drawn from scratch.
Few, large shapes: versions with a pattern, and with faint lines of code behind the
cog, were noise. (Until 2026-12-28 it was a tablet with a broken pediment.)

The script also writes `DocumentIcons/cog.svg`, which the document icons use. Their
labels are filename extensions, one per icon, in `DocumentIcons.docicons`.
They are set in Monaco, off-black, from 128 pixels up. Core Graphics shadows ignore
the current transformation, so their offset and blur are scaled by hand.

The Dock caches icons. If it shows an old one after a rebuild: `killall Dock`.

## Working on bundles

`bin/bundles` links a bundle from the checkout into the user's `Bundles` folder,
which comes before the bundles in the app. The app follows the link and watches
the target, so this needed no change in the app. Bundle Support and Mail contain
tools that the build puts there (`files @… "SharedSupport/Bundles/…"` in
`default.rave`), so for those it makes a folder of links, with the tools taken from
the app. Run `edit` again after adding a file next to such a tool.

Linked bundles are whatever is checked out: switching branches changes them too.
