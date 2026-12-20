import Foundation

public struct CategoryDurationBreakdown: Identifiable, Sendable, Equatable {
    public var id: String { category?.id.uuidString ?? "uncategorized" }
    public let category: HarborCategory?
    public let totalSeconds: Int
    public let percentage: Double

    public init(category: HarborCategory?, totalSeconds: Int, percentage: Double) {
        self.category = category
        self.totalSeconds = totalSeconds
        self.percentage = percentage
    }
}

public struct DailyTrackedTotal: Identifiable, Sendable, Equatable {
    public var id: Date { day }
    public let day: Date
    public let totalSeconds: Int

    public init(day: Date, totalSeconds: Int) {
        self.day = day
        self.totalSeconds = totalSeconds
    }
}

public struct TimeBlockSummary: Sendable, Equatable {
    public let totalSeconds: Int
    public let blockCount: Int
    public let byCategory: [CategoryDurationBreakdown]
    public let dailyTotals: [DailyTrackedTotal]

    public init(
        totalSeconds: Int,
        blockCount: Int,
        byCategory: [CategoryDurationBreakdown],
        dailyTotals: [DailyTrackedTotal]
    ) {
        self.totalSeconds = totalSeconds
        self.blockCount = blockCount
        self.byCategory = byCategory
        self.dailyTotals = dailyTotals
    }
}

public enum TimeBlockAnalytics {
    public static let incrementSeconds = 15 * 60

    public static func roundToQuarterHour(_ seconds: Int) -> Int {
        guard seconds > 0 else { return 0 }
        let rounded = Int((Double(seconds) / Double(incrementSeconds)).rounded()) * incrementSeconds
        return max(incrementSeconds, rounded)
    }

    public static func intervalRange(
        for preset: TimeRangePreset,
        anchor: Date,
        customStart: Date,
        customEnd: Date,
        weekStartsOn: Int = 1,
        calendar: Calendar = .current
    ) -> DateIntervalRange {
        let dayStart = calendar.startOfDay(for: anchor)
        switch preset {
        case .day:
            let end = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            return DateIntervalRange(start: dayStart, end: end)

        case .week:
            let days = CalendarLayout.weekDays(containing: dayStart, weekStartsOn: weekStartsOn, calendar: calendar)
            let start = days.first ?? dayStart
            let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
            return DateIntervalRange(start: start, end: end)

        case .month:
            let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: dayStart)) ?? dayStart
            let end = calendar.date(byAdding: .month, value: 1, to: monthStart) ?? monthStart
            return DateIntervalRange(start: monthStart, end: end)

        case .custom:
            let start = calendar.startOfDay(for: min(customStart, customEnd))
            let endDay = calendar.startOfDay(for: max(customStart, customEnd))
            let end = calendar.date(byAdding: .day, value: 1, to: endDay) ?? endDay
            return DateIntervalRange(start: start, end: end)
        }
    }

    public static func summarize(
        blocks: [TimeBlock],
        categories: [HarborCategory],
        in range: DateIntervalRange,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> TimeBlockSummary {
        let filtered = blocks.filter { range.contains($0.startedAt) }
        let categoriesByID = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })

        var totalSeconds = 0
        var categoryBuckets: [UUID?: Int] = [:]
        var dayBuckets: [Date: Int] = [:]

        for block in filtered {
            let duration = block.effectiveDurationSeconds(now: now)
            totalSeconds += duration
            categoryBuckets[block.categoryID, default: 0] += duration
            let day = calendar.startOfDay(for: block.startedAt)
            dayBuckets[day, default: 0] += duration
        }

        let breakdown: [CategoryDurationBreakdown] = categoryBuckets
            .map { key, seconds in
                let pct = totalSeconds > 0 ? Double(seconds) / Double(totalSeconds) : 0
                return CategoryDurationBreakdown(
                    category: key.flatMap { categoriesByID[$0] },
                    totalSeconds: seconds,
                    percentage: pct
                )
            }
            .sorted { $0.totalSeconds > $1.totalSeconds }

        var dailyTotals: [DailyTrackedTotal] = []
        var cursor = calendar.startOfDay(for: range.start)
        var guardCount = 0
        while cursor < range.end && guardCount < 90 {
            dailyTotals.append(DailyTrackedTotal(day: cursor, totalSeconds: dayBuckets[cursor] ?? 0))
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
            guardCount += 1
        }

        return TimeBlockSummary(
            totalSeconds: totalSeconds,
            blockCount: filtered.count,
            byCategory: breakdown,
            dailyTotals: dailyTotals
        )
    }

    public static func formatCompactDuration(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        if hours > 0 && minutes > 0 {
            return "\(hours)h \(minutes)m"
        } else if hours > 0 {
            return "\(hours)h"
        } else {
            return "\(minutes)m"
        }
    }

    public static func formatElapsedTimer(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        let secs = clamped % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }
}
