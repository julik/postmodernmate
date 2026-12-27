# Building and testing

	export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer  # if xcode-select points at the Command Line Tools
	brew install boost capnp google-sparsehash multimarkdown ninja ragel
	git submodule update --init --recursive
	./configure
	ninja TextMate                   # about 3 minutes from scratch on 10 cores, including Ruby
	ninja test TextMate/check_arch

The app ends up in `~/build/textmate/release/Applications/TextMate/PostmodernMate.app`.
`bin/rave` needs some Ruby to start with; 3.4.4 works.

## Trying a build

It can run next to TextMate (see [05](05-postmodernmate.md)), but not next to
another PostmodernMate. Any launch counts, including `PostmodernMate --version`,
which is not an option it knows: each instance deletes and recreates the socket
that `pmate` uses, and saves the session when it quits.

A command with the semantic class `callback.document.did-open`, in a bundle in
the support folder, runs when a file is opened with `pmate`. That is a way to see
what environment commands get.
