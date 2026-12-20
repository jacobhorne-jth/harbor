import SwiftUI
import HarborCore

public extension Color {
    init(harborHex hex: String) {
        let rgb = HexColorParser.rgb(hex)
        self.init(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    func toHarborHex() -> String {
        #if os(macOS)
        let nsColor = NSColor(self).usingColorSpace(.sRGB) ?? .gray
        return HexColorParser.hex(
            red: Double(nsColor.redComponent),
            green: Double(nsColor.greenComponent),
            blue: Double(nsColor.blueComponent)
        )
        #else
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return HexColorParser.hex(red: Double(r), green: Double(g), blue: Double(b))
        #endif
    }
}

public enum HarborTheme {
    // Spacing scale (4pt base unit)
    public static let spaceXS: CGFloat = 4
    public static let spaceSM: CGFloat = 8
    public static let spaceMD: CGFloat = 12
    public static let spaceLG: CGFloat = 20
    public static let spaceXL: CGFloat = 28

    // Subtle semantic surfaces
    public static let hairline = Color.primary.opacity(0.08)
    public static let subtleFill = Color.primary.opacity(0.04)
    public static let activeTint = Color.accentColor.opacity(0.10)
    public static let overdueColor = Color(red: 0.85, green: 0.25, blue: 0.24)
    public static let warningColor = Color(red: 0.88, green: 0.56, blue: 0.12)

    public static func categoryColor(for categoryID: UUID?, in categoriesByID: [UUID: HarborCategory]) -> Color {
        guard let categoryID, let category = categoriesByID[categoryID] else {
            return Color.secondary
        }
        return Color(harborHex: category.colorHex)
    }

    public static func priorityColor(for priority: TaskPriority) -> Color {
        switch priority {
        case .high: return overdueColor
        case .medium: return warningColor
        case .low: return Color.accentColor
        case .none: return Color.secondary
        }
    }

    public static func shortDateLabel(_ date: Date, hasTime: Bool = false, reference: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: reference) {
            if hasTime {
                return timeFormatter.string(from: date)
            }
            return "Today"
        }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: reference),
           calendar.isDate(date, inSameDayAs: tomorrow) {
            return hasTime ? "Tomorrow, \(timeFormatter.string(from: date))" : "Tomorrow"
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: reference),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return hasTime ? "Yesterday, \(timeFormatter.string(from: date))" : "Yesterday"
        }
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: reference)
        let formatter = sameYear ? monthDayFormatter : monthDayYearFormatter
        let dayText = formatter.string(from: date)
        return hasTime ? "\(dayText), \(timeFormatter.string(from: date))" : dayText
    }

    public static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    public static let monthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMM d")
        return f
    }()

    public static let monthDayYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMM d y")
        return f
    }()

    public static let fullDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEEE, MMMM d")
        return f
    }()

    public static let weekdayShortFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEE")
        return f
    }()

    public static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMM y")
        return f
    }()

    public static let hourLabelFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("h a")
        return f
    }()
}

public extension AppearanceMode {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
