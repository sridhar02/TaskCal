import AppKit
import SwiftUI

enum Theme {
    /// Violet for text and rings; lighter in dark mode so it stays readable.
    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(srgbRed: 0.66, green: 0.64, blue: 1.0, alpha: 1)      // #A8A3FF
            : NSColor(srgbRed: 0.36, green: 0.32, blue: 0.93, alpha: 1)     // #5C52ED
    })
    static let accentSoft = accent.opacity(0.14)
    static let fill = Color.primary.opacity(0.05)
    static let fillHover = Color.primary.opacity(0.09)
    /// The selected day: #6B63FF to #A87AFA in both modes.
    static let gradient = LinearGradient(colors: [Color(red: 0.42, green: 0.39, blue: 1.0),
                                                  Color(red: 0.66, green: 0.48, blue: 0.98)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Black or white, whichever reads better on a palette color.
    static func glyph(on colorIndex: Int) -> Color {
        StatusIcon.isLight(TaskPalette.nsColor(colorIndex)) ? .black.opacity(0.75) : .white
    }
}

struct CalendarPopoverView: View {
    @ObservedObject var store: TaskStore
    @ObservedObject var reminders: ReminderManager
    @ObservedObject var model: PopoverModel

    @State private var newTitle = ""
    @AppStorage("lastColorIndex") private var colorIndex = 5
    @FocusState private var titleFocused: Bool
    /// Set after adding a task so the list scrolls to it.
    @State private var scrollTarget: UUID?

    private var selectedKey: String { DayKey.key(model.selected) }
    private var dayTasks: [TaskItem] { store.tasks(on: selectedKey) }
    private var canAdd: Bool { !newTitle.trimmingCharacters(in: .whitespaces).isEmpty }
    private var pickedColor: Color { TaskPalette.color(colorIndex) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            MonthGrid(month: model.month, selected: $model.selected, store: store)
                .animation(.easeInOut(duration: 0.18), value: model.month)
            Divider()
            taskSection
            footer
        }
        .padding(16)
        .frame(width: 320)
        .tint(Theme.accent)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 6) {
            Text(model.month, format: .dateTime.month(.wide))
                .font(.system(size: 20, weight: .bold, design: .rounded))
            Text(model.month, format: .dateTime.year())
                .font(.system(size: 20, weight: .regular, design: .rounded))
                .foregroundStyle(.secondary)
            Spacer()
            IconButton(systemName: "chevron.left", help: "Previous month") { model.shiftMonth(-1) }
            Button(action: model.goToday) {
                Text("Today")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.accentSoft))
            }
            .buttonStyle(.plain)
            .help("Jump to today")
            IconButton(systemName: "chevron.right", help: "Next month") { model.shiftMonth(1) }
        }
    }

    // MARK: Tasks

    private var taskSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text(model.selected, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
                if !dayTasks.isEmpty {
                    ProgressBadge(done: dayTasks.filter(\.done).count, total: dayTasks.count)
                }
            }
            .frame(height: 20)

            if dayTasks.isEmpty {
                Text("No tasks for this day yet.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(dayTasks) { task in
                                TaskRow(task: task,
                                        onToggle: { withAnimation(.easeInOut(duration: 0.2)) { store.toggle(task.id) } },
                                        onDelete: { withAnimation(.easeInOut(duration: 0.2)) { store.delete(task.id) } })
                                    .id(task.id)
                            }
                        }
                    }
                    .frame(maxHeight: 190)
                    .fixedSize(horizontal: false, vertical: true)
                    // Soft edge, so a long list doesn't end in a hard cut. It only
                    // covers row padding when scrolled to the end.
                    .mask {
                        VStack(spacing: 0) {
                            Color.black
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: 8)
                        }
                    }
                    .onChange(of: scrollTarget) { target in
                        guard let target else { return }
                        // Wait one runloop so the new row is laid out first.
                        DispatchQueue.main.async {
                            withAnimation(.easeOut(duration: 0.25)) {
                                proxy.scrollTo(target, anchor: .bottom)
                            }
                            scrollTarget = nil
                        }
                    }
                }
            }

            composer
            swatches
        }
    }

    /// Laid out like a task row, with a plus in the picked color where the ring goes.
    private var composer: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(pickedColor)
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
                .onTapGesture { titleFocused = true }
            TextField("Add a task", text: $newTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($titleFocused)
                .onSubmit(addTask)
            Button(action: addTask) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(canAdd ? Theme.glyph(on: colorIndex) : Color.secondary)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(canAdd ? pickedColor : Theme.fillHover))
            }
            .buttonStyle(.plain)
            .disabled(!canAdd)
            .help("Add task")
        }
        .padding(.leading, 8)
        .padding(.trailing, 5)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.fill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(titleFocused ? pickedColor : Color.primary.opacity(0.1),
                              lineWidth: 1)
        )
        .animation(.easeOut(duration: 0.15), value: titleFocused)
    }

    private var swatches: some View {
        HStack(spacing: 0) {
            ForEach(0..<TaskPalette.colors.count, id: \.self) { i in
                Swatch(color: TaskPalette.color(i), selected: colorIndex == i)
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.15)) { colorIndex = i }
                    }
                    .help(TaskPalette.names[i])
                if i < TaskPalette.colors.count - 1 { Spacer(minLength: 0) }
            }
        }
    }

    private func addTask() {
        guard canAdd else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            store.add(title: newTitle, day: selectedKey, colorIndex: colorIndex)
        }
        scrollTarget = store.tasks.last?.id
        newTitle = ""
        titleFocused = true
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Menu {
                Toggle("Reminders", isOn: $reminders.enabled)
                Toggle("Launch at login", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
                Divider()
                Button("Quit TaskCal") { NSApp.terminate(nil) }
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            .menuStyle(.borderlessButton)
            .tint(.secondary)
            .fixedSize()
            .padding(.leading, -4)      // Cancels the menu's own inset.

            Spacer()

            Text(store.problem ?? model.loginNote ?? todaySummary)
                .font(.system(size: 11))
                .foregroundStyle(store.problem == nil ? Color.secondary : Color.red)
                .lineLimit(1)
        }
    }

    private var todaySummary: String {
        let left = store.tasks(on: DayKey.today).filter { !$0.done }.count
        switch left {
        case 0: return "Today is all clear"
        case 1: return "1 task left today"
        default: return "\(left) tasks left today"
        }
    }
}

// MARK: - Month grid

private struct MonthGrid: View {
    let month: Date
    @Binding var selected: Date
    @ObservedObject var store: TaskStore

    private var cal: Calendar { Calendar.current }

    private var weekdays: [(symbol: String, isWeekend: Bool)] { MonthLayout.weekdays(calendar: cal) }
    private var cells: [Date?] { MonthLayout.cells(for: month, calendar: cal) }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(Array(weekdays.enumerated()), id: \.offset) { _, day in
                Text(day.0)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .opacity(day.1 ? 0.7 : 1)
                    .padding(.bottom, 2)
            }
            ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                if let date {
                    let key = DayKey.key(date)
                    let weekday = cal.component(.weekday, from: date)
                    DayCell(date: date,
                            isSelected: cal.isDate(date, inSameDayAs: selected),
                            isToday: cal.isDateInToday(date),
                            isWeekend: weekday == 1 || weekday == 7,
                            dots: store.tasks(on: key)
                                .filter { !$0.done }
                                .prefix(3)
                                .map { TaskPalette.color($0.colorIndex) })
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.15)) {
                                selected = cal.startOfDay(for: date)
                            }
                        }
                } else {
                    Color.clear.frame(height: 34)
                }
            }
        }
    }
}

private struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let isWeekend: Bool
    let dots: [Color]

    @State private var hovering = false

    private var textColor: Color {
        if isSelected { return .white }
        if isToday { return Theme.accent }
        return isWeekend ? .secondary : .primary
    }

    var body: some View {
        VStack(spacing: 1) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(.system(size: 13, weight: (isToday || isSelected) ? .semibold : .regular, design: .rounded))
                .foregroundStyle(textColor)
                .frame(width: 28, height: 28)
                .background {
                    if isSelected {
                        Circle().fill(Theme.gradient)
                    } else if isToday {
                        Circle().strokeBorder(Theme.accent, lineWidth: 1.5)
                    } else if hovering {
                        Circle().fill(Theme.fillHover)
                    }
                }
            // One dot per unfinished task (up to 3), in the task's color.
            HStack(spacing: 2) {
                ForEach(Array(dots.enumerated()), id: \.offset) { _, c in
                    Circle().fill(c).frame(width: 5, height: 5)
                }
            }
            .frame(height: 5)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 34)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

// MARK: - Pieces

private struct IconButton: View {
    let systemName: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(Circle().fill(hovering ? Theme.fillHover : Theme.fill))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
    }
}

private struct ProgressBadge: View {
    let done: Int
    let total: Int

    private var fraction: CGFloat { total == 0 ? 0 : CGFloat(done) / CGFloat(total) }
    private var complete: Bool { total > 0 && done == total }
    private var ringColor: Color { complete ? TaskPalette.color(3) : Theme.accent }

    var body: some View {
        HStack(spacing: 6) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.1), lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if complete {
                    Image(systemName: "checkmark")
                        .font(.system(size: 7, weight: .heavy))
                        .foregroundStyle(ringColor)
                }
            }
            .frame(width: 16, height: 16)
            .animation(.easeInOut(duration: 0.25), value: fraction)

            Text(complete ? "All done" : "\(done)/\(total)")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

private struct Swatch: View {
    let color: Color
    let selected: Bool

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(color, lineWidth: 2)
                .frame(width: 24, height: 24)
                .opacity(selected ? 1 : 0)
            Circle()
                .fill(color)
                .frame(width: selected ? 14 : 16, height: selected ? 14 : 16)
        }
        .frame(width: 26, height: 26)
        .contentShape(Circle())
    }
}

private struct TaskRow: View {
    let task: TaskItem
    let onToggle: () -> Void
    let onDelete: () -> Void

    @State private var hovering = false
    private var color: Color { TaskPalette.color(task.colorIndex) }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onToggle) {
                ZStack {
                    Circle().strokeBorder(color, lineWidth: 1.8)
                    if task.done {
                        Circle().fill(color)
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .heavy))
                            .foregroundStyle(Theme.glyph(on: task.colorIndex))
                    }
                }
                .frame(width: 18, height: 18)
                // Without this, only the ring's outline is clickable.
                .padding(4)
                .contentShape(Circle())
                .padding(-4)
            }
            .buttonStyle(.plain)
            .help(task.done ? "Mark as not done" : "Mark as done")

            Text(task.title)
                .font(.system(size: 13))
                .strikethrough(task.done, color: .secondary)
                .foregroundStyle(task.done ? Color.secondary : Color.primary)
                .lineLimit(2)
                .help(task.title)

            Spacer(minLength: 4)

            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(hovering ? Theme.fillHover : .clear))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .opacity(hovering ? 1 : 0.6)
            .help("Delete task")
        }
        .padding(.vertical, 6)
        .padding(.leading, 8)
        .padding(.trailing, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(hovering ? Theme.fill : .clear)
        )
        .onHover { hovering = $0 }
    }
}
