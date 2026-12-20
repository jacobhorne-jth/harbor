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
    public static let spaceLG: CGFloat = 16
    public static let spaceXL: CGFloat = 24

    // Geometry tokens (structured minimalism: modest, blocky radii)
    public static let panelRadius: CGFloat = 8
    public static let controlRadius: CGFloat = 5
    public static let chipRadius: CGFloat = 4
    public static let panelHeaderHeight: CGFloat = 38
    public static let contentMaxWidth: CGFloat = 1040

    // Accent & state colors
    public static let overdueColor = Color(red: 0.84, green: 0.25, blue: 0.24)
    public static let warningColor = Color(red: 0.86, green: 0.55, blue: 0.12)

    // Structured surface hierarchy
    public static func canvasBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.070, green: 0.071, blue: 0.078) // #121214
            : Color(red: 0.953, green: 0.953, blue: 0.961) // #F3F3F5
    }

    public static func sidebarBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.055, green: 0.055, blue: 0.063) // #0E0E10
            : Color(red: 0.929, green: 0.929, blue: 0.941) // #EDEDF0
    }

    public static func panelBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.102, green: 0.102, blue: 0.114) // #1A1A1D
            : Color.white
    }

    public static func panelHeaderBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.122, green: 0.122, blue: 0.137) // #1F1F23
            : Color(red: 0.976, green: 0.976, blue: 0.984) // #F9F9FB
    }

    public static func controlSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.145, green: 0.145, blue: 0.161) // #252529
            : Color(red: 0.953, green: 0.953, blue: 0.961) // #F3F3F5
    }

    public static func hoverSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.04)
            : Color.black.opacity(0.03)
    }

    public static func selectedSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.085)
            : Color.black.opacity(0.065)
    }

    public static func border(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.095)
            : Color.black.opacity(0.095)
    }

    public static func borderSubtle(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.06)
            : Color.black.opacity(0.06)
    }

    public static func borderStrong(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.16)
            : Color.black.opacity(0.16)
    }

    // Legacy alias kept for views not yet migrated to scheme-aware borders
    public static let hairline = Color.primary.opacity(0.085)
    public static let subtleFill = Color.primary.opacity(0.04)
    public static let activeTint = Color.accentColor.opacity(0.10)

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
