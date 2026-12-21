import Foundation

public struct Birthday: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var name: String
    /// 1...12
    public var month: Int
    /// 1...31
    public var day: Int
    public var birthYear: Int?
    public var notes: String
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        month: Int,
        day: Int,
        birthYear: Int? = nil,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.month = max(1, min(12, month))
        self.day = max(1, min(31, day))
        self.birthYear = birthYear
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Returns the calendar date of this birthday in the given year (mapping Feb 29 -> Feb 28 in non-leap years).
    public func occurrenceDate(inYear year: Int, calendar: Calendar = .current) -> Date? {
        var comps = DateComponents(year: year, month: month, day: day)
        if let exact = calendar.date(from: comps),
           calendar.component(.month, from: exact) == month,
           calendar.component(.day, from: exact) == day {
            return calendar.startOfDay(for: exact)
        }
        // Fallback for Feb 29 in non-leap years or invalid day-for-month.
        if month == 2 && day == 29 {
            comps.day = 28
            return calendar.date(from: comps).map { calendar.startOfDay(for: $0) }
        }
        return nil
    }

    public func turningAge(inYear year: Int) -> Int? {
        guard let birthYear, year >= birthYear else { return nil }
        return year - birthYear
    }

    public var shortDateLabel: String {
        let symbols = Calendar.current.shortMonthSymbols
        let monthText = (1...12).contains(month) ? symbols[month - 1] : "\(month)"
        if let birthYear {
            return "\(monthText) \(day), \(birthYear)"
        }
        return "\(monthText) \(day)"
    }

    public func calendarTitle(inYear year: Int) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let firstName = trimmed.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? trimmed
        return "\(firstName)'s Birthday"
    }
}
