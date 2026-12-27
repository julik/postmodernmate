# PostmodernMate

A fork of [aaron-goody/textmate](https://github.com/aaron-goody/textmate), which is a modernized
[textmate/textmate](https://github.com/textmate/textmate).

## This is a personal fork

I made this for myself, because I want to keep using TextMate on current Macs. For now it is just for me.

It is not a jab at the original TextMate, not a competing build, and the name is not a pun at its expense.
TextMate is a wonderful editor. If you want TextMate, get it from [macromates.com](https://macromates.com/download).

There are no releases and no support here. Please don't bother the TextMate authors with problems in this version.

## What is different

- Requires macOS 15 (Sequoia) and Apple silicon. Nothing needs Rosetta.
- All 39 bundles I use come with the app.
- Bundle commands run on Ruby 4.1, which is embedded in the app. The Ruby tests run on that same Ruby.
- It is a separate app, so it can be installed and run next to TextMate (see below).
- No software update: there are no binary releases, build it yourself.

Commands that run your own code use `TM_RUBY` if set (_Preferences_ → _Variables_), else the `ruby` in `PATH`.

## Next to TextMate

| | TextMate | PostmodernMate |
| --- | --- | --- |
| Bundle identifier | `com.macromates.TextMate` | `com.stanquette.PostmodernMate` |
| Shell command | `mate` | `pmate` |
| Settings, bundles, session | `~/Library/Application Support/TextMate` | `~/Library/Application Support/PostmodernMate` |
| URL scheme | `txmt://` | `pmate://` |
| Default `rmate` port | 52698 | 52699 |

PostmodernMate starts with its own, empty settings. It opens the same files, but only as an alternative: it shows up
under _Open With_ and takes nothing over until you choose it with _Get Info_ → _Open with_ → _Change All…_.

On its first launch PostmodernMate copies the settings and other bundles of TextMate, and tells you so.

Bundles, `.tm_properties` files and the `TM_*` variables work as in TextMate. Inside bundle commands, `mate` and
`txmt://` links lead to PostmodernMate.

## Screenshot

![A PostmodernMate window](https://julik.github.io/postmodernmate/images/screenshot.png)

# Building

The source still calls the app TextMate, as do the build targets: that keeps merging from the forks above easy.
The name and identifier are set in `default.rave`.

It builds on Apple Silicon only (arm64; there are no Intel builds).

## Setup

To build it, you need:

 * [Xcode][] with Icon Composer (Xcode 26 or later) — `actool` and `ictool` build the app and document icons
 * [Ruby][] 4.1.0 — runs `bin/rave`, the build file generator (3.4 works too)
 * [boost][]            — portable C++ source libraries
 * [Cap’n Proto][capnp] — serialization schema compiler (the library itself is in `vendor/capnp`)
 * [multimarkdown][]    — marked-up plain text compiler
 * [ninja][]            — build system similar to `make`
 * [ragel][]            — state machine compiler
 * [sparsehash][]       — a cache friendly `hash_map`

Clone the repository including its submodules, install the libraries and tools with [Homebrew][] (they are listed in `Brewfile`), and build:

```sh
git clone --recursive https://github.com/julik/postmodernmate.git textmate # the build folder is named after this one
cd textmate
brew bundle
./configure && ninja TextMate/run
```

Or let `bin/setup_machine` do the setup: it checks Xcode, installs the `Brewfile`, Ruby (with asdf) and the submodules, and says what else is missing.

The `./configure` script checks that all dependencies can be found, writes `local.rave` with the path to Homebrew’s headers (only headers and build tools come from Homebrew, the app does not link with its libraries), and then calls `bin/rave` to bootstrap a `build.ninja` file with default config set to `release` and default target set to `TextMate`.

The first build also builds the Ruby that is embedded in TextMate for bundle commands, with OpenSSL and libyaml (see `bin/build_ruby`), and fetches [Sparkle][] (see `bin/build_sparkle`). It downloads their source, so it needs network access and takes a minute or two longer.

Local builds are signed ad hoc, versioned after the latest tag (e.g. `2.1.0.12` is 12 commits after `v2.1.0`, see `bin/app_version`), and do not update themselves.

## Building from within TextMate

You should install the [Ninja][NinjaBundle] bundle which can be installed via _Preferences_ → _Bundles_.

After this you can press ⌘B to build from within TextMate. In case you haven't already you also need to set up the `PATH` variable either in _Preferences_ → _Variables_ or `~/.tm_properties` so it can find `ninja` and related tools; an example could be `$PATH:/opt/homebrew/bin`.

The default target (set in `.tm_properties`) is `TextMate/run`. This will relaunch TextMate but when called from within TextMate, a dialog will appear before the current instance is killed. As there is full session restore, it is safe to relaunch even with unsaved changes.

If the current file is a test file then the target to build is changed to build the library to which the test belongs (this is done by setting `TM_NINJA_TARGET` in the `.tm_properties` file found in the root of the source tree).

Similarly, if the current file belongs to an application target (other than the main one) then `TM_NINJA_TARGET` is set to build and run this application.

## Build Targets

For the application (`PostmodernMate.app`) there are two symbolic build targets:

```sh
ninja TextMate      # Build and sign TextMate
ninja TextMate/run  # Build, sign, and (re)launch TextMate
```

To run the tests and checks:

```sh
ninja test                # Build and run every test suite
ninja buffer/test         # Run one framework’s tests, here buffer’s
ninja TextMate/check_arch # Check that every executable is arm64 (no Intel code)
ninja TextMate/check_ruby # Check that the embedded Ruby is self-contained and signed
ninja TextMate/check_identity # Check that nothing in the app refers to TextMate’s own files
```

The build output goes to `~/build/textmate`, not the repository. To clean everything run:

```sh
ninja -t clean
```

Or simply delete `~/build/textmate`.

# Legal

The source for TextMate, and for this fork, is released under the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

TextMate is a trademark of Allan Odgaard. This fork is not affiliated with or endorsed by him.

[boost]:         https://www.boost.org/
[ninja]:         https://ninja-build.org/
[multimarkdown]: https://fletcher.github.io/MultiMarkdown-6/
[ragel]:         https://www.colm.net/open-source/ragel/
[capnp]:         https://capnproto.org/
[Sparkle]:       https://sparkle-project.org/
[Homebrew]:      https://brew.sh/
[Xcode]:         https://developer.apple.com/xcode/
[Ruby]:          https://www.ruby-lang.org/
[NinjaBundle]:   https://github.com/textmate/ninja.tmbundle
[sparsehash]:    https://github.com/sparsehash/sparsehash
