# Contributing

Thanks for helping make Unibrow better. Bug reports, ideas and pull requests
are all welcome. Everyone taking part is expected to follow the
[Code of Conduct](CODE_OF_CONDUCT.md).

## Before you start

- For anything bigger than a small fix, open an issue first so we can agree on
  the approach.
- Read [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md); the safety guarantees
  there are non-negotiable. In particular, every failure must fall back to
  Claude Code's normal terminal prompt.

## Setup

You need macOS 14+ and Swift 6 (Xcode 16+ or the Command Line Tools).

```sh
git clone https://github.com/andriitk/unibrow.git
cd unibrow
swift test
make install      # build and run your copy
make demo         # send fake requests to it
```

To run a development copy next to an installed one, give it its own socket:

```sh
UNIBROW_SOCKET=/tmp/unibrow-dev.sock make run
```

## Guidelines

- Put logic in `UnibrowCore` and cover it with tests (Swift Testing). Keep the
  app layer thin.
- Swift 6 strict concurrency, no warnings. No new dependencies without a strong
  reason.
- No network access, analytics or telemetry.
- Match the existing style: small types, clear names, comments that explain
  *why*.
- One topic per pull request, with a short description of what and why. Add a
  line to `CHANGELOG.md` for user-visible changes.

## Pull requests

Releases are cut from `main`, and merging a `VERSION` change tags one.
So nothing lands there without a pull request and green CI, maintainers
included.

1. Fork the repository (maintainers: create a branch) and make your change.
2. Open a pull request against `main`. CI for a first-time contributor
   starts after a maintainer approves the run.
3. A maintainer reviews it and squash-merges it. Leave `VERSION`
   and release tags alone; releases are cut separately.

## Releasing (maintainers)

1. Open a pull request that bumps `VERSION` and turns the `CHANGELOG.md`
   entries into a `## [x.y.z] - YYYY-MM-DD` section. CI checks that the two
   agree.
2. Merge it. The *Tag a version* workflow tests, builds the universal app as
   a check and tags the merge commit `vx.y.z`. It signs and publishes
   nothing. Do not push tags by hand.
3. The maintainer's release pipeline builds the app from that tag, signs and
   notarizes it, publishes it on the Releases page with that changelog section
   as its notes and moves the cask in `andriitk/homebrew-unibrow`
   ([docs/RELEASING.md](docs/RELEASING.md)). Check that the release has
   `Unibrow.zip` and `Unibrow.zip.sha256` and that the cask moved. Users get
   the update from the app itself (the daily check or **Check for Updates…**)
   or from Homebrew.

## Reporting bugs

Include your macOS and Claude Code versions (`claude --version`), what you did,
what you expected and what happened. Logs help:

```sh
log stream --predicate 'subsystem == "dev.andriitk.unibrow"'
```
