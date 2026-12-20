import Foundation

public struct TimeBlock: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var activityName: String
    public var notes: String
    public var categoryID: UUID?
    public var labelIDs: [UUID]
    public var startedAt: Date
    public var endedAt: Date?
    /// Optional manually adjusted duration (typically rounded to 15-minute increments).
    /// Stored separately from the original timestamps.
    public var adjustedDurationSeconds: Int?
    public var linkedTaskID: UUID?
    public var linkedEventID: UUID?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        activityName: String = "",
        notes: String = "",
        categoryID: UUID? = nil,
        labelIDs: [UUID] = [],
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        adjustedDurationSeconds: Int? = nil,
        linkedTaskID: UUID? = nil,
        linkedEventID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.activityName = activityName
        self.notes = notes
        self.categoryID = categoryID
        self.labelIDs = labelIDs
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.adjustedDurationSeconds = adjustedDurationSeconds.map { max(0, $0) }
        self.linkedTaskID = linkedTaskID
        self.linkedEventID = linkedEventID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var isActive: Bool { endedAt == nil }

    public func rawElapsedSeconds(now: Date = Date()) -> Int {
        let end = endedAt ?? now
        return max(0, Int(end.timeIntervalSince(startedAt).rounded()))
    }

    public func effectiveDurationSeconds(now: Date = Date()) -> Int {
        if let adjustedDurationSeconds, endedAt != nil {
            return max(0, adjustedDurationSeconds)
        }
        return rawElapsedSeconds(now: now)
    }

    public func displayTitle(categoriesByID: [UUID: HarborCategory]) -> String {
        let trimmed = activityName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        if let categoryID, let category = categoriesByID[categoryID] {
            return category.name
        }
        return "Untitled"
    }
}

public enum TimeRangePreset: String, CaseIterable, Sendable, Identifiable {
    case day
    case week
    case month
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .day: return "Day"
        case .week: return "Week"
        case .month: return "Month"
        case .custom: return "Custom"
        }
    }
}

public struct DateIntervalRange: Sendable, Equatable, Hashable {
    public var start: Date
    public var end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = max(start, end)
    }

    public func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }
}
