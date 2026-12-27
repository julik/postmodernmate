# Choosing a base (2026-12-27)

`textmate/textmate` has had no commits since October 2021 and still depends on
an x86_64 build of Ruby 1.8.7 for most bundle commands, i.e. on Rosetta.

| Fork | Ruby for bundles | Minimum macOS | Notes |
| --- | --- | --- | --- |
| `aaron-goody/textmate` | embedded 4.0.10 | 11 | arm64-only, default bundles vendored and ported, large minitest suite |
| `textmatelives/textmate` | Apple's 2.6.10 | 26 | bundles live in separate repositories |
| `robios/textmate` | Apple's 2.6, or `TM_RUBY` | 14 | adds LSP, terminal, Copilot |
| `tectiv3/textmate` | not looked at closely | 14 | adds LSP, terminal |
| `sdenike/textmate` | not looked at closely | 26 | very active |

`aaron-goody/textmate` won: it does not rely on the deprecated system Ruby, and
most of the porting was already done and tested.

Remotes: `origin` is this fork, `aaron-goody` the base, `upstream` the original.
The submodules `PlugIns/dialog` and `bin/CxxTest` point at aaron-goody's repositories.
