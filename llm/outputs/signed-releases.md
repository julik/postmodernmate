# Signed builds from GitHub releases

Written 2026-12-27. A plan: nothing here has been done yet.

## Summary

It is possible, and most of it exists: `bin/release` (from aaron-goody's fork)
builds, tests, signs, notarizes and publishes a GitHub release. Missing are an
Apple Developer ID certificate, notarization credentials, and some changes to
the script. Recommended: run it by hand on julik's Mac, without automatic
updates to begin with.

## State on 2026-12-27

- The Mac's keychain has only an "Apple Development" certificate. That is for
  running apps on one's own devices, not for distribution.
- There is no `textmate-notary` keychain profile for `notarytool`.
- Builds are signed ad hoc, already with the hardened runtime
  (`CS_FLAGS` in `default.rave`), which notarization requires.
- `TM_CS_IDENTITY` sets the signing identity; `bin/release` sets it itself.
- The repository has no releases, secrets or variables. The highest tag is
  `v2.1.2`, from aaron-goody.
- Automatic updates are off: `SPARKLE_FEED_URL` and `SPARKLE_PUBLIC_KEY` are
  empty in `Applications/TextMate/default.rave`.

## What Apple requires

- **Developer ID Application certificate.** Needs a paid Apple Developer
  membership ($99 a year) and the Account Holder role in the team.
- **Notarization**, with an app-specific password for the Apple ID (or an App
  Store Connect API key).

With both, a downloaded app opens normally. Without them macOS blocks it at
first, and it has to be allowed in System Settings → Privacy & Security.

## Where to build

| | This Mac (recommended) | GitHub's servers |
| --- | --- | --- |
| Start a release | one command | from the website |
| Signing key | stays in the keychain | stored as a GitHub secret |
| Work needed | adapt `bin/release` | that, and rewrite the workflow |

`.github/workflows/release.yml` expects a self-hosted runner, i.e. a Mac of our
own registered with GitHub. The repository is public, so read the security
section of `RELEASING.md` before registering one.

## Steps for julik

1. Xcode → Settings → Accounts → the team → Manage Certificates… → **+** →
   Developer ID Application. Export a `.p12` backup from Keychain Access and
   keep it, with its password, in a password manager.
2. Create an app-specific password at account.apple.com → Sign-In and Security.
3. Store it in the keychain. The command asks for the password:

   ```sh
   xcrun notarytool store-credentials textmate-notary --apple-id «Apple ID» --team-id «Team ID»
   ```

## Changes to make in the repository

- [ ] `bin/release`: name the archive `PostmodernMate-X.Y.Z.zip` (now
      `TextMate-…`), also in the release title and the appcast.
- [ ] `bin/release`: work without a Sparkle key. It now fails in the preflight
      check, when comparing `SUPublicEDKey`, and when signing the archive.
      Without a key, skip those and the appcast.
- [ ] Release notes: the script lists the commits since the latest tag, which
      for the first release is aaron-goody's `v2.1.2`. Write notes by hand for
      it with `--notes-file`.
- [ ] `RELEASING.md`: rewrite. It names aaron-goody's repository and says that
      the bundle identifier is still `com.macromates.TextMate`.
- [ ] README and the site (`gh-pages`): both say that there are no downloads.

These can all be made and tested without the certificate, except for the signing
with it and the notarization.

## Making a release

Start at 3.0.0, so that it does not look like the next TextMate 2.x. The commit
has to be pushed and the working copy clean.

```sh
bin/release --check                          # what is missing on this machine
bin/release --version 3.0.0 --no-publish     # everything except publishing
bin/release --version 3.0.0 --notes-file notes.md
```

The first time, macOS asks for access to the keychain items: Always Allow.

## Later: automatic updates

Sparkle needs its own EdDSA key, with the public half built into the app. Losing
the private key means that installed copies can never update again, so back it up
before the first release that has it. Copies released without a key have to be
updated by hand once.

## Open questions

- Is there a paid Apple Developer membership, with the Account Holder role?
- Should `bin/release` be prepared now, before there is a certificate?
