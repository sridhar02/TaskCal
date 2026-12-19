import Combine
import Foundation

/// Tasks live in a local JSON file. No accounts, no sync.
@MainActor
final class TaskStore: ObservableObject {
    @Published private(set) var tasks: [TaskItem] = []

    /// Called after any change (used to refresh the menu bar icon).
    var onChange: (() -> Void)?
    /// Called after a task is added, with its day key.
    var onTaskAdded: ((String) -> Void)?

    private let fileURL: URL

    /// Pass a `fileURL` in tests; the app uses Application Support.
    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let base = FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("TaskCal", isDirectory: true)
            try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
            self.fileURL = base.appendingPathComponent("tasks.json")
        }
        load()
    }

    func tasks(on day: String) -> [TaskItem] {
        tasks.filter { $0.day == day }
    }

    func hasUnfinished(on day: String) -> Bool {
        tasks.contains { $0.day == day && !$0.done }
    }

    func firstUnfinished(on day: String) -> TaskItem? {
        tasks.first { $0.day == day && !$0.done }
    }

    func add(title: String, day: String, colorIndex: Int) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        tasks.append(TaskItem(day: day, title: trimmed, colorIndex: colorIndex))
        changed()
        onTaskAdded?(day)
    }

    func toggle(_ id: UUID) {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[i].done.toggle()
        changed()
    }

    func delete(_ id: UUID) {
        tasks.removeAll { $0.id == id }
        changed()
    }

    private func changed() {
        save()
        onChange?()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([TaskItem].self, from: data) {
            tasks = decoded
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(tasks) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
