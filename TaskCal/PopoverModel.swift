import Combine
import Foundation

/// Popover state that has to be refreshed each time it opens. The hosted view
/// lives as long as the app and its onAppear only fires once, so AppDelegate
/// calls `willOpen()` before showing the popover.
@MainActor
final class PopoverModel: ObservableObject {
    @Published var month: Date
    @Published var selected: Date
    @Published var launchAtLogin = LoginItem.isEnabled
    @Published var loginNote: String?

    private let now: () -> Date
    /// The day the popover was last opened on.
    private var openedDay: String

    init(now: @escaping () -> Date = Date.init) {
        self.now = now
        let date = now()
        month = Calendar.current.startOfMonth(date)
        selected = Calendar.current.startOfDay(for: date)
        openedDay = DayKey.key(date)
    }

    func willOpen() {
        launchAtLogin = LoginItem.isEnabled
        loginNote = nil
        // On a new day, go back to today so tasks aren't added to an old date.
        let today = DayKey.key(now())
        if today != openedDay {
            openedDay = today
            goToday()
        }
    }

    func goToday() {
        let date = now()
        month = Calendar.current.startOfMonth(date)
        selected = Calendar.current.startOfDay(for: date)
    }

    func shiftMonth(_ by: Int) {
        if let m = Calendar.current.date(byAdding: .month, value: by, to: month) { month = m }
    }

    func setLaunchAtLogin(_ on: Bool) {
        loginNote = nil
        do {
            try LoginItem.set(on)
        } catch {
            loginNote = "Couldn't change login item"
        }
        launchAtLogin = LoginItem.isEnabled
        if on && LoginItem.needsApproval {
            loginNote = "Approve in Login Items"
            LoginItem.openSettings()
        }
    }
}
