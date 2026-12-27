# Building and testing

	export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer  # if xcode-select points at the Command Line Tools
	brew install boost capnp google-sparsehash multimarkdown ninja ragel
	git submodule update --init --recursive
	./configure
	ninja TextMate                   # about 3 minutes from scratch on 10 cores, including Ruby
	ninja test TextMate/check_arch

The app ends up in `~/build/textmate/release/Applications/TextMate/TextMate.app`.
`bin/rave` needs some Ruby to start with; 3.4.4 works.

## Do not start a second TextMate

Any launch counts, including `TextMate --version`, which is not an option it
knows. Each instance deletes and recreates `/tmp/textmate-«uid».sock`, so `mate`
stops reaching the first one until that is restarted, and on SIGTERM it saves the
shared session. `-disableSessionRestore YES` only helps with the session.

To try a build while TextMate is running, use a copy in which these strings are
replaced by others of the same length, in `MacOS/{TextMate,mate,tm_query}` and
`Info.plist`, then sign it again ad hoc with the original entitlements:

- `Application Support/TextMate`
- `/tmp/textmate-`
- `com.macromates.TextMate`

A command with the semantic class `callback.document.did-open`, in a bundle in the
copy's support folder, then runs when a file is opened with the copy's `mate`.
This confirmed that commands started by the app get Ruby 4.1.0 through `tmruby`
and that `ruby18` forwards to it.
