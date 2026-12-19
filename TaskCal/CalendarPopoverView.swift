import AppKit
import SwiftUI

enum Theme {
    static let accent = Color(red: 0.42, green: 0.39, blue: 1.0)      // #6B63FF
    static let accent2 = Color(red: 0.66, green: 0.48, blue: 0.98)    // #A87AFA
    static let accentSoft = Color(red: 0.42, green: 0.39, blue: 1.0).opacity(0.16)
    static let card = Color.primary.opacity(0.045)
    static let cardHover = Color.primary.opacity(0.09)
    static let gradient = LinearGradient(colors: [accent, accent2],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct CalendarPopoverView: View {
    @ObservedObject var store: TaskStore
    @ObservedObject var reminders: ReminderManager

    @State private var month: Date = Calendar.current.startOfMonth(Date())
    @State private var selected: Date = Calendar.current.startOfDay(for: Date())
    @State private var newTitle = ""
    @AppStorage("lastColorIndex") private var colorIndex = 5
    @State private var launchAtLogin = LoginItem.isEnabled
    @State private var loginNote: String?
    @FocusState private var titleFocused: Bool
    /// Set after adding a task so the list scrolls to it.
    @State private var scrollTarget: UUID?

    private var cal: Calendar { Calendar.current }
    private var selectedKey: String { DayKey.key(selected) }
    private var dayTasks: [TaskItem] { store.tasks(on: selectedKey) }
    private var canAdd: Bool { !newTitle.trimmingCharacters(in: .whitespaces).isEmpty }
    private var pickedColor: Color { TaskPalette.color(colorIndex) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            MonthGrid(month: month, selected: $selected, store: store)
                .animation(.easeInOut(duration: 0.18), value: month)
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
            Text(month, format: .dateTime.month(.wide))
                .font(.system(size: 20, weight: .bold, design: .rounded))
            Text(month, format: .dateTime.year())
                .font(.system(size: 20, weight: .regular, design: .rounded))
                .foregroundStyle(.secondary)
            Spacer()
            IconButton(systemName: "chevron.left", help: "Previous month") { shiftMonth(-1) }
            Button(action: goToday) {
                Text("Today")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.accentSoft))
            }
            .buttonStyle(.plain)
            .help("Jump to today")
            IconButton(systemName: "chevron.right", help: "Next month") { shiftMonth(1) }
        }
    }

    private func shiftMonth(_ by: Int) {
        if let m = cal.date(byAdding: .month, value: by, to: month) { month = m }
    }

    private func goToday() {
        let now = Date()
        month = cal.startOfMonth(now)
        selected = cal.startOfDay(for: now)
    }

    // MARK: Tasks

    private var taskSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(selected, format: .dateTime.weekday(.wide))
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.8)
                        .textCase(.uppercase)
                        .foregroundStyle(Theme.accent)
                    Text(selected, format: .dateTime.day().month(.wide))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                }
                Spacer()
                if !dayTasks.isEmpty {
                    ProgressBadge(done: dayTasks.filter(\.done).count, total: dayTasks.count)
                }
            }

            if dayTasks.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "sun.max.fill")
                        .foregroundStyle(TaskPalette.color(2))
                    Text("Nothing planned. Add a task below.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 6) {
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
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.card))
    }

    private var composer: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(pickedColor)
                .frame(width: 9, height: 9)
            TextField("Add a task…", text: $newTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($titleFocused)
                .onSubmit(addTask)
            Button(action: addTask) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(canAdd ? pickedColor : Color.secondary.opacity(0.3)))
            }
            .buttonStyle(.plain)
            .disabled(!canAdd)
            .help("Add task")
        }
        .padding(.leading, 11)
        .padding(.trailing, 5)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .textBackgroundColor).opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(titleFocused ? pickedColor.opacity(0.85) : Color.primary.opacity(0.08),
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
                    get: { launchAtLogin },
                    set: { setLaunchAtLogin($0) }
                ))
                Divider()
                Button("Quit TaskCal") { NSApp.terminate(nil) }
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()

            Text(loginNote ?? todaySummary)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 2)
        .onAppear { launchAtLogin = LoginItem.isEnabled }
    }

    private var todaySummary: String {
        let left = store.tasks(on: DayKey.today).filter { !$0.done }.count
        switch left {
        case 0: return "Today is all clear"
        case 1: return "1 task left today"
        default: return "\(left) tasks left today"
        }
    }

    private func setLaunchAtLogin(_ on: Bool) {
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
        LazyVGrid(columns: columns, spacing: 2) {
            ForEach(Array(weekdays.enumerated()), id: \.offset) { _, day in
                Text(day.0)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(day.1 ? Theme.accent.opacity(0.7) : Color.secondary)
                    .padding(.bottom, 4)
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
                    Color.clear.frame(height: 38)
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
        VStack(spacing: 3) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(.system(size: 13, weight: (isToday || isSelected) ? .semibold : .regular, design: .rounded))
                .foregroundStyle(textColor)
                .frame(width: 30, height: 30)
                .background {
                    if isSelected {
                        Circle()
                            .fill(Theme.gradient)
                            .shadow(color: Theme.accent.opacity(0.45), radius: 5, y: 2)
                    } else if isToday {
                        Circle().strokeBorder(Theme.accent, lineWidth: 1.5)
                    } else if hovering {
                        Circle().fill(Theme.cardHover)
                    }
                }
            // One dot per unfinished task (up to 3), in the task's color.
            HStack(spacing: 2) {
                ForEach(Array(dots.enumerated()), id: \.offset) { _, c in
                    Circle().fill(c).frame(width: 4, height: 4)
                }
            }
            .frame(height: 4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 38)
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
                .background(Circle().fill(hovering ? Theme.cardHover : Theme.card))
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
                .foregroundStyle(complete ? ringColor : .secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.primary.opacity(0.05)))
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
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .help(task.done ? "Mark as not done" : "Mark as done")

            Text(task.title)
                .font(.system(size: 13))
                .strikethrough(task.done, color: .secondary)
                .foregroundStyle(task.done ? Color.secondary : Color.primary)
                .lineLimit(2)

            Spacer(minLength: 4)

            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(Theme.cardHover))
            }
            .buttonStyle(.plain)
            .opacity(hovering ? 1 : 0.35)
            .help("Delete task")
        }
        .padding(.vertical, 7)
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(color.opacity(hovering ? 0.18 : 0.10))
        )
        .overlay(alignment: .leading) {
            Capsule()
                .fill(color)
                .frame(width: 3)
                .padding(.vertical, 7)
                .padding(.leading, 4)
        }
        .opacity(task.done ? 0.7 : 1)
        .onHover { hovering = $0 }
    }
}
