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
    public let settings: AppSettings

    public init(
        exportedAt: Date = Date(),
        schemaVersion: Int = 1,
        categories: [HarborCategory],
        labels: [HarborLabel],
        tasks: [TaskItem],
        completionRecords: [TaskCompletionRecord],
        events: [CalendarEvent],
        timeBlocks: [TimeBlock],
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
