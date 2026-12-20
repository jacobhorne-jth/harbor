import Foundation

public enum HabitKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case boolean
    case count
    case quantity
    case duration
    case avoidance
    case frequency

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .boolean: return "Check-in"
        case .count: return "Count"
        case .quantity: return "Quantity"
        case .duration: return "Duration"
        case .avoidance: return "Avoid"
        case .frequency: return "Weekly"
        }
    }

    public var defaultUnit: String {
        switch self {
        case .boolean: return ""
        case .count: return "times"
        case .quantity: return "units"
        case .duration: return "min"
        case .avoidance: return ""
        case .frequency: return "×/wk"
        }
    }

    public var defaultTarget: Double {
        switch self {
        case .boolean: return 1
        case .count: return 2
        case .quantity: return 1
        case .duration: return 30
        case .avoidance: return 1
        case .frequency: return 3
        }
    }

    public var usesIncrementalValue: Bool {
        switch self {
        case .count, .quantity, .duration: return true
        case .boolean, .avoidance, .frequency: return false
        }
    }
}

public enum HabitLogStatus: String, Codable, Sendable, Equatable {
    case completed
    case partial
    case missed
    case skipped
    case pending
    case unscheduled
}

public struct Habit: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public var name: String
    public var kind: HabitKind
    public var targetValue: Double
    public var unit: String
    public var categoryID: UUID?
    /// 1 = Sunday ... 7 = Saturday. Empty or all 7 means every day.
    public var scheduledWeekdays: [Int]
    public var sortOrder: Int
    public var isArchived: Bool
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        kind: HabitKind = .boolean,
        targetValue: Double? = nil,
        unit: String? = nil,
        categoryID: UUID? = nil,
        scheduledWeekdays: [Int] = [],
        sortOrder: Int = 0,
        isArchived: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.targetValue = max(1, targetValue ?? kind.defaultTarget)
        self.unit = unit ?? kind.defaultUnit
        self.categoryID = categoryID
        self.scheduledWeekdays = Array(Set(scheduledWeekdays.filter { (1...7).contains($0) })).sorted()
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }

    public func isScheduled(on date: Date, calendar: Calendar = .current) -> Bool {
        if kind == .frequency { return true }
        if scheduledWeekdays.isEmpty || scheduledWeekdays.count == 7 { return true }
        let weekday = calendar.component(.weekday, from: date)
        return scheduledWeekdays.contains(weekday)
    }

    public var targetSummary: String {
        let formattedTarget: String
        if targetValue == targetValue.rounded() {
            formattedTarget = "\(Int(targetValue))"
        } else {
            formattedTarget = String(format: "%.1f", targetValue)
        }
        switch kind {
        case .boolean:
            return ""
        case .avoidance:
            return "Avoid"
        case .frequency:
            return "\(formattedTarget)× / wk"
        case .count, .quantity, .duration:
            let trimmedUnit = unit.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmedUnit.isEmpty ? "\(formattedTarget)" : "\(formattedTarget) \(trimmedUnit)"
        }
    }
}

public struct HabitEntry: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let habitID: UUID
    /// Local calendar day string "YYYY-MM-DD" so overnight/DST changes never shift entries.
    public let dayKey: String
    public var value: Double
    public var isSkipped: Bool
    public var isFailed: Bool
    public var notes: String
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        habitID: UUID,
        dayKey: String,
        value: Double = 0,
        isSkipped: Bool = false,
        isFailed: Bool = false,
        notes: String = "",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.habitID = habitID
        self.dayKey = dayKey
        self.value = max(0, value)
        self.isSkipped = isSkipped
        self.isFailed = isFailed
        self.notes = notes
        self.updatedAt = updatedAt
    }
}
