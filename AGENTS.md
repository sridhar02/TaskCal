# AGENTS.md — TaskCal

Guidance for coding agents (Codex, Claude Code, Cursor, etc.) working in this repo.

## What this is
TaskCal is a native **macOS 13+ menu bar to-do calendar**. It has no Dock icon and no main window. Clicking the menu bar icon opens a popover with a month calendar and the tasks for the selected day. All data is local: no accounts, no sync, and no Apple Calendar or Reminders access.

It is modeled on *My To-Do Calendar* by Caremelon (https://apps.caremelon.com/my-to-do-calendar/), with Itsycal (https://mowglii.com/itsycal/) as the model for future features. **Do not copy either app's name, icon or branding.**

## Feature contract (keep these working)
- Month grid with prev / next / Today. Days with unfinished tasks show up to 3 dots in the tasks' colors. Weekends are dimmed, today has a ring, and the selected day is a gradient circle.
- Select a date, type a title, pick one of 8 palette colors, then press Return or the add button. Check tasks off or delete them (×). The list scrolls to a newly added task.
- **Menu bar icon:** when today has unfinished tasks, the icon background is the color of the *first* unfinished task. Completing it moves the color to the next unfinished task. The plain template icon returns when today is clear. The glyph is dark on light colors.
- **Daily summary notification:** at most **one per local calendar day**. It is sent on launch, on Mac or display wake, or when a task for today is added. Repeat wakes and relaunches don't resend it. Days with no unfinished tasks get nothing. If notifications are not authorized, the day must NOT be marked as sent.
- **Footer Settings menu:** Reminders on/off (default on), Launch at login (`SMAppService`), Quit. Right-click on the icon offers Quit.
- The last-used color is remembered (`@AppStorage("lastColorIndex")`).

## Layout
```
TaskCal/                    Xcode project root (TaskCal.xcodeproj); synced folder groups
  TaskCal/
    TaskCalApp.swift        @main: NSApplication with .accessory policy
    AppDelegate.swift       NSStatusItem + NSPopover, wake/day-change observers, UN delegate
    CalendarPopoverView.swift  All SwiftUI UI (Theme, MonthGrid, DayCell, TaskRow, ProgressBadge, Swatch)
    Models.swift            TaskItem, TaskPalette (8 hex colors), DayKey, MonthLayout, Calendar.startOfMonth
    TaskStore.swift         ObservableObject; JSON persistence; onChange / onTaskAdded callbacks
    ReminderManager.swift   Once-per-day summary; SummaryNotifier protocol + SystemNotifier
    StatusIcon.swift        Draws the plain or colored menu bar icon
    LoginItem.swift         SMAppService wrapper
    PopoverModel.swift      Selected day, month and login item state; willOpen() runs before each show
    MainMenu.swift          Invisible Edit menu so ⌘X/C/V/A/Z work in text fields
  TaskCalTests/
    TaskCalTests.swift      XCTest tests, hosted in TaskCal.app
  scripts/make-icon.swift   Regenerates the AppIcon PNGs (swift scripts/make-icon.swift)
  scripts/make-dmg.sh       Builds build/TaskCal-<version>.dmg (needs create-dmg)
  .github/workflows/        test.yml (PRs, main) and release.yml (v* tags build and publish the DMG)
  docs/screenshot.png       README screenshot (sample tasks only)
```
A Swift Package copy with the same sources plus `Tests/TaskCalTests/TaskCalTests.swift` and `build.sh` lives at `~/Developer/TaskCal`. **The Xcode project is the source of truth.**

## Data
- Tasks: `tasks.json` in Application Support/TaskCal, or the app container if sandboxed (`~/Library/Containers/<bundle-id>/...`). `TaskItem.day` is a local-day string `yyyy-MM-dd`, built by `DayKey`.
- Settings in UserDefaults: `remindersEnabled`, `lastSummaryDay`, `lastColorIndex`.
- Keep the JSON format backward compatible. Add new fields as optionals or with defaults.

## Build & test
- Xcode 26. Build settings: `SWIFT_VERSION = 5.0`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`.
- Bundle ID: `io.github.sridhar02.taskcal`. Don't change it: the sandbox container, and so users' tasks, depend on it.
- Info: `LSUIElement = YES`. Minimum deployment is macOS 13.0.
- Run with ⌘R and test with ⌘U, or from the CLI: `xcodebuild -project TaskCal.xcodeproj -scheme TaskCal test`.
- SwiftPM copy: `cd ~/Developer/TaskCal && swift test` or `./build.sh --install`.

## Conventions & gotchas
- **Every file that uses `ObservableObject`/`@Published` must `import Combine`.** Xcode 26's member import visibility rejects it otherwise.
- Default isolation is MainActor. UNUserNotificationCenter delegate methods are `nonisolated`. Mark new protocols and test classes `@MainActor` explicitly so they also compile under SwiftPM.
- Keep logic testable and out of views: inject file URLs, `UserDefaults`, notifier and clock (`now: () -> Date`). Put pure math in enums like `MonthLayout`.
- Popover design: a task's color appears once per row, as its ring, and matches its calendar dot. The add field is laid out like the next row, with a plus instead of a ring so it doesn't look tickable. Hollow shapes in buttons need a `contentShape`, or only their outline is clickable. Use `Theme.accent` for violet text (it adapts to dark mode) and `Theme.glyph(on:)` for marks on palette colors.
- The popover's `onAppear` fires only once per launch. Put per-open refreshes in `PopoverModel.willOpen()`.
- An unreadable `tasks.json` is moved to `tasks-unreadable-<UUID>.json`, never overwritten. `TaskStore.problem` shows load and save errors in the footer.
- `ReminderManager.sendSummaryIfNeeded()` returns its `Task`; tests await it.
- Supports macOS 13, so the deprecation warning on single-parameter `onChange(of:)` is expected. Don't raise the deployment target without asking.
- Console noise in debug runs is harmless system logging: `com.apple.linkd.autoShortcut`, `FBSScene … NSStatusItemView`, `ViewBridge … Code=18`, `fopen failed … errno = 2`.
- Write the simplest direct solution and avoid over-engineering (the maintainer prefers this).
- Run the tests before calling a change done. UI changes must keep the feature contract above.
