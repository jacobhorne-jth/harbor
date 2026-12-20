import Foundation
import Testing
@testable import HarborCore

@Suite("RecurrenceEngine")
struct RecurrenceEngineTests {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func advancesDailyRule() {
        let start = date(2026, 12, 19, hour: 8, minute: 0)
        let rule = RecurrenceRule(frequency: .daily, interval: 2)
        let next = RecurrenceEngine.nextDate(after: start, rule: rule, calendar: calendar)
        #expect(next == date(2026, 12, 21, hour: 8, minute: 0))
    }

    @Test func advancesWeeklyMultipleWeekdays() {
        let monday = date(2026, 12, 21, hour: 10, minute: 0)
        let rule = RecurrenceRule(frequency: .weekly, interval: 1, weekdays: [2, 4, 6]) // Mon, Wed, Fri
        let wed = RecurrenceEngine.nextDate(after: monday, rule: rule, calendar: calendar)
        #expect(wed == date(2026, 12, 23, hour: 10, minute: 0))
        let fri = RecurrenceEngine.nextDate(after: wed!, rule: rule, calendar: calendar)
        #expect(fri == date(2026, 12, 25, hour: 10, minute: 0))
        let nextMon = RecurrenceEngine.nextDate(after: fri!, rule: rule, calendar: calendar)
        #expect(nextMon == date(2026, 12, 28, hour: 10, minute: 0))
    }

    @Test func respectsEndDate() {
        let start = date(2026, 12, 19)
        let rule = RecurrenceRule(frequency: .daily, interval: 1, endDate: date(2026, 12, 20))
        let day2 = RecurrenceEngine.nextDate(after: start, rule: rule, calendar: calendar)
        #expect(day2 != nil)
        let day3 = RecurrenceEngine.nextDate(after: day2!, rule: rule, calendar: calendar)
        #expect(day3 == nil)
    }

    @Test func expandsRecurringCalendarEventInRange() {
        let event = CalendarEvent(
            title: "Morning Sync",
            startAt: date(2026, 12, 14, hour: 9, minute: 0),
            endAt: date(2026, 12, 14, hour: 9, minute: 30),
            recurrence: RecurrenceRule(frequency: .daily, interval: 1)
        )
        let range = DateIntervalRange(start: date(2026, 12, 19, hour: 0), end: date(2026, 12, 22, hour: 0))
        let occurrences = RecurrenceEngine.expandOccurrences(for: event, in: range, calendar: calendar)
        #expect(occurrences.count == 3)
        #expect(occurrences[0].startAt == date(2026, 12, 19, hour: 9, minute: 0))
        #expect(occurrences[2].startAt == date(2026, 12, 21, hour: 9, minute: 0))
    }

    @Test func handlesMonthEndMonthlyRecurrence() {
        let jan31 = date(2026, 1, 31, hour: 9, minute: 0)
        let rule = RecurrenceRule(frequency: .monthly, interval: 1)
        let next = RecurrenceEngine.nextDate(after: jan31, rule: rule, calendar: calendar)
        #expect(next != nil)
        let comps = calendar.dateComponents([.year, .month, .day], from: next!)
        #expect(comps.year == 2026)
        #expect(comps.month == 2)
        #expect(comps.day == 28)
    }

    @Test func preservesWallClockHourAcrossDSTSpringForward() {
        var pacific = Calendar(identifier: .gregorian)
        pacific.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let beforeDST = pacific.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 9, minute: 0))!
        let rule = RecurrenceRule(frequency: .daily, interval: 1)
        let afterDST = RecurrenceEngine.nextDate(after: beforeDST, rule: rule, calendar: pacific)!
        #expect(pacific.component(.day, from: afterDST) == 8)
        #expect(pacific.component(.hour, from: afterDST) == 9)
        #expect(pacific.component(.minute, from: afterDST) == 0)
    }

    @Test func expandsMultiDayAllDayEventOverlappingRange() {
        let event = CalendarEvent(
            title: "Conference",
            startAt: date(2026, 12, 18, hour: 0),
            endAt: date(2026, 12, 20, hour: 0),
            isAllDay: true
        )
        let range = DateIntervalRange(start: date(2026, 12, 19, hour: 0), end: date(2026, 12, 20, hour: 0))
        let occurrences = RecurrenceEngine.expandOccurrences(for: event, in: range, calendar: calendar)
        #expect(occurrences.count == 1)
        #expect(occurrences[0].event.isMultiDay(calendar: calendar) == true)
    }
}
