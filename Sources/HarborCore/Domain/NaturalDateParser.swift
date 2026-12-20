import Foundation

public struct ParsedTaskInput: Sendable, Equatable {
    public var title: String
    public var scheduledDate: Date?
    public var scheduledHasTime: Bool
    public var recurrence: RecurrenceRule?

    public init(
        title: String,
        scheduledDate: Date? = nil,
        scheduledHasTime: Bool = false,
        recurrence: RecurrenceRule? = nil
    ) {
        self.title = title
        self.scheduledDate = scheduledDate
        self.scheduledHasTime = scheduledHasTime
        self.recurrence = recurrence
    }
}

public enum NaturalDateParser {
    private static let weekdayMap: [String: Int] = [
        "sun": 1, "sunday": 1,
        "mon": 2, "monday": 2,
        "tue": 3, "tues": 3, "tuesday": 3,
        "wed": 4, "wednesday": 4,
        "thu": 5, "thur": 5, "thurs": 5, "thursday": 5,
        "fri": 6, "friday": 6,
        "sat": 7, "saturday": 7
    ]

    private static let monthMap: [String: Int] = [
        "jan": 1, "january": 1,
        "feb": 2, "february": 2,
        "mar": 3, "march": 3,
        "apr": 4, "april": 4,
        "may": 5,
        "jun": 6, "june": 6,
        "jul": 7, "july": 7,
        "aug": 8, "august": 8,
        "sep": 9, "sept": 9, "september": 9,
        "oct": 10, "october": 10,
        "nov": 11, "november": 11,
        "dec": 12, "december": 12
    ]

    public static func parse(
        _ rawInput: String,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> ParsedTaskInput {
        var text = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return ParsedTaskInput(title: "") }

        var matchedDate: Date?
        var hasTime = false
        var matchedTime: (hour: Int, minute: Int)?
        var matchedRecurrence: RecurrenceRule?

        // 1. Recurrence phrases
        if let result = matchFirst(#"\bevery\s+weekday(s)?\b"#, in: text) {
            matchedRecurrence = RecurrenceRule(frequency: .weekly, interval: 1, weekdays: [2, 3, 4, 5, 6])
            matchedDate = nextWeekdayOccurrence(weekdays: [2, 3, 4, 5, 6], from: referenceDate, calendar: calendar)
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\bevery\s+day\b|\bdaily\b"#, in: text) {
            matchedRecurrence = RecurrenceRule(frequency: .daily, interval: 1)
            matchedDate = calendar.startOfDay(for: referenceDate)
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\bevery\s+(\d+)\s+(day|days|week|weeks|month|months|year|years)\b"#, in: text),
                  let interval = Int(result.group(1, in: text)),
                  interval > 0 {
            let unit = result.group(2, in: text).lowercased()
            let freq: RecurrenceFrequency
            if unit.hasPrefix("day") { freq = .daily }
            else if unit.hasPrefix("week") { freq = .weekly }
            else if unit.hasPrefix("month") { freq = .monthly }
            else { freq = .yearly }
            matchedRecurrence = RecurrenceRule(frequency: freq, interval: interval)
            matchedDate = calendar.startOfDay(for: referenceDate)
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\bevery\s+(sunday|sun|monday|mon|tuesday|tues|tue|wednesday|wed|thursday|thurs|thur|thu|friday|fri|saturday|sat)\b"#, in: text),
                  let weekday = weekdayMap[result.group(1, in: text).lowercased()] {
            matchedRecurrence = RecurrenceRule(frequency: .weekly, interval: 1, weekdays: [weekday])
            matchedDate = nextWeekdayOccurrence(weekdays: [weekday], from: referenceDate, calendar: calendar)
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\bweekly\b"#, in: text) {
            matchedRecurrence = RecurrenceRule(frequency: .weekly, interval: 1)
            matchedDate = calendar.startOfDay(for: referenceDate)
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\bmonthly\b"#, in: text) {
            matchedRecurrence = RecurrenceRule(frequency: .monthly, interval: 1)
            matchedDate = calendar.startOfDay(for: referenceDate)
            text = removing(result.range, from: text)
        }

        // 2. Explicit dates (only if recurrence didn't already pin a date, or override if user writes explicit date)
        if let result = matchFirst(#"\b(\d{4})-(\d{2})-(\d{2})\b"#, in: text),
           let year = Int(result.group(1, in: text)),
           let month = Int(result.group(2, in: text)),
           let day = Int(result.group(3, in: text)),
           let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) {
            matchedDate = date
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\btoday\b"#, in: text) {
            matchedDate = calendar.startOfDay(for: referenceDate)
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\btomorrow\b|\btmrw\b"#, in: text) {
            matchedDate = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: referenceDate))
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\bin\s+(a|an|one|two|three|four|five|six|seven|eight|nine|ten|\d+)\s+(day|days|week|weeks)\b"#, in: text),
                  let amount = parseCountToken(result.group(1, in: text)) {
            let unit = result.group(2, in: text).lowercased()
            let days = unit.hasPrefix("week") ? amount * 7 : amount
            matchedDate = calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: referenceDate))
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\bnext\s+week\b"#, in: text) {
            matchedDate = calendar.date(byAdding: .day, value: 7, to: calendar.startOfDay(for: referenceDate))
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\bnext\s+(sunday|sun|monday|mon|tuesday|tues|tue|wednesday|wed|thursday|thurs|thur|thu|friday|fri|saturday|sat)\b"#, in: text),
                  let weekday = weekdayMap[result.group(1, in: text).lowercased()] {
            matchedDate = nextOccurrence(of: weekday, from: referenceDate, strictlyAfterToday: true, calendar: calendar)
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\b(on\s+)?(sunday|monday|tuesday|wednesday|thursday|friday|saturday)\b"#, in: text),
                  let weekday = weekdayMap[result.group(2, in: text).lowercased()] {
            matchedDate = nextOccurrence(of: weekday, from: referenceDate, strictlyAfterToday: false, calendar: calendar)
            text = removing(result.range, from: text)
        } else if let result = matchFirst(#"\b(on\s+)?(january|jan|february|feb|march|mar|april|apr|may|june|jun|july|jul|august|aug|september|sept|sep|october|oct|november|nov|december|dec)\s+(\d{1,2})(st|nd|rd|th)?\b"#, in: text),
                  let month = monthMap[result.group(2, in: text).lowercased()],
                  let day = Int(result.group(3, in: text)),
                  (1...31).contains(day) {
            let todayStart = calendar.startOfDay(for: referenceDate)
            let year = calendar.component(.year, from: todayStart)
            var candidate = calendar.date(from: DateComponents(year: year, month: month, day: day))
            if let c = candidate, c < todayStart {
                candidate = calendar.date(from: DateComponents(year: year + 1, month: month, day: day))
            }
            if let c = candidate {
                matchedDate = c
                text = removing(result.range, from: text)
            }
        }

        // 3. Optional time expression ("at 3pm", "at 3:30 pm", "at 14:30")
        if let result = matchFirst(#"\bat\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b"#, in: text),
           let rawHour = Int(result.group(1, in: text)) {
            let minute = Int(result.group(2, in: text)) ?? 0
            let meridiem = result.group(3, in: text).lowercased()
            if (0...59).contains(minute) {
                var hour = rawHour
                if meridiem == "pm" && hour >= 1 && hour <= 11 {
                    hour += 12
                } else if meridiem == "am" && hour == 12 {
                    hour = 0
                }
                if (0...23).contains(hour) && (!meridiem.isEmpty || !result.group(2, in: text).isEmpty || rawHour <= 23) {
                    matchedTime = (hour, minute)
                    hasTime = true
                    text = removing(result.range, from: text)
                }
            }
        }

        // Combine date + time if applicable
        if let time = matchedTime {
            let base = matchedDate ?? calendar.startOfDay(for: referenceDate)
            matchedDate = calendar.date(
                bySettingHour: time.hour,
                minute: time.minute,
                second: 0,
                of: base
            )
        }

        let cleanedTitle = collapseWhitespace(text)
        let finalTitle = cleanedTitle.isEmpty ? rawInput.trimmingCharacters(in: .whitespacesAndNewlines) : cleanedTitle

        return ParsedTaskInput(
            title: finalTitle,
            scheduledDate: matchedDate,
            scheduledHasTime: hasTime,
            recurrence: matchedRecurrence
        )
    }

    private static func nextOccurrence(
        of weekday: Int,
        from referenceDate: Date,
        strictlyAfterToday: Bool,
        calendar: Calendar
    ) -> Date {
        let start = calendar.startOfDay(for: referenceDate)
        let currentWeekday = calendar.component(.weekday, from: start)
        var delta = (weekday - currentWeekday + 7) % 7
        if delta == 0 && strictlyAfterToday {
            delta = 7
        }
        return calendar.date(byAdding: .day, value: delta, to: start) ?? start
    }

    private static func nextWeekdayOccurrence(
        weekdays: [Int],
        from referenceDate: Date,
        calendar: Calendar
    ) -> Date {
        let start = calendar.startOfDay(for: referenceDate)
        let weekdaySet = Set(weekdays)
        for offset in 0..<8 {
            if let candidate = calendar.date(byAdding: .day, value: offset, to: start) {
                if weekdaySet.contains(calendar.component(.weekday, from: candidate)) {
                    return candidate
                }
            }
        }
        return start
    }

    private struct RegexMatch {
        let match: NSTextCheckingResult
        var range: NSRange { match.range }

        func group(_ index: Int, in string: String) -> String {
            guard index < match.numberOfRanges else { return "" }
            let r = match.range(at: index)
            guard r.location != NSNotFound, let swiftRange = Range(r, in: string) else { return "" }
            return String(string[swiftRange])
        }
    }

    private static func matchFirst(_ pattern: String, in string: String) -> RegexMatch? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let nsRange = NSRange(string.startIndex..<string.endIndex, in: string)
        guard let match = regex.firstMatch(in: string, options: [], range: nsRange) else {
            return nil
        }
        return RegexMatch(match: match)
    }

    private static func removing(_ range: NSRange, from string: String) -> String {
        guard let swiftRange = Range(range, in: string) else { return string }
        var copy = string
        copy.replaceSubrange(swiftRange, with: " ")
        return copy
    }

    private static let numberWords: [String: Int] = [
        "a": 1, "an": 1, "one": 1,
        "two": 2, "three": 3, "four": 4, "five": 5,
        "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10
    ]

    private static func parseCountToken(_ token: String) -> Int? {
        let lower = token.lowercased()
        if let value = Int(lower), value > 0 { return value }
        return numberWords[lower]
    }

    private static func collapseWhitespace(_ string: String) -> String {
        string
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: ",-"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
