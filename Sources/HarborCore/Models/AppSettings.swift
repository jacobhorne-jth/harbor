import Foundation

public enum HarborSection: String, Codable, CaseIterable, Sendable, Identifiable {
    case today
    case inbox
    case calendar
    case tasks
    case habits
    case timeBlocks
    case lists
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .today: return "Today"
        case .inbox: return "Inbox"
        case .calendar: return "Calendar"
        case .tasks: return "Tasks"
        case .habits: return "Habits"
        case .timeBlocks: return "Time Blocks"
        case .lists: return "Lists"
        case .settings: return "Settings"
        }
    }

    public var systemImage: String {
        switch self {
        case .today: return "sun.max"
        case .inbox: return "tray"
        case .calendar: return "calendar"
        case .tasks: return "checkmark.circle"
        case .habits: return "flame"
        case .timeBlocks: return "clock"
        case .lists: return "bag"
        case .settings: return "gearshape"
        }
    }
}

public enum AppearanceMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public enum CalendarViewMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case day
    case week
    case month
    case agenda

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .day: return "Day"
        case .week: return "Week"
        case .month: return "Month"
        case .agenda: return "Agenda"
        }
    }
}

public struct AppSettings: Codable, Sendable, Equatable {
    public var appearanceMode: AppearanceMode
    /// 1 = Sunday, 2 = Monday.
    public var weekStartsOn: Int
    public var showTasksOnCalendar: Bool
    public var showDeadlinesOnCalendar: Bool
    public var showHolidaysOnCalendar: Bool
    public var showBirthdaysOnCalendar: Bool
    public var defaultTaskList: TaskListType
    public var defaultCalendarMode: CalendarViewMode
    public var calendarScrollHour: Int
    public var sidebarCollapsed: Bool
    public var hiddenCategoryIDs: [UUID]

    public init(
        appearanceMode: AppearanceMode = .system,
        weekStartsOn: Int = 1,
        showTasksOnCalendar: Bool = true,
        showDeadlinesOnCalendar: Bool = true,
        showHolidaysOnCalendar: Bool = true,
        showBirthdaysOnCalendar: Bool = true,
        defaultTaskList: TaskListType = .haveToDo,
        defaultCalendarMode: CalendarViewMode = .week,
        calendarScrollHour: Int = 7,
        sidebarCollapsed: Bool = false,
        hiddenCategoryIDs: [UUID] = []
    ) {
        self.appearanceMode = appearanceMode
        self.weekStartsOn = weekStartsOn == 2 ? 2 : 1
        self.showTasksOnCalendar = showTasksOnCalendar
        self.showDeadlinesOnCalendar = showDeadlinesOnCalendar
        self.showHolidaysOnCalendar = showHolidaysOnCalendar
        self.showBirthdaysOnCalendar = showBirthdaysOnCalendar
        self.defaultTaskList = defaultTaskList
        self.defaultCalendarMode = defaultCalendarMode
        self.calendarScrollHour = max(0, min(20, calendarScrollHour))
        self.sidebarCollapsed = sidebarCollapsed
        self.hiddenCategoryIDs = hiddenCategoryIDs
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.appearanceMode = try c.decodeIfPresent(AppearanceMode.self, forKey: .appearanceMode) ?? .system
        let ws = try c.decodeIfPresent(Int.self, forKey: .weekStartsOn) ?? 1
        self.weekStartsOn = ws == 2 ? 2 : 1
        self.showTasksOnCalendar = try c.decodeIfPresent(Bool.self, forKey: .showTasksOnCalendar) ?? true
        self.showDeadlinesOnCalendar = try c.decodeIfPresent(Bool.self, forKey: .showDeadlinesOnCalendar) ?? true
        self.showHolidaysOnCalendar = try c.decodeIfPresent(Bool.self, forKey: .showHolidaysOnCalendar) ?? true
        self.showBirthdaysOnCalendar = try c.decodeIfPresent(Bool.self, forKey: .showBirthdaysOnCalendar) ?? true
        self.defaultTaskList = try c.decodeIfPresent(TaskListType.self, forKey: .defaultTaskList) ?? .haveToDo
        self.defaultCalendarMode = try c.decodeIfPresent(CalendarViewMode.self, forKey: .defaultCalendarMode) ?? .week
        self.calendarScrollHour = max(0, min(20, try c.decodeIfPresent(Int.self, forKey: .calendarScrollHour) ?? 7))
        self.sidebarCollapsed = try c.decodeIfPresent(Bool.self, forKey: .sidebarCollapsed) ?? false
        self.hiddenCategoryIDs = try c.decodeIfPresent([UUID].self, forKey: .hiddenCategoryIDs) ?? []
    }

    public static let `default` = AppSettings()
}
