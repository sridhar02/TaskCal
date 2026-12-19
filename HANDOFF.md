# HANDOFF — TaskCal status (19 Dec 2026)

Read `AGENTS.md` first. This file covers where things stand and what to do next.

## Done
- Native SwiftUI/AppKit menu bar app with every feature in the AGENTS.md feature contract. It builds and runs from Xcode.
- UI redesign: violet accent, an 8-color palette (Coral, Apricot, Sun, Mint, Lagoon, Sky, Lavender, Rose), colored day dots, task rows, a progress ring, a composer field with a colored send button, and a "N tasks left today" footer.
- Fixed: the task list now scrolls to a newly added task (`ScrollViewReader` + `scrollTarget`).
- Fixed: added the missing `import Combine` in TaskStore and ReminderManager.
- Testability refactor: `TaskStore(fileURL:)`, `ReminderManager(store:defaults:notifier:now:)`, `MonthLayout`, and `StatusIcon.isLight` made internal.
- `TaskCalTests` target added to the Xcode project (hosted in TaskCal.app). All 37 tests pass and the Release build compiles (Xcode 26.6).
- Fixed: `SystemNotifier` now has a `nonisolated init()`, so it compiles as a default argument in `ReminderManager.init`.
- Release prep: bundle ID `io.github.sridhar02.taskcal`, version 1.0.0, app icon, `.gitignore`, MIT licence, README, CONTRIBUTING, CHANGELOG, and issue/PR templates.
- Review fixes: unreadable task files are backed up, save errors are shown, failed summaries are retried, the popover returns to today on a new day, the login item message clears, editing shortcuts work, and the midnight icon refresh runs on the main thread.
- Popover visual pass: dots sit closer to their dates, quieter task rows, readable violet in dark mode, better contrast, aligned footer, and an updated README screenshot.

## Notes
- Development builds before the rename used the bundle ID `test.TaskCal`; their tasks are in `~/Library/Containers/test.TaskCal`. Nothing migrates them automatically.
- The repo is `github.com/sridhar02/TaskCal` (private for now). README's download link works once the `v1.0.0` release is published.
- The test target deploys to macOS 14.0 because Xcode's XCTest requires it. The app stays at 13.5.
- Tests run inside the real app, so ⌘U briefly launches TaskCal, which can ask for notification permission or send that day's summary.
- If `xcodebuild` says it requires Xcode, prefix it with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Next steps (in order)
1. ~~Tests into Xcode~~ (done)
2. ~~Open-source release prep~~ (done, except retiring the SwiftPM folder `~/Developer/TaskCal`: the maintainer deletes it when ready)
3. ~~DMG~~ (done: `./scripts/make-dmg.sh` writes `build/TaskCal-<version>.dmg`; universal, ad-hoc signed, not notarized)
4. **CI:** workflows pass on GitHub; the publish job first runs on the first `v*` tag. `test.yml` runs the tests on PRs and pushes to `main`. `release.yml` runs on a `v*` tag: it checks the tag against `MARKETING_VERSION`, runs the tests, builds the DMG and publishes a GitHub release. Both pin `macos-26` (Xcode 26.6). Add notarization (`notarytool`, `stapler`, Developer ID secrets) if the maintainer joins the Apple Developer Program ($99/yr).
   - **To release:** set `MARKETING_VERSION` in Xcode for both targets, update CHANGELOG.md, merge to `main`, then `git tag v1.0.0 && git push origin v1.0.0`.
5. **Later:** Sparkle auto-updates and a Homebrew cask in a personal tap.

## Feature backlog (Itsycal-inspired, not started)
Highest priority first:
- Keyboard navigation: arrows / HJKL to move the selected day, Space for today, Return to focus the add field.
- Global hotkey to open the popover (e.g. ⌥⌘T).
- Pin button (P) so the popover stays open across app switches.
- Today's date number or pending count on the menu bar icon.
- ISO week numbers (W toggle).
- Theme (System/Light/Dark) and an accent choice.
- URL scheme: `taskcal://add?title=…&date=yyyy-MM-dd`.
- TaskCal's own ideas: edit a task with double-click, roll unfinished tasks over to today, recurring tasks.
- Bigger, ask first: show Apple Calendar events via EventKit (this changes the "offline only" stance), and a quick focus timer.

## Maintainer
Sridhar, a MERN/TypeScript developer and newer to Swift. Explain Swift- and Xcode-specific steps clearly. Builds on an Apple Silicon MacBook Air.
