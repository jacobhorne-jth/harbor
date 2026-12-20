import Foundation

public enum RecurrenceFrequency: String, Codable, CaseIterable, Sendable, Identifiable {
    case daily
    case weekly
    case monthly
    case yearly

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        case .monthly: return "Monthly"
        case .yearly: return "Yearly"
        }
    }
}

public struct RecurrenceRule: Codable, Sendable, Equatable, Hashable {
    public var frequency: RecurrenceFrequency
    public var interval: Int
    /// Calendar weekday numbers: 1 = Sunday ... 7 = Saturday.
    public var weekdays: [Int]
    public var endDate: Date?

    public init(
        frequency: RecurrenceFrequency,
        interval: Int = 1,
        weekdays: [Int] = [],
        endDate: Date? = nil
    ) {
        self.frequency = frequency
        self.interval = max(1, interval)
        self.weekdays = Array(Set(weekdays.filter { (1...7).contains($0) })).sorted()
        self.endDate = endDate
    }

    public var shortLabel: String {
        let base: String
        if interval == 1 {
            switch frequency {
            case .daily:
                base = "Daily"
            case .weekly:
                if weekdays.count == 5 && weekdays == [2, 3, 4, 5, 6] {
                    return "Weekdays"
                }
                if weekdays.count == 1, let day = weekdays.first {
                    return "Every \(Self.weekdayName(day))"
                }
                if !weekdays.isEmpty {
                    let names = weekdays.map { Self.shortWeekdayName($0) }.joined(separator: ", ")
                    return "Weekly (\(names))"
                }
                base = "Weekly"
            case .monthly:
                base = "Monthly"
            case .yearly:
                base = "Yearly"
            }
        } else {
            switch frequency {
            case .daily: base = "Every \(interval) days"
            case .weekly: base = "Every \(interval) weeks"
            case .monthly: base = "Every \(interval) months"
            case .yearly: base = "Every \(interval) years"
            }
        }
        return base
    }

    public static func weekdayName(_ weekday: Int) -> String {
        switch weekday {
        case 1: return "Sunday"
        case 2: return "Monday"
        case 3: return "Tuesday"
        case 4: return "Wednesday"
        case 5: return "Thursday"
        case 6: return "Friday"
        case 7: return "Saturday"
        default: return ""
        }
    }

    public static func shortWeekdayName(_ weekday: Int) -> String {
        switch weekday {
        case 1: return "Sun"
        case 2: return "Mon"
        case 3: return "Tue"
        case 4: return "Wed"
        case 5: return "Thu"
        case 6: return "Fri"
        case 7: return "Sat"
        default: return ""
        }
    }
}
