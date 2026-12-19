import AppKit
import XCTest
@testable import TaskCal

// MARK: - Helpers

@MainActor
private func tempFileURL() -> URL {
    FileManager.default.temporaryDirectory
        .appendingPathComponent("TaskCalTests-\(UUID().uuidString).json")
}

@MainActor
private func freshDefaults() -> UserDefaults {
    let name = "TaskCalTests-\(UUID().uuidString)"
    let d = UserDefaults(suiteName: name)!
    d.removePersistentDomain(forName: name)
    return d
}

@MainActor
private func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 9) -> Date {
    var c = DateComponents()
    c.year = y; c.month = m; c.day = d; c.hour = hour
    return Calendar.current.date(from: c)!
}

@MainActor
private final class FakeNotifier: SummaryNotifier {
    var authorized = true
    var delivers = true
    var authorizationRequests = 0
    var posts: [(id: String, title: String, body: String)] = []

    func requestAuthorization() async { authorizationRequests += 1 }
    func isAuthorized() async -> Bool { authorized }
    func post(id: String, title: String, body: String) async -> Bool {
        guard delivers else { return false }
        posts.append((id, title, body))
        return true
    }
}

// MARK: - DayKey

@MainActor
final class DayKeyTests: XCTestCase {
    func testFormatsAsYearMonthDay() {
        XCTAssertEqual(DayKey.key(date(2026, 12, 19)), "2026-12-19")
        XCTAssertEqual(DayKey.key(date(2027, 1, 5)), "2027-01-05")
    }

    func testSameDayDifferentTimesShareKey() {
        XCTAssertEqual(DayKey.key(date(2026, 12, 19, hour: 0)),
                       DayKey.key(date(2026, 12, 19, hour: 23)))
    }
}

// MARK: - TaskStore

@MainActor
final class TaskStoreTests: XCTestCase {
    private var url: URL!
    private var store: TaskStore!

    override func setUp() async throws {
        url = tempFileURL()
        store = TaskStore(fileURL: url)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: url)
    }

    func testStartsEmptyWhenNoFile() {
        XCTAssertTrue(store.tasks.isEmpty)
    }

    func testAddTrimsTitle() {
        store.add(title: "  Buy milk \n", day: "2026-12-19", colorIndex: 2)
        XCTAssertEqual(store.tasks.count, 1)
        XCTAssertEqual(store.tasks[0].title, "Buy milk")
        XCTAssertEqual(store.tasks[0].colorIndex, 2)
        XCTAssertFalse(store.tasks[0].done)
    }

    func testAddIgnoresBlankTitle() {
        store.add(title: "   ", day: "2026-12-19", colorIndex: 0)
        XCTAssertTrue(store.tasks.isEmpty)
    }

    func testTasksAreFilteredByDayInInsertionOrder() {
        store.add(title: "A", day: "2026-12-19", colorIndex: 0)
        store.add(title: "Other day", day: "2026-12-20", colorIndex: 0)
        store.add(title: "B", day: "2026-12-19", colorIndex: 0)
        XCTAssertEqual(store.tasks(on: "2026-12-19").map(\.title), ["A", "B"])
    }

    func testToggleAndUnfinishedHelpers() {
        store.add(title: "A", day: "2026-12-19", colorIndex: 1)
        store.add(title: "B", day: "2026-12-19", colorIndex: 4)
        XCTAssertEqual(store.firstUnfinished(on: "2026-12-19")?.title, "A")

        store.toggle(store.tasks[0].id)
        XCTAssertTrue(store.tasks[0].done)
        // Colour moves to the next unfinished task.
        XCTAssertEqual(store.firstUnfinished(on: "2026-12-19")?.title, "B")

        store.toggle(store.tasks[1].id)
        XCTAssertNil(store.firstUnfinished(on: "2026-12-19"))
        XCTAssertFalse(store.hasUnfinished(on: "2026-12-19"))

        store.toggle(store.tasks[1].id)
        XCTAssertTrue(store.hasUnfinished(on: "2026-12-19"))
    }

    func testDelete() {
        store.add(title: "A", day: "2026-12-19", colorIndex: 0)
        store.add(title: "B", day: "2026-12-19", colorIndex: 0)
        store.delete(store.tasks[0].id)
        XCTAssertEqual(store.tasks.map(\.title), ["B"])
    }

    func testPersistsAcrossInstances() {
        store.add(title: "Persist me", day: "2026-12-19", colorIndex: 6)
        store.toggle(store.tasks[0].id)

        // Compare fields (ISO-8601 dates drop sub-second precision).
        let reloaded = TaskStore(fileURL: url)
        XCTAssertEqual(reloaded.tasks.map(\.id), store.tasks.map(\.id))
        XCTAssertEqual(reloaded.tasks.map(\.title), ["Persist me"])
        XCTAssertEqual(reloaded.tasks.map(\.colorIndex), [6])
        XCTAssertEqual(reloaded.tasks.map(\.done), [true])
    }

    func testUnreadableFileIsBackedUpNotOverwritten() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("TaskCalTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("tasks.json")
        try Data("not json".utf8).write(to: file)

        let store = TaskStore(fileURL: file)
        XCTAssertTrue(store.tasks.isEmpty)
        XCTAssertNotNil(store.problem)
        store.add(title: "New", day: "2026-12-19", colorIndex: 0)
        XCTAssertNil(store.problem)

        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        let backup = try XCTUnwrap(names.first { $0.hasPrefix("tasks-unreadable-") })
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent(backup), encoding: .utf8), "not json")
        XCTAssertEqual(TaskStore(fileURL: file).tasks.map(\.title), ["New"])
    }

    func testUnreadableFileIsKeptWhenBackupFails() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("TaskCalTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("tasks.json")
        try Data("not json".utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: folder)
        }

        let store = TaskStore(fileURL: file)
        // Even if the folder becomes writable again, the old file must survive.
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        store.add(title: "New", day: "2026-12-19", colorIndex: 0)
        XCTAssertNotNil(store.problem)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "not json")
    }

    func testFailedSaveIsReportedAndClearsOnSuccess() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("TaskCalTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = TaskStore(fileURL: folder.appendingPathComponent("tasks.json"))   // folder doesn't exist
        XCTAssertNil(store.problem)
        store.add(title: "A", day: "2026-12-19", colorIndex: 0)
        XCTAssertNotNil(store.problem)

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        store.add(title: "B", day: "2026-12-19", colorIndex: 0)
        XCTAssertNil(store.problem)
    }

    func testCallbacksFire() {
        var changes = 0
        var addedDays: [String] = []
        store.onChange = { changes += 1 }
        store.onTaskAdded = { addedDays.append($0) }

        store.add(title: "A", day: "2026-12-19", colorIndex: 0)
        store.toggle(store.tasks[0].id)
        store.delete(store.tasks[0].id)
        store.add(title: " ", day: "2026-12-19", colorIndex: 0)   // ignored

        XCTAssertEqual(changes, 3)
        XCTAssertEqual(addedDays, ["2026-12-19"])
    }
}

// MARK: - ReminderManager

@MainActor
final class ReminderManagerTests: XCTestCase {
    private var url: URL!
    private var store: TaskStore!
    private var defaults: UserDefaults!
    private var notifier: FakeNotifier!
    private var now = Date()
    private var reminders: ReminderManager!

    override func setUp() async throws {
        url = tempFileURL()
        store = TaskStore(fileURL: url)
        defaults = freshDefaults()
        notifier = FakeNotifier()
        now = date(2026, 12, 19)
        reminders = ReminderManager(store: store, defaults: defaults,
                                    notifier: notifier, now: { [unowned self] in self.now })
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: url)
    }

    private var todayKey: String { DayKey.key(now) }

    func testNoSummaryWhenNothingPending() async {
        XCTAssertNil(reminders.sendSummaryIfNeeded())
        store.add(title: "Done", day: todayKey, colorIndex: 0)
        store.toggle(store.tasks[0].id)
        XCTAssertNil(reminders.sendSummaryIfNeeded())
        XCTAssertTrue(notifier.posts.isEmpty)
    }

    func testSendsOncePerDay() async {
        store.add(title: "Write tests", day: todayKey, colorIndex: 0)

        await reminders.sendSummaryIfNeeded()?.value
        XCTAssertEqual(notifier.posts.count, 1)
        XCTAssertEqual(notifier.posts[0].id, "summary-\(todayKey)")
        XCTAssertEqual(notifier.posts[0].title, "1 task today")
        XCTAssertEqual(notifier.posts[0].body, "• Write tests")

        // Wake / relaunch the same day: nothing more.
        XCTAssertNil(reminders.sendSummaryIfNeeded())
        let second = ReminderManager(store: store, defaults: defaults,
                                     notifier: notifier, now: { [unowned self] in self.now })
        XCTAssertNil(second.sendSummaryIfNeeded())
        XCTAssertEqual(notifier.posts.count, 1)
    }

    func testSendsAgainNextDay() async {
        store.add(title: "Today", day: todayKey, colorIndex: 0)
        await reminders.sendSummaryIfNeeded()?.value

        now = date(2026, 12, 20)
        store.add(title: "Tomorrow", day: todayKey, colorIndex: 0)
        await reminders.sendSummaryIfNeeded()?.value

        XCTAssertEqual(notifier.posts.map(\.id), ["summary-2026-12-19", "summary-2026-12-20"])
        XCTAssertEqual(notifier.posts[1].body, "• Tomorrow")
    }

    func testOtherDaysTasksAreIgnored() {
        store.add(title: "Tomorrow only", day: "2026-12-20", colorIndex: 0)
        XCTAssertNil(reminders.sendSummaryIfNeeded())
    }

    func testDisabledSendsNothing() async {
        reminders.enabled = false
        store.add(title: "A", day: todayKey, colorIndex: 0)
        XCTAssertNil(reminders.sendSummaryIfNeeded())
        XCTAssertEqual(defaults.object(forKey: ReminderManager.enabledKey) as? Bool, false)
    }

    func testReEnablingSendsPendingSummary() async {
        reminders.enabled = false
        store.add(title: "A", day: todayKey, colorIndex: 0)
        reminders.enabled = true                       // didSet triggers a send
        await reminders.sendSummaryIfNeeded()?.value   // in case it's still in flight
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(notifier.posts.count, 1)
    }

    func testUnauthorizedDoesNotMarkDayAsSent() async {
        notifier.authorized = false
        store.add(title: "A", day: todayKey, colorIndex: 0)
        await reminders.sendSummaryIfNeeded()?.value
        XCTAssertTrue(notifier.posts.isEmpty)
        XCTAssertNil(defaults.string(forKey: ReminderManager.lastDayKey))

        // Once the user allows notifications, the summary still goes out.
        notifier.authorized = true
        await reminders.sendSummaryIfNeeded()?.value
        XCTAssertEqual(notifier.posts.count, 1)
    }

    func testFailedDeliveryIsRetried() async {
        notifier.delivers = false
        store.add(title: "A", day: todayKey, colorIndex: 0)
        await reminders.sendSummaryIfNeeded()?.value
        XCTAssertNil(defaults.string(forKey: ReminderManager.lastDayKey))

        notifier.delivers = true
        await reminders.sendSummaryIfNeeded()?.value
        XCTAssertEqual(notifier.posts.count, 1)
    }

    func testOverlappingTriggersSendOnce() async {
        store.add(title: "A", day: todayKey, colorIndex: 0)
        let first = reminders.sendSummaryIfNeeded()
        let second = reminders.sendSummaryIfNeeded()
        await first?.value
        await second?.value
        XCTAssertEqual(notifier.posts.count, 1)
    }

    func testEnabledDefaultsToTrueAndIsRemembered() {
        XCTAssertTrue(reminders.enabled)
        reminders.enabled = false
        let reloaded = ReminderManager(store: store, defaults: defaults, notifier: notifier)
        XCTAssertFalse(reloaded.enabled)
    }

    func testSummaryTextCapsAtFiveLines() {
        let tasks = (1...7).map { TaskItem(day: "2026-12-19", title: "T\($0)", colorIndex: 0) }
        let s = ReminderManager.summary(for: tasks)
        XCTAssertEqual(s.title, "7 tasks today")
        XCTAssertEqual(s.body, "• T1\n• T2\n• T3\n• T4\n• T5\n+ 2 more")
    }
}

// MARK: - Popover

@MainActor
final class PopoverModelTests: XCTestCase {
    private var now = Date()

    func testOpeningOnANewDaySelectsToday() {
        now = date(2026, 12, 31)
        let model = PopoverModel(now: { [unowned self] in self.now })
        now = date(2027, 1, 1)
        model.willOpen()
        XCTAssertEqual(DayKey.key(model.selected), "2027-01-01")
        XCTAssertEqual(DayKey.key(model.month), "2027-01-01")
    }

    func testReopeningTheSameDayKeepsSelection() {
        now = date(2026, 12, 19)
        let model = PopoverModel(now: { [unowned self] in self.now })
        model.selected = date(2026, 12, 25)
        now = date(2026, 12, 19, hour: 22)
        model.willOpen()
        XCTAssertEqual(DayKey.key(model.selected), "2026-12-25")
    }

    func testOpeningClearsLoginNote() {
        let model = PopoverModel()
        model.loginNote = "Approve in Login Items"
        model.willOpen()
        XCTAssertNil(model.loginNote)
    }
}

@MainActor
final class MainMenuTests: XCTestCase {
    func testAppInstallsEditingShortcuts() {
        let items = NSApp.mainMenu?.items.compactMap(\.submenu).flatMap(\.items) ?? []
        for key in ["z", "Z", "x", "c", "v", "a"] {
            XCTAssertTrue(items.contains { $0.keyEquivalent == key }, "missing ⌘\(key)")
        }
    }
}

// MARK: - MonthLayout

@MainActor
final class MonthLayoutTests: XCTestCase {
    private func calendar(firstWeekday: Int) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        cal.locale = Locale(identifier: "en_US_POSIX")
        cal.firstWeekday = firstWeekday
        return cal
    }

    private func month(_ y: Int, _ m: Int, _ cal: Calendar) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: 15))!
    }

    func testDecember2026MondayFirst() {
        // 1 Dec 2026 is a Tuesday -> one leading blank.
        let cal = calendar(firstWeekday: 2)
        let cells = MonthLayout.cells(for: month(2026, 12, cal), calendar: cal)
        XCTAssertEqual(cells.count, 35)
        XCTAssertNil(cells[0])
        XCTAssertEqual(cal.component(.day, from: cells[1]!), 1)
        XCTAssertEqual(cells.compactMap { $0 }.count, 31)
    }

    func testDecember2026SundayFirst() {
        let cal = calendar(firstWeekday: 1)
        let cells = MonthLayout.cells(for: month(2026, 12, cal), calendar: cal)
        XCTAssertEqual(cells.prefix(2).filter { $0 == nil }.count, 2)
        XCTAssertEqual(cal.component(.day, from: cells[2]!), 1)
        XCTAssertEqual(cells.count % 7, 0)
    }

    func testFebruary2026FitsExactlyFourWeeks() {
        // 1 Feb 2026 is a Sunday and the month has 28 days.
        let cal = calendar(firstWeekday: 1)
        let cells = MonthLayout.cells(for: month(2026, 2, cal), calendar: cal)
        XCTAssertEqual(cells.count, 28)
        XCTAssertTrue(cells.allSatisfy { $0 != nil })
    }

    func testLeapFebruary() {
        let cal = calendar(firstWeekday: 2)
        let cells = MonthLayout.cells(for: month(2028, 2, cal), calendar: cal)
        XCTAssertEqual(cells.compactMap { $0 }.count, 29)
    }

    func testWeekdayHeadersFollowFirstWeekday() {
        let monday = MonthLayout.weekdays(calendar: calendar(firstWeekday: 2))
        XCTAssertEqual(monday.map(\.symbol), ["M", "T", "W", "T", "F", "S", "S"])
        XCTAssertEqual(monday.map(\.isWeekend), [false, false, false, false, false, true, true])

        let sunday = MonthLayout.weekdays(calendar: calendar(firstWeekday: 1))
        XCTAssertEqual(sunday.first?.symbol, "S")
        XCTAssertEqual(sunday.first?.isWeekend, true)
        XCTAssertEqual(sunday.last?.isWeekend, true)
    }
}

// MARK: - Palette & icon

@MainActor
final class PaletteAndIconTests: XCTestCase {
    func testPaletteIndexWraps() {
        let n = TaskPalette.colors.count
        XCTAssertEqual(TaskPalette.nsColor(n), TaskPalette.nsColor(0))
        XCTAssertEqual(TaskPalette.nsColor(-1), TaskPalette.nsColor(n - 1))
        XCTAssertEqual(TaskPalette.names.count, n)
    }

    func testPlainIconIsTemplate() {
        XCTAssertTrue(StatusIcon.image(color: nil).isTemplate)
    }

    func testColouredIconIsNotTemplate() {
        let img = StatusIcon.image(color: TaskPalette.nsColor(0))
        XCTAssertFalse(img.isTemplate)
        XCTAssertEqual(img.size, NSSize(width: 24, height: 18))
    }

    func testGlyphContrast() {
        XCTAssertTrue(StatusIcon.isLight(TaskPalette.nsColor(2)))    // Sun -> dark glyph
        XCTAssertFalse(StatusIcon.isLight(TaskPalette.nsColor(5)))   // Sky -> white glyph
    }
}
