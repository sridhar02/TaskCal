# Contributing to TaskCal

Bug reports, ideas and pull requests are welcome. For a larger feature, please open an issue first so we can agree on the approach.

## Set up

You need Xcode 26. Open `TaskCal.xcodeproj`, then press ⌘R to run and ⌘U to test. From a terminal:

```bash
xcodebuild -project TaskCal.xcodeproj -scheme TaskCal test
```

The tests run inside the real app, so TaskCal starts briefly and may ask for notification permission.

To package the app as a DMG, run `brew install create-dmg` once, then `./scripts/make-dmg.sh`. The result goes in `build/`.

## Guidelines

- Choose the simplest solution that works.
- Keep logic out of the views so it can be tested, and add tests for changes in behavior.
- Keep existing `tasks.json` files readable. New fields need to be optional or have a default.
- Don't raise the minimum macOS version without discussing it first.
- Include a screenshot with UI changes.
- Add a line under "Unreleased" in [CHANGELOG.md](CHANGELOG.md) for anything users will notice.

[AGENTS.md](AGENTS.md) describes the code layout, the features that must keep working, and some Swift concurrency gotchas.
