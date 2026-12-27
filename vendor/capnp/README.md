# Cap’n Proto runtime

The kj and capnp runtime libraries from [Cap’n Proto](https://capnproto.org) 1.6.1
(tag `v1.6.1`, commit `354f098fb7c927abedfcf5cc1b913bbe3abc28db`), MIT licensed
(`vendor/LICENSE`).

Only the “lite” sources are compiled (`CAPNP_LITE=1`, set for all targets in the
top-level `default.rave`): that is all `plist` and `encoding` need, i.e. building
and reading (packed) messages. `vendor/src` contains the `.c++` files listed in
`default.rave` plus the public headers of `kj` and `capnp`.

The `.capnp` schemas are still compiled with the `capnp` tool from Homebrew, and
the generated code refuses to compile against a runtime of a different version.
When Homebrew’s `capnp` is upgraded, update this copy to the same version:

	git clone --depth 1 --branch vX.Y.Z https://github.com/capnproto/capnproto.git
	# copy the files listed in default.rave, c++/src/{kj,kj/parse,kj/std,capnp}/*.h,
	# c++/src/capnp/*.capnp and LICENSE over vendor/
