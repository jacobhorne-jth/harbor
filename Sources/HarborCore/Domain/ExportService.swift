import Foundation

public struct HarborExportBundle: Codable, Sendable {
    public let exportedAt: Date
    public let schemaVersion: Int
    public let categories: [HarborCategory]
    public let labels: [HarborLabel]
    public let tasks: [TaskItem]
    public let completionRecords: [TaskCompletionRecord]
    public let events: [CalendarEvent]
    public let timeBlocks: [TimeBlock]
    public let habits: [Habit]
    public let habitEntries: [HabitEntry]
    public let shoppingItems: [ShoppingItem]
    public let wishListItems: [WishListItem]
    public let birthdays: [Birthday]
    public let captureItems: [CaptureItem]
    public let settings: AppSettings

    public init(
        exportedAt: Date = Date(),
        schemaVersion: Int = DatabaseMigrations.currentVersion,
        categories: [HarborCategory],
        labels: [HarborLabel],
        tasks: [TaskItem],
        completionRecords: [TaskCompletionRecord],
        events: [CalendarEvent],
        timeBlocks: [TimeBlock],
        habits: [Habit] = [],
        habitEntries: [HabitEntry] = [],
        shoppingItems: [ShoppingItem] = [],
        wishListItems: [WishListItem] = [],
        birthdays: [Birthday] = [],
        captureItems: [CaptureItem] = [],
        settings: AppSettings
    ) {
        self.exportedAt = exportedAt
        self.schemaVersion = schemaVersion
        self.categories = categories
        self.labels = labels
        self.tasks = tasks
        self.completionRecords = completionRecords
        self.events = events
        self.timeBlocks = timeBlocks
        self.habits = habits
        self.habitEntries = habitEntries
        self.shoppingItems = shoppingItems
        self.wishListItems = wishListItems
        self.birthdays = birthdays
        self.captureItems = captureItems
        self.settings = settings
    }
}

public enum ExportService {
    public static func encodeJSON(_ bundle: HarborExportBundle) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(bundle)
    }
}
