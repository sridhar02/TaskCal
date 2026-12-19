import Combine
import Foundation

/// Tasks live in a local JSON file. No accounts, no sync.
@MainActor
final class TaskStore: ObservableObject {
    @Published private(set) var tasks: [TaskItem] = []
    /// Short message for the footer when loading or saving fails.
    @Published private(set) var problem: String?

    /// Called after any change (used to refresh the menu bar icon).
    var onChange: (() -> Void)?
    /// Called after a task is added, with its day key.
    var onTaskAdded: ((String) -> Void)?

    private let fileURL: URL
    /// False when an unreadable file couldn't be backed up, so it is never overwritten.
    private var canSave = true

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
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            tasks = try decoder.decode([TaskItem].self, from: Data(contentsOf: fileURL))
        } catch {
            NSLog("TaskCal: couldn't read tasks: \(error)")
            problem = "Couldn't read saved tasks"
            backUpUnreadableFile()
        }
    }

    /// Moves the file aside so the next save doesn't replace it.
    private func backUpUnreadableFile() {
        let name = fileURL.deletingPathExtension().lastPathComponent
        let backup = fileURL.deletingLastPathComponent()
            .appendingPathComponent("\(name)-unreadable-\(UUID().uuidString).json")
        do {
            try FileManager.default.moveItem(at: fileURL, to: backup)
        } catch {
            NSLog("TaskCal: couldn't back up unreadable tasks: \(error)")
            canSave = false
        }
    }

    private func save() {
        guard canSave else {
            problem = "Couldn't save tasks"
            return
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        do {
            try encoder.encode(tasks).write(to: fileURL, options: .atomic)
            problem = nil
        } catch {
            NSLog("TaskCal: couldn't save tasks: \(error)")
            problem = "Couldn't save tasks"
        }
    }
}
