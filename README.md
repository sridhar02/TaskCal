# TaskCal

A small to-do calendar that lives in your Mac's menu bar. Click the icon to see the month and the tasks for any day.

<img src="docs/screenshot.png" width="320" alt="TaskCal popover with a month calendar and a list of today's tasks">

## Features

- **Month calendar** with colored dots on days that have unfinished tasks.
- **Quick tasks:** pick a day, type a title, choose one of 8 colors, press Return.
- **Menu bar color:** the icon takes the color of today's first unfinished task, and goes back to plain when you're done.
- **Daily summary:** at most one notification a day, only when today has unfinished tasks. You can turn it off.
- **Launch at login**, if you want it.
- **Private:** tasks are stored in a file on your Mac. No account, no sync, no access to Apple Calendar or Reminders.

## Install

Requires macOS 13.5 or later, on Apple Silicon or Intel.

1. Download the DMG from the [latest release](https://github.com/sridhar02/TaskCal/releases/latest).
2. Open it and drag TaskCal to Applications.
3. Open TaskCal. macOS blocks it the first time, because the app isn't notarized by Apple.
4. Go to **System Settings → Privacy & Security** and click **Open Anyway**. You only need to do this once for each version you download.

TaskCal has no Dock icon or window. Look for the calendar in the menu bar.

## Build from source

You need Xcode 26.

1. Clone the repo: `git clone https://github.com/sridhar02/TaskCal.git`
2. Open `TaskCal.xcodeproj`.
3. Press ⌘R to run or ⌘U to run the tests.

## Your data

Tasks are saved as JSON in:

```
~/Library/Containers/io.github.sridhar02.taskcal/Data/Library/Application Support/TaskCal/tasks.json
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
