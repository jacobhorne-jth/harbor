import Foundation

public struct CalendarEvent: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var title: String
    public var notes: String
    public var location: String
    public var startAt: Date
    public var endAt: Date
    public var isAllDay: Bool
    public var categoryID: UUID?
    public var labelIDs: [UUID]
    public var recurrence: RecurrenceRule?
    public var reminderMinutes: Int?
    /// Optional link to an existing task record representing a scheduled work session.
    public var linkedTaskID: UUID?
    public var externalSource: String?
    public var externalID: String?
    public var externalUpdatedAt: Date?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        location: String = "",
        startAt: Date,
        endAt: Date,
        isAllDay: Bool = false,
        categoryID: UUID? = nil,
        labelIDs: [UUID] = [],
        recurrence: RecurrenceRule? = nil,
        reminderMinutes: Int? = nil,
        linkedTaskID: UUID? = nil,
        externalSource: String? = nil,
        externalID: String? = nil,
        externalUpdatedAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.location = location
        self.startAt = startAt
        self.endAt = max(endAt, isAllDay ? startAt : startAt.addingTimeInterval(300))
        self.isAllDay = isAllDay
        self.categoryID = categoryID
        self.labelIDs = labelIDs
        self.recurrence = recurrence
        self.reminderMinutes = reminderMinutes
        self.linkedTaskID = linkedTaskID
        self.externalSource = externalSource
        self.externalID = externalID
        self.externalUpdatedAt = externalUpdatedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var durationSeconds: TimeInterval {
        max(0, endAt.timeIntervalSince(startAt))
    }

    public func isMultiDay(calendar: Calendar = .current) -> Bool {
        if isAllDay {
            let startDay = calendar.startOfDay(for: startAt)
            let endDay = calendar.startOfDay(for: endAt)
            return endDay > startDay
        }
        return !calendar.isDate(startAt, inSameDayAs: endAt)
    }
}

public struct CalendarEventOccurrence: Identifiable, Sendable, Equatable, Hashable {
    public let id: String
    public let event: CalendarEvent
    public let startAt: Date
    public let endAt: Date

    public init(event: CalendarEvent, startAt: Date, endAt: Date) {
        self.event = event
        self.startAt = startAt
        self.endAt = endAt
        self.id = "\(event.id.uuidString)_\(Int64(startAt.timeIntervalSince1970))"
    }

    public var durationSeconds: TimeInterval {
        max(0, endAt.timeIntervalSince(startAt))
    }
}
