import Foundation
import Testing
@testable import HarborCore

@Suite("CalendarLayout")
struct CalendarLayoutTests {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func packsOverlappingEventsIntoSeparateColumns() {
        let day = date(2026, 12, 19, hour: 0)
        let e1 = CalendarEvent(title: "A", startAt: date(2026, 12, 19, hour: 9), endAt: date(2026, 12, 19, hour: 11))
        let e2 = CalendarEvent(title: "B", startAt: date(2026, 12, 19, hour: 10), endAt: date(2026, 12, 19, hour: 12))
        let e3 = CalendarEvent(title: "C", startAt: date(2026, 12, 19, hour: 11), endAt: date(2026, 12, 19, hour: 12))
        let separate = CalendarEvent(title: "D", startAt: date(2026, 12, 19, hour: 14), endAt: date(2026, 12, 19, hour: 15))

        let occurrences = [e1, e2, e3, separate].map {
            CalendarEventOccurrence(event: $0, startAt: $0.startAt, endAt: $0.endAt)
        }
        let positioned = CalendarLayout.layoutDayEvents(occurrences, day: day, calendar: calendar)
        #expect(positioned.count == 4)

        let byTitle = Dictionary(uniqueKeysWithValues: positioned.map { ($0.occurrence.event.title, $0) })
        #expect(byTitle["A"]?.columnCount == 2)
        #expect(byTitle["B"]?.columnCount == 2)
        #expect(byTitle["A"]?.column != byTitle["B"]?.column)
        #expect(byTitle["C"]?.column == byTitle["A"]?.column)
        #expect(byTitle["D"]?.columnCount == 1)
    }

    @Test func generatesWeekStartingMonday() {
        let sat = date(2026, 12, 19, hour: 0)
        let days = CalendarLayout.weekDays(containing: sat, weekStartsOn: 2, calendar: calendar)
        #expect(days.count == 7)
        #expect(calendar.component(.weekday, from: days[0]) == 2) // Monday
        #expect(calendar.component(.day, from: days[0]) == 14)
        #expect(calendar.component(.day, from: days[6]) == 20)
    }
}
