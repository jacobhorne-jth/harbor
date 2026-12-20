import Foundation

public struct HabitDayCell: Identifiable, Sendable, Equatable {
    public var id: String { dayKey }
    public let date: Date
    public let dayKey: String
    public let status: HabitLogStatus
    public let value: Double
}

public enum HabitAnalytics {
    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 2000
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    private static func date(fromDayKey key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]) else { return nil }
        return calendar.date(from: DateComponents(year: y, month: m, day: d))
    }

    public static func recentDays(count: Int, endingAt endDate: Date = Date(), calendar: Calendar = .current) -> [Date] {
        let end = calendar.startOfDay(for: endDate)
        return (0..<max(1, count)).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: end)
        }
    }

    public static func entryMap(for habitID: UUID, in entries: [HabitEntry]) -> [String: HabitEntry] {
        var map: [String: HabitEntry] = [:]
        for entry in entries where entry.habitID == habitID {
            map[entry.dayKey] = entry
        }
        return map
    }

    public static func status(
        for habit: Habit,
        on date: Date,
        entriesByDay: [String: HabitEntry],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> HabitLogStatus {
        let dayStart = calendar.startOfDay(for: date)
        let todayStart = calendar.startOfDay(for: now)
        let createdStart = calendar.startOfDay(for: habit.createdAt)
        let key = dayKey(for: dayStart, calendar: calendar)
        let entry = entriesByDay[key]

        if entry?.isSkipped == true {
            return .skipped
        }

        if dayStart < createdStart && entry == nil {
            return .unscheduled
        }

        if !habit.isScheduled(on: dayStart, calendar: calendar) {
            if let entry, entry.value >= habit.targetValue && habit.kind != .avoidance {
                return .completed
            }
            if let entry, entry.value > 0 && habit.kind != .avoidance {
                return .partial
            }
            return .unscheduled
        }

        switch habit.kind {
        case .avoidance:
            if entry?.isFailed == true {
                return .missed
            }
            // Avoidance habits are only marked complete after the day has finished.
            if dayStart < todayStart {
                return .completed
            }
            return .pending

        case .frequency:
            if (entry?.value ?? 0) >= 1 {
                return .completed
            }
            return .pending

        case .boolean, .count, .quantity, .duration:
            let val = entry?.value ?? 0
            if val >= habit.targetValue {
                return .completed
            }
            if val > 0 {
                return .partial
            }
            if dayStart < todayStart {
                return .missed
            }
            return .pending
        }
    }

    public static func cells(
        for habit: Habit,
        dayCount: Int,
        entries: [HabitEntry],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [HabitDayCell] {
        let map = entryMap(for: habit.id, in: entries)
        return recentDays(count: dayCount, endingAt: now, calendar: calendar).map { day in
            let key = dayKey(for: day, calendar: calendar)
            let st = status(for: habit, on: day, entriesByDay: map, now: now, calendar: calendar)
            return HabitDayCell(date: day, dayKey: key, status: st, value: map[key]?.value ?? 0)
        }
    }

    public static func weeklyProgress(
        for habit: Habit,
        containing date: Date = Date(),
        entries: [HabitEntry],
        weekStartsOn: Int = 1,
        calendar: Calendar = .current
    ) -> (done: Int, target: Int) {
        let weekDays = CalendarLayout.weekDays(containing: date, weekStartsOn: weekStartsOn, calendar: calendar)
        let map = entryMap(for: habit.id, in: entries)
        let done = weekDays.reduce(0) { acc, day in
            let key = dayKey(for: day, calendar: calendar)
            return acc + ((map[key]?.value ?? 0) >= 1 ? 1 : 0)
        }
        return (done, max(1, Int(habit.targetValue.rounded())))
    }

    public static func currentStreak(
        for habit: Habit,
        entries: [HabitEntry],
        now: Date = Date(),
        weekStartsOn: Int = 1,
        calendar: Calendar = .current
    ) -> Int {
        let map = entryMap(for: habit.id, in: entries)
        let todayStart = calendar.startOfDay(for: now)
        let createdStart = calendar.startOfDay(for: habit.createdAt)

        let earliestStart: Date = {
            var earliest = createdStart
            for key in map.keys {
                if let parsed = date(fromDayKey: key, calendar: calendar), parsed < earliest {
                    earliest = parsed
                }
            }
            return earliest
        }()

        if habit.kind == .frequency {
            let target = max(1, Int(habit.targetValue.rounded()))
            var streak = 0
            var cursor = todayStart
            var checkedCurrentWeek = false
            for _ in 0..<104 {
                let weekDays = CalendarLayout.weekDays(containing: cursor, weekStartsOn: weekStartsOn, calendar: calendar)
                guard let weekEnd = weekDays.last else { break }
                if weekEnd < earliestStart { break }
                let done = weekDays.reduce(0) { acc, d in
                    acc + ((map[dayKey(for: d, calendar: calendar)]?.value ?? 0) >= 1 ? 1 : 0)
                }
                if done >= target {
                    streak += 1
                } else if !checkedCurrentWeek {
                    // Don't break streak during an in-progress week.
                } else {
                    break
                }
                checkedCurrentWeek = true
                guard let prev = calendar.date(byAdding: .day, value: -7, to: cursor) else { break }
                cursor = prev
            }
            return streak
        }

        var streak = 0
        var cursor = todayStart

        // Walk backward up to 365 days; allow today to be pending without breaking yesterday's streak,
        // and include explicitly backfilled entries logged before createdAt.
        for offset in 0..<366 {
            let key = dayKey(for: cursor, calendar: calendar)
            if cursor < createdStart && map[key] == nil { break }
            let st = status(for: habit, on: cursor, entriesByDay: map, now: now, calendar: calendar)
            switch st {
            case .completed:
                streak += 1
            case .skipped, .unscheduled:
                break
            case .pending:
                if offset == 0 {
                    // Still in progress today — do not break active streak.
                    break
                } else {
                    return streak
                }
            case .partial, .missed:
                if offset == 0 && habit.kind != .avoidance && st == .partial {
                    // Still working on today's count/quantity.
                    break
                }
                return streak
            }
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    public static func completionRate(
        for habit: Habit,
        dayCount: Int = 30,
        entries: [HabitEntry],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Double {
        let cells = cells(for: habit, dayCount: dayCount, entries: entries, now: now, calendar: calendar)
        if habit.kind == .frequency {
            let done = cells.filter { $0.status == .completed }.count
            let createdStart = calendar.startOfDay(for: habit.createdAt)
            let todayStart = calendar.startOfDay(for: now)
            let ageDays = max(1, (calendar.dateComponents([.day], from: createdStart, to: todayStart).day ?? 0) + 1)
            let windowDays = min(dayCount, ageDays)
            let expected = max(1.0, (Double(windowDays) / 7.0) * habit.targetValue)
            return min(1.0, Double(done) / expected)
        }
        let actionable = cells.filter { $0.status == .completed || $0.status == .partial || $0.status == .missed }
        guard !actionable.isEmpty else { return 0 }
        let completed = actionable.filter { $0.status == .completed }.count
        return Double(completed) / Double(actionable.count)
    }
}
