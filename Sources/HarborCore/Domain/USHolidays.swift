import Foundation

public enum SpecialDayKind: String, Sendable, Equatable {
    case holiday
    case birthday
}

public struct CalendarSpecialDay: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let date: Date
    public let kind: SpecialDayKind
    public let birthdayID: UUID?

    public init(id: String, title: String, date: Date, kind: SpecialDayKind, birthdayID: UUID? = nil) {
        self.id = id
        self.title = title
        self.date = date
        self.kind = kind
        self.birthdayID = birthdayID
    }
}

public enum USHolidays {
    /// Generates offline US federal holidays and common observances across the requested interval.
    public static func holidays(in range: DateInterval, calendar: Calendar = .current) -> [CalendarSpecialDay] {
        let startYear = calendar.component(.year, from: range.start)
        let endYear = calendar.component(.year, from: range.end)
        var results: [CalendarSpecialDay] = []

        for year in startYear...endYear {
            var entries: [(String, Date?)] = [
                ("New Year's Day", date(year, 1, 1, calendar: calendar)),
                ("MLK Jr. Day", nthWeekday(3, weekday: 2, month: 1, year: year, calendar: calendar)),
                ("Valentine's Day", date(year, 2, 14, calendar: calendar)),
                ("Presidents' Day", nthWeekday(3, weekday: 2, month: 2, year: year, calendar: calendar)),
                ("Mother's Day", nthWeekday(2, weekday: 1, month: 5, year: year, calendar: calendar)),
                ("Memorial Day", lastWeekday(2, month: 5, year: year, calendar: calendar)),
                ("Juneteenth", date(year, 6, 19, calendar: calendar)),
                ("Father's Day", nthWeekday(3, weekday: 1, month: 6, year: year, calendar: calendar)),
                ("Independence Day", date(year, 7, 4, calendar: calendar)),
                ("Labor Day", nthWeekday(1, weekday: 2, month: 9, year: year, calendar: calendar)),
                ("Indigenous Peoples' Day", nthWeekday(2, weekday: 2, month: 10, year: year, calendar: calendar)),
                ("Halloween", date(year, 10, 31, calendar: calendar)),
                ("Veterans Day", date(year, 11, 11, calendar: calendar)),
                ("Thanksgiving", nthWeekday(4, weekday: 5, month: 11, year: year, calendar: calendar)),
                ("Christmas Eve", date(year, 12, 24, calendar: calendar)),
                ("Christmas Day", date(year, 12, 25, calendar: calendar)),
                ("New Year's Eve", date(year, 12, 31, calendar: calendar))
            ]

            for (name, maybeDate) in entries {
                guard let day = maybeDate else { continue }
                if day >= calendar.startOfDay(for: range.start) && day <= range.end {
                    results.append(
                        CalendarSpecialDay(
                            id: "holiday_\(year)_\(name)",
                            title: name,
                            date: day,
                            kind: .holiday
                        )
                    )
                }
            }
            entries.removeAll()
        }

        return results.sorted { $0.date < $1.date }
    }

    /// Generates combined holiday and birthday markers inside the given date range.
    public static func specialDays(
        birthdays: [Birthday],
        showHolidays: Bool,
        showBirthdays: Bool,
        in range: DateInterval,
        calendar: Calendar = .current
    ) -> [CalendarSpecialDay] {
        var items: [CalendarSpecialDay] = []
        if showHolidays {
            items.append(contentsOf: holidays(in: range, calendar: calendar))
        }
        if showBirthdays && !birthdays.isEmpty {
            let startYear = calendar.component(.year, from: range.start)
            let endYear = calendar.component(.year, from: range.end)
            let rangeStart = calendar.startOfDay(for: range.start)
            for year in startYear...endYear {
                for bday in birthdays {
                    guard let date = bday.occurrenceDate(inYear: year, calendar: calendar) else { continue }
                    if date >= rangeStart && date <= range.end {
                        items.append(
                            CalendarSpecialDay(
                                id: "bday_\(year)_\(bday.id.uuidString)",
                                title: bday.calendarTitle(inYear: year),
                                date: date,
                                kind: .birthday,
                                birthdayID: bday.id
                            )
                        )
                    }
                }
            }
        }
        return items.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.kind == .birthday && $1.kind == .holiday
        }
    }

    private static func date(_ year: Int, _ month: Int, _ day: Int, calendar: Calendar) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day)).map {
            calendar.startOfDay(for: $0)
        }
    }

    /// `weekday`: 1 = Sunday, 2 = Monday, ..., 5 = Thursday, ..., 7 = Saturday.
    private static func nthWeekday(_ n: Int, weekday: Int, month: Int, year: Int, calendar: Calendar) -> Date? {
        guard let first = date(year, month, 1, calendar: calendar) else { return nil }
        let firstWeekday = calendar.component(.weekday, from: first)
        let delta = (weekday - firstWeekday + 7) % 7
        let day = 1 + delta + (n - 1) * 7
        return date(year, month, day, calendar: calendar)
    }

    private static func lastWeekday(_ weekday: Int, month: Int, year: Int, calendar: Calendar) -> Date? {
        guard let first = date(year, month, 1, calendar: calendar),
              let dayRange = calendar.range(of: .day, in: .month, for: first),
              let lastDay = dayRange.last,
              let last = date(year, month, lastDay, calendar: calendar) else { return nil }
        let lastWd = calendar.component(.weekday, from: last)
        let diff = (lastWd - weekday + 7) % 7
        return calendar.date(byAdding: .day, value: -diff, to: last).map { calendar.startOfDay(for: $0) }
    }
}
