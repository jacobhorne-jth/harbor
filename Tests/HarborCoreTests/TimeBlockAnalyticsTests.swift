import Foundation
import Testing
@testable import HarborCore

@Suite("TimeBlockAnalytics")
struct TimeBlockAnalyticsTests {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func roundsToQuarterHourIncrements() {
        #expect(TimeBlockAnalytics.roundToQuarterHour(0) == 0)
        #expect(TimeBlockAnalytics.roundToQuarterHour(180) == 900)
        #expect(TimeBlockAnalytics.roundToQuarterHour(1100) == 900)
        #expect(TimeBlockAnalytics.roundToQuarterHour(1400) == 1800)
        #expect(TimeBlockAnalytics.roundToQuarterHour(3600) == 3600)
    }

    @Test func summarizesAdjustedDurationsWithoutChangingTimestamps() {
        let research = HarborCategory(name: "Research", colorHex: "#8B5CF6")
        let work = HarborCategory(name: "Work", colorHex: "#3B82F6")

        let b1 = TimeBlock(
            activityName: "Paper review",
            categoryID: research.id,
            startedAt: date(2026, 12, 19, hour: 9, minute: 0),
            endedAt: date(2026, 12, 19, hour: 9, minute: 52),
            adjustedDurationSeconds: 3600
        )
        let b2 = TimeBlock(
            activityName: "Code review",
            categoryID: work.id,
            startedAt: date(2026, 12, 19, hour: 11, minute: 0),
            endedAt: date(2026, 12, 19, hour: 12, minute: 0)
        )

        let range = DateIntervalRange(start: date(2026, 12, 19, hour: 0), end: date(2026, 12, 20, hour: 0))
        let summary = TimeBlockAnalytics.summarize(blocks: [b1, b2], categories: [research, work], in: range, calendar: calendar)

        #expect(summary.totalSeconds == 7200)
        #expect(summary.blockCount == 2)
        #expect(summary.byCategory.count == 2)
        #expect(b1.rawElapsedSeconds() == 52 * 60)
        #expect(b1.effectiveDurationSeconds() == 3600)
    }

    @Test func formatsCompactAndElapsedTimers() {
        #expect(TimeBlockAnalytics.formatCompactDuration(0) == "0m")
        #expect(TimeBlockAnalytics.formatCompactDuration(2700) == "45m")
        #expect(TimeBlockAnalytics.formatCompactDuration(3600) == "1h")
        #expect(TimeBlockAnalytics.formatCompactDuration(5400) == "1h 30m")
        #expect(TimeBlockAnalytics.formatElapsedTimer(65) == "01:05")
        #expect(TimeBlockAnalytics.formatElapsedTimer(3725) == "1:02:05")
    }
}
