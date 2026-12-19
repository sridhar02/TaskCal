import AppKit
import SwiftUI

struct TaskItem: Codable, Identifiable, Equatable {
    var id = UUID()
    /// Local calendar day, "yyyy-MM-dd".
    var day: String
    var title: String
    var colorIndex: Int
    var done: Bool = false
    var createdAt = Date()
}

enum TaskPalette {
    /// Coral, Apricot, Sun, Mint, Lagoon, Sky, Lavender, Rose
    static let hex: [UInt32] = [
        0xFF6B6B, 0xFF9F5A, 0xF7C948, 0x3DD598,
        0x2EC4DA, 0x5B8DEF, 0x9B7BF7, 0xF472B6
    ]
    static let names = ["Coral", "Apricot", "Sun", "Mint", "Lagoon", "Sky", "Lavender", "Rose"]

    static let colors: [NSColor] = hex.map { v in
        NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255,
                 green: CGFloat((v >> 8) & 0xFF) / 255,
                 blue: CGFloat(v & 0xFF) / 255,
                 alpha: 1)
    }

    static func nsColor(_ index: Int) -> NSColor {
        let n = colors.count
        return colors[((index % n) + n) % n]
    }

    static func color(_ index: Int) -> Color {
        Color(nsColor: nsColor(index))
    }
}

enum DayKey {
    static func key(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    static var today: String { key(Date()) }
}

/// Pure month-grid math, kept out of the view so it can be tested.
enum MonthLayout {
    /// Leading/trailing nils pad the month to whole weeks.
    static func cells(for month: Date, calendar cal: Calendar) -> [Date?] {
        let first = cal.startOfMonth(month)
        let offset = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        let count = cal.range(of: .day, in: .month, for: first)?.count ?? 30
        var result: [Date?] = Array(repeating: nil, count: offset)
        for d in 0..<count {
            result.append(cal.date(byAdding: .day, value: d, to: first))
        }
        while result.count % 7 != 0 { result.append(nil) }
        return result
    }

    /// Weekday headers in the calendar's first-weekday order.
    static func weekdays(calendar cal: Calendar) -> [(symbol: String, isWeekend: Bool)] {
        let symbols = cal.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { i in
            let idx = (cal.firstWeekday - 1 + i) % 7      // 0 = Sunday
            return (symbols[idx], idx == 0 || idx == 6)
        }
    }
}

extension Calendar {
    func startOfMonth(_ date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date)) ?? startOfDay(for: date)
    }
}
