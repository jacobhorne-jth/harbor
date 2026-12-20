import Foundation
import Testing
@testable import HarborCore

@Suite("NaturalDateParser")
struct NaturalDateParserTests {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func parsesTomorrowAndStripsKeyword() {
        let ref = date(2026, 12, 19) // Saturday
        let parsed = NaturalDateParser.parse("Buy groceries tomorrow", referenceDate: ref, calendar: calendar)
        #expect(parsed.title == "Buy groceries")
        #expect(parsed.scheduledDate == date(2026, 12, 20, hour: 0, minute: 0))
        #expect(parsed.scheduledHasTime == false)
        #expect(parsed.recurrence == nil)
    }

    @Test func parsesNextFriday() {
        let ref = date(2026, 12, 19) // Saturday (weekday 7)
        let parsed = NaturalDateParser.parse("Submit draft next Friday", referenceDate: ref, calendar: calendar)
        #expect(parsed.title == "Submit draft")
        #expect(parsed.scheduledDate == date(2026, 12, 25, hour: 0, minute: 0))
    }

    @Test func parsesEveryMondayRecurrence() {
        let ref = date(2026, 12, 19) // Saturday
        let parsed = NaturalDateParser.parse("Weekly review every Monday at 10am", referenceDate: ref, calendar: calendar)
        #expect(parsed.title == "Weekly review")
        #expect(parsed.recurrence == RecurrenceRule(frequency: .weekly, interval: 1, weekdays: [2]))
        #expect(parsed.scheduledDate == date(2026, 12, 21, hour: 10, minute: 0))
        #expect(parsed.scheduledHasTime == true)
    }

    @Test func parsesWeekdaysRecurrence() {
        let ref = date(2026, 12, 19) // Saturday
        let parsed = NaturalDateParser.parse("Standup every weekday at 9:30 am", referenceDate: ref, calendar: calendar)
        #expect(parsed.title == "Standup")
        #expect(parsed.recurrence?.weekdays == [2, 3, 4, 5, 6])
        #expect(parsed.scheduledDate == date(2026, 12, 21, hour: 9, minute: 30))
        #expect(parsed.scheduledHasTime == true)
    }

    @Test func preservesPlainTitle() {
        let ref = date(2026, 12, 19)
        let parsed = NaturalDateParser.parse("Read chapter four", referenceDate: ref, calendar: calendar)
        #expect(parsed.title == "Read chapter four")
        #expect(parsed.scheduledDate == nil)
        #expect(parsed.recurrence == nil)
    }

    @Test func parsesRelativeWordDayOffsets() {
        let ref = date(2026, 12, 20) // Sunday
        let twoDays = NaturalDateParser.parse("Follow up in two days", referenceDate: ref, calendar: calendar)
        #expect(twoDays.title == "Follow up")
        #expect(twoDays.scheduledDate == date(2026, 12, 22, hour: 0, minute: 0))

        let oneWeek = NaturalDateParser.parse("Review budget in a week", referenceDate: ref, calendar: calendar)
        #expect(oneWeek.title == "Review budget")
        #expect(oneWeek.scheduledDate == date(2026, 12, 27, hour: 0, minute: 0))
    }
}
