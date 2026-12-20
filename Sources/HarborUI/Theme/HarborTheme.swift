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
    // Spacing scale
    public static let spaceXS: CGFloat = 6
    public static let spaceSM: CGFloat = 10
    public static let spaceMD: CGFloat = 14
    public static let spaceLG: CGFloat = 20
    public static let spaceXL: CGFloat = 28

    // Generous architectural geometry tokens
    public static let sidebarWidth: CGFloat = 200
    public static let panelRadius: CGFloat = 8
    public static let controlRadius: CGFloat = 6
    public static let chipRadius: CGFloat = 4
    public static let panelHeaderHeight: CGFloat = 46
    public static let controlHeight: CGFloat = 34
    public static let inputHeight: CGFloat = 40
    public static let contentMaxWidth: CGFloat = 1140

    // Distinctive editorial accent (deep ink in Light, warm off-white in Dark)
    public static func inkPrimary(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.933, green: 0.929, blue: 0.914) // #EEECE9
            : Color(red: 0.110, green: 0.110, blue: 0.122) // #1C1C1F
    }

    public static func inkOnPrimary(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.086, green: 0.086, blue: 0.094) // #161618
            : Color(red: 0.980, green: 0.976, blue: 0.969) // #FAF9F7
    }

    // Muted editorial status colors
    public static let overdueColor = Color(red: 0.788, green: 0.290, blue: 0.247) // #C94A3F
    public static let warningColor = Color(red: 0.776, green: 0.498, blue: 0.090) // #C67F17
    public static let subtleAccent = Color(red: 0.235, green: 0.365, blue: 0.490) // #3C5D7D (deep slate blue)
    /// Tasteful default accent for uncategorized calendar events (periwinkle indigo).
    public static let defaultEventAccent = Color(red: 0.435, green: 0.447, blue: 0.741) // #6F72BD

    // Warm paper (Light) / Obsidian (Dark) surface hierarchy
    public static func canvasBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.078, green: 0.078, blue: 0.086) // #141416
            : Color(red: 0.965, green: 0.961, blue: 0.945) // #F6F5F1
    }

    public static func sidebarBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.059, green: 0.059, blue: 0.067) // #0F0F11
            : Color(red: 0.941, green: 0.937, blue: 0.918) // #F0EFEA
    }

    public static func panelBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.106, green: 0.106, blue: 0.118) // #1B1B1E
            : Color.white
    }

    public static func panelHeaderBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.129, green: 0.129, blue: 0.145) // #212125
            : Color(red: 0.980, green: 0.976, blue: 0.965) // #FAF9F6
    }

    public static func controlSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.153, green: 0.153, blue: 0.169) // #27272B
            : Color(red: 0.949, green: 0.945, blue: 0.925) // #F2F1EC
    }

    public static func hoverSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.045)
            : Color(red: 0.110, green: 0.110, blue: 0.122).opacity(0.035)
    }

    public static func selectedSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.09)
            : Color(red: 0.110, green: 0.110, blue: 0.122).opacity(0.07)
    }

    public static func border(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.11)
            : Color(red: 0.110, green: 0.110, blue: 0.122).opacity(0.11)
    }

    public static func borderSubtle(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.07)
            : Color(red: 0.110, green: 0.110, blue: 0.122).opacity(0.07)
    }

    public static func borderStrong(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.20)
            : Color(red: 0.110, green: 0.110, blue: 0.122).opacity(0.19)
    }

    // Compatibility aliases
    public static let hairline = Color.primary.opacity(0.10)
    public static let subtleFill = Color.primary.opacity(0.04)
    public static let activeTint = subtleAccent.opacity(0.12)

    public static func categoryColor(for categoryID: UUID?, in categoriesByID: [UUID: HarborCategory]) -> Color {
        guard let categoryID, let category = categoriesByID[categoryID] else {
            return Color.secondary
        }
        return Color(harborHex: category.colorHex)
    }

    /// Returns the saturated category color, or Harbor's default sapphire accent when uncategorized.
    public static func eventCategoryColor(for categoryID: UUID?, in categoriesByID: [UUID: HarborCategory]) -> Color {
        guard let categoryID, let category = categoriesByID[categoryID] else {
            return defaultEventAccent
        }
        return Color(harborHex: category.colorHex)
    }

    /// Solid event fill using the category's true color (matching sidebar checkboxes and pickers)
    /// paired with crisp dark ink. Only lifts extremely dark custom colors so text stays legible.
    public static func eventFillColor(
        for categoryID: UUID?,
        in categoriesByID: [UUID: HarborCategory],
        colorScheme: ColorScheme,
        isPast: Bool = false
    ) -> Color {
        let base = eventCategoryColor(for: categoryID, in: categoriesByID)
        #if os(macOS)
        let nsBase = NSColor(base).usingColorSpace(.sRGB) ?? NSColor(defaultEventAccent)
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        nsBase.getHue(&h, saturation: &s, brightness: &b, alpha: &a)

        let minBrightness: CGFloat = 0.52
        let adjustedBri = b < minBrightness ? minBrightness : b
        if !isPast {
            if adjustedBri == b {
                return base
            }
            return Color(nsColor: NSColor(hue: h, saturation: s, brightness: adjustedBri, alpha: 1.0))
        }

        // Slightly tone down past events while keeping them opaque and true to the category hue (no white-washing).
        let pastBri = adjustedBri * (colorScheme == .dark ? 0.80 : 0.90)
        let pastSat = s * 0.88
        return Color(nsColor: NSColor(hue: h, saturation: pastSat, brightness: max(0.45, pastBri), alpha: 1.0))
        #else
        return isPast ? base.opacity(0.78) : base
        #endif
    }

    /// Consistent crisp dark ink for calendar event blocks (titles, times, locations).
    public static func contrastingInk(on background: Color) -> Color {
        Color(red: 0.075, green: 0.078, blue: 0.094) // #131418
    }

    public static func performSnapHaptic() {
        #if os(macOS)
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        #endif
    }

    /// Unified Todoist-style date colors: overdue red, today green, tomorrow amber, 2+ days purple.
    public static func taskDateColor(
        for date: Date,
        reference: Date = Date(),
        calendar: Calendar = .current
    ) -> Color {
        let dayStart = calendar.startOfDay(for: date)
        let todayStart = calendar.startOfDay(for: reference)
        if dayStart < todayStart {
            return Color(red: 0.937, green: 0.267, blue: 0.267) // #EF4444 red
        }
        if dayStart == todayStart {
            return Color(red: 0.133, green: 0.773, blue: 0.369) // #22C55E green
        }
        if let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: todayStart), dayStart == tomorrowStart {
            return Color(red: 0.961, green: 0.620, blue: 0.043) // #F59E0B yellow/amber
        }
        return Color(red: 0.545, green: 0.361, blue: 0.965) // #8B5CF6 purple
    }

    public static func priorityColor(for priority: TaskPriority) -> Color {
        switch priority {
        case .high: return overdueColor
        case .medium: return warningColor
        case .low: return subtleAccent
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
