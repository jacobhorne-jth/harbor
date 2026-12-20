import Foundation

public enum RecurrenceEngine {
    public static func nextDate(
        after date: Date,
        rule: RecurrenceRule,
        calendar: Calendar = .current
    ) -> Date? {
        let interval = max(1, rule.interval)
        let candidate: Date?

        switch rule.frequency {
        case .daily:
            candidate = calendar.date(byAdding: .day, value: interval, to: date)

        case .weekly:
            if !rule.weekdays.isEmpty {
                candidate = nextWeeklyWeekday(after: date, weekdays: rule.weekdays, interval: interval, calendar: calendar)
            } else {
                candidate = calendar.date(byAdding: .day, value: 7 * interval, to: date)
            }

        case .monthly:
            candidate = calendar.date(byAdding: .month, value: interval, to: date)

        case .yearly:
            candidate = calendar.date(byAdding: .year, value: interval, to: date)
        }

        guard let next = candidate else { return nil }
        if let endDate = rule.endDate, calendar.startOfDay(for: next) > calendar.startOfDay(for: endDate) {
            return nil
        }
        return next
    }

    public static func expandOccurrences(
        for event: CalendarEvent,
        in range: DateIntervalRange,
        calendar: Calendar = .current
    ) -> [CalendarEventOccurrence] {
        guard let rule = event.recurrence else {
            if eventOverlaps(start: event.startAt, end: event.endAt, isAllDay: event.isAllDay, range: range, calendar: calendar) {
                return [CalendarEventOccurrence(event: event, startAt: event.startAt, endAt: event.endAt)]
            }
            return []
        }

        let duration = event.endAt.timeIntervalSince(event.startAt)
        let maxIterations = 500
        var occurrences: [CalendarEventOccurrence] = []
        var cursor = event.startAt
        var iterations = 0

        let hardEnd: Date
        if let ruleEnd = rule.endDate {
            let endOfRuleDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: ruleEnd)) ?? ruleEnd
            hardEnd = min(range.end, endOfRuleDay)
        } else {
            hardEnd = range.end
        }

        while cursor < hardEnd && iterations < maxIterations {
            let occurrenceEnd = cursor.addingTimeInterval(max(0, duration))
            if eventOverlaps(start: cursor, end: occurrenceEnd, isAllDay: event.isAllDay, range: range, calendar: calendar) {
                occurrences.append(CalendarEventOccurrence(event: event, startAt: cursor, endAt: occurrenceEnd))
            }

            guard let next = nextDate(after: cursor, rule: rule, calendar: calendar), next > cursor else {
                break
            }
            cursor = next
            iterations += 1
        }

        return occurrences
    }

    public static func expandAll(
        events: [CalendarEvent],
        in range: DateIntervalRange,
        hiddenCategoryIDs: Set<UUID> = [],
        calendar: Calendar = .current
    ) -> [CalendarEventOccurrence] {
        var result: [CalendarEventOccurrence] = []
        for event in events {
            if let categoryID = event.categoryID, hiddenCategoryIDs.contains(categoryID) {
                continue
            }
            result.append(contentsOf: expandOccurrences(for: event, in: range, calendar: calendar))
        }
        return result.sorted {
            if $0.startAt != $1.startAt { return $0.startAt < $1.startAt }
            if $0.event.isAllDay != $1.event.isAllDay { return $0.event.isAllDay }
            return $0.event.title.localizedCaseInsensitiveCompare($1.event.title) == .orderedAscending
        }
    }

    private static func nextWeeklyWeekday(
        after date: Date,
        weekdays: [Int],
        interval: Int,
        calendar: Calendar
    ) -> Date? {
        let sorted = Array(Set(weekdays.filter { (1...7).contains($0) })).sorted()
        guard !sorted.isEmpty else {
            return calendar.date(byAdding: .day, value: 7 * interval, to: date)
        }

        let currentWeekday = calendar.component(.weekday, from: date)
        let timeComponents = calendar.dateComponents([.hour, .minute, .second], from: date)

        // Check if there's a later weekday in the same week
        if let laterDay = sorted.first(where: { $0 > currentWeekday }) {
            let delta = laterDay - currentWeekday
            return calendar.date(byAdding: .day, value: delta, to: date).flatMap { shifted in
                calendar.date(
                    bySettingHour: timeComponents.hour ?? 0,
                    minute: timeComponents.minute ?? 0,
                    second: timeComponents.second ?? 0,
                    of: shifted
                )
            }
        }

        // Otherwise jump to the first weekday in interval weeks ahead
        guard let firstDay = sorted.first else { return nil }
        let daysToNextWeekFirst = (7 - currentWeekday) + firstDay + 7 * (interval - 1)
        return calendar.date(byAdding: .day, value: daysToNextWeekFirst, to: date).flatMap { shifted in
            calendar.date(
                bySettingHour: timeComponents.hour ?? 0,
                minute: timeComponents.minute ?? 0,
                second: timeComponents.second ?? 0,
                of: shifted
            )
        }
    }

    private static func eventOverlaps(
        start: Date,
        end: Date,
        isAllDay: Bool,
        range: DateIntervalRange,
        calendar: Calendar
    ) -> Bool {
        if isAllDay {
            let startDay = calendar.startOfDay(for: start)
            let endExclusive = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: end)) ?? end
            return startDay < range.end && endExclusive > range.start
        }
        return start < range.end && end > range.start
    }
}
