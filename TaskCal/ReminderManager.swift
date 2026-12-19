import Combine
import Foundation
import UserNotifications

/// Wraps notification delivery so tests can swap in a fake.
@MainActor
protocol SummaryNotifier {
    func requestAuthorization() async
    func isAuthorized() async -> Bool
    func post(id: String, title: String, body: String) async
}

@MainActor
struct SystemNotifier: SummaryNotifier {
    // nonisolated so it can be used as a default argument in ReminderManager.init.
    nonisolated init() {}

    func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound])
    }

    func isAuthorized() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional
    }

    func post(id: String, title: String, body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }
}

/// One summary notification per local calendar day, sent on launch,
/// on Mac/display wake, or when a task for today is added.
/// Days with no unfinished tasks get nothing.
@MainActor
final class ReminderManager: ObservableObject {
    static let enabledKey = "remindersEnabled"
    static let lastDayKey = "lastSummaryDay"

    @Published var enabled: Bool {
        didSet {
            defaults.set(enabled, forKey: Self.enabledKey)
            if enabled { sendSummaryIfNeeded() }
        }
    }

    private let store: TaskStore
    private let defaults: UserDefaults
    private let notifier: SummaryNotifier
    private let now: () -> Date

    init(store: TaskStore,
         defaults: UserDefaults = .standard,
         notifier: SummaryNotifier = SystemNotifier(),
         now: @escaping () -> Date = Date.init) {
        self.store = store
        self.defaults = defaults
        self.notifier = notifier
        self.now = now
        self.enabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? true
    }

    func start() {
        Task {
            await notifier.requestAuthorization()
            sendSummaryIfNeeded()
        }
    }

    /// Returns the delivery task (tests await it), or nil if nothing is sent.
    @discardableResult
    func sendSummaryIfNeeded() -> Task<Void, Never>? {
        guard enabled else { return nil }
        let today = DayKey.key(now())
        guard defaults.string(forKey: Self.lastDayKey) != today else { return nil }
        let pending = store.tasks(on: today).filter { !$0.done }
        guard !pending.isEmpty else { return nil }

        return Task {
            guard await notifier.isAuthorized() else { return }
            // Re-check: another trigger may have sent it meanwhile.
            guard defaults.string(forKey: Self.lastDayKey) != today else { return }
            defaults.set(today, forKey: Self.lastDayKey)
            let summary = Self.summary(for: pending)
            await notifier.post(id: "summary-\(today)", title: summary.title, body: summary.body)
        }
    }

    static func summary(for pending: [TaskItem]) -> (title: String, body: String) {
        let title = pending.count == 1 ? "1 task today" : "\(pending.count) tasks today"
        var lines = pending.prefix(5).map { "• \($0.title)" }
        if pending.count > 5 { lines.append("+ \(pending.count - 5) more") }
        return (title, lines.joined(separator: "\n"))
    }
}
