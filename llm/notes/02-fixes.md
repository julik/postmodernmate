# Fixes

One commit each, on top of `db91af2f` from aaron-goody.

## Build

- **The base did not build.** Its last commit ("add a GUI for .tm_properties
  called Editor Settings") uses `Frameworks/EditorSettings` and
  `settings/src/properties_file.h`, but does not contain them. Reverted. If the
  missing files turn up in the base, revert the revert.
- **Cap'n Proto 1.5.0 → 1.6.1.** Generated code only compiles against the same
  version as Homebrew's `capnp`. The vendored copy had no local changes, so the
  same files were taken from the `v1.6.1` tag. Expect this again whenever
  Homebrew updates `capnp`.
- **macOS 15 minimum** (`APP_MIN_OS`), also for the Quick Look extensions, which
  had their own setting.
- **Updates disabled.** Sparkle pointed at aaron-goody's releases and would have
  replaced this fork with them.

## Ruby

- **Embedded Ruby 4.0.10 → 4.1.0**, in `bin/build_ruby`, checksum from the
  release announcement.
- **Tests run on the embedded Ruby.** They used whichever `ruby` was first in
  `PATH`, so they could pass on a version that is not shipped. Files now also
  run in parallel (`TM_TEST_JOBS`).
- **`codecompletion.rb`** (Bundle Support; no shipped bundle uses it, but it is
  API for others):
  - `Array#to_s` was used to join. Since Ruby 1.9 it is `inspect`, so a list of
    `:select` patterns became one character class, and the word before the caret
    was compared as `["word"]`.
  - It modified the strings passed to it, which fails for frozen ones.
  - Without `:select`, it called `gsub!(nil, …)`.
  - Upstream's tests for it had been dropped when it was vendored. They are back
    in `test_codecompletion.rb`, with upstream's expected values.
- **PostgreSQL `crypt` authentication removed** from the SQL bundle.
  `String#crypt` goes away in Ruby 4.2, and servers stopped using it with 8.4.
  It now reports an unsupported authentication type.
- **`REMOVED_APIS`** in the test helper also covers `String#crypt`,
  `ruby2_keywords`, `ObjectSpace._id2ref`, `net/ftp` and `net/pop`.

## Tests that depended on the machine

The code was right in all of these:

- `test_shell_script`: assumed that the login shell is zsh. With `SHELL` unset,
  macOS's `sh` sets it from the user's account.
- `test_todo`: expected `_` in the temporary directory's path not to be
  percent-encoded.
- `test_property_list`: `plutil -lint` puts parentheses around its message on
  newer systems, but not on macOS 15.

## Blank window from Push, Fetch, Pull and Show Stash (2026-12-27)

Without a remote (or a stash), or after Cancel in the dialog, these Git commands
ended silently and left an empty window: `TextMate::UI.request_item` with a block
raises `SystemExit`. TextMate's bundle does the same. They now say why, through
`pick_item` and `finish_with` in `tmvc/lib/application_controller.rb`.

Not the cause, though it is in the log every time: WebKit's
`loadResourceSynchronously: failed calling tryLoadingSynchronouslyUsingURLSchemeHandler
(error=0)`. Synchronous `TextMate.system()` works regardless.

## Markdown editing: GitHub's syntax, one font

- Font: the Themes bundle set Baskerville for `markup.heading` and Courier for `markup.raw.block` in every theme. Removed, so Textile lost them too. IDLE had no colors for markup and got some; the other themes are unchanged, and several have none (e.g. Amy, LAZY, iPlastic).
- Grammar: fenced code, tables, task lists, `1)` lists, strikethrough, footnotes, alerts. Headings need a space (`#tag` is text), `_` inside a word is not emphasis. Bare links were already handled by Hyperlink Helper.
- Tables without leading pipes: only the delimiter row is recognized; the parser sees one line at a time.
- Fenced code uses the grammars of the other bundles, one rule per language in `raw_fenced`. Not C, C++, Objective-C and Apache: they include `$base`, which is the outermost grammar, so Markdown would apply inside braces. Loading them all costs about 0.1 s per Markdown document.
- Unclosed code in a fence (`foo("`) used to keep its colors past the closing fence, as `parse()` checks `while` patterns only down to the first begin/end rule on the stack. The rule key `applyWhileToContent = 1` (ours, TextMate ignores it) ends a rule with everything opened inside it. Opt-in, as doing it for all rules would e.g. end multi-paragraph HTML comments at blank lines.
- Tests parse with `gtm`, which uses the app's parser. `@gtm` in `ruby_test_deps` has it built first; that lookup in `bin/rave` never worked for the other helpers (`cmark-gfm`, `par`) either, because target names end in `/release`.

## Markdown Preview: GitHub's look, alerts, Mermaid

- The command writes its own page (`Support/preview/`), not `TextMate::HTMLOutput`, whose web themes ignore dark mode; the theme menu is gone from this preview. cmark-gfm does tables, task lists, strikethrough, autolinks and footnotes; the command turns `> [!NOTE]` etc. into alerts.
- `vendor/pele` (Mermaid, by kepano) and `vendor/highlight.js` are unmodified and pinned, see their READMEs; they load only when a document needs them.
- A refresh rewrites the page in the same window, so `preview.js` must not declare top-level `const`/`let`. `<base>` points at the document, so `preview.js` handles `#…` links itself.

## Bundles → Reload Bundles

- Bundles reload by themselves. The menu item is for what that misses: a file changed twice within a second (the cache compares whole seconds), and grammars included by the grammar of an open document (`grammar_t::bundles_did_change` only compares its own).
- `plist::cache_t::clear` keeps the FSEvents ids, else changes made while the app isn't running would be missed at the next launch.
