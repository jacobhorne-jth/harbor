import Testing
import Foundation
@testable import HarborCore

@Suite("Holidays & Birthdays")
struct BirthdayHolidayTests {
    private func utcCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    @Test func generatesAccurateUSFederalHolidays() {
        let cal = utcCalendar()
        let start = cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        let end = cal.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23, minute: 59))!
        let holidays = USHolidays.holidays(in: DateInterval(start: start, end: end), calendar: cal)

        let byName = Dictionary(uniqueKeysWithValues: holidays.map { ($0.title, $0.date) })
        // Thanksgiving 2026 is 4th Thursday of November = Nov 26, 2026
        #expect(byName["Thanksgiving"] == cal.date(from: DateComponents(year: 2026, month: 11, day: 26)))
        // Memorial Day 2026 is last Monday of May = May 25, 2026
        #expect(byName["Memorial Day"] == cal.date(from: DateComponents(year: 2026, month: 5, day: 25)))
        // Christmas Day 2026
        #expect(byName["Christmas Day"] == cal.date(from: DateComponents(year: 2026, month: 12, day: 25)))
        // Labor Day 2026 is 1st Monday of September = Sep 7, 2026
        #expect(byName["Labor Day"] == cal.date(from: DateComponents(year: 2026, month: 9, day: 7)))
    }

    @Test func handlesFeb29AndOptionalBirthYear() {
        let cal = utcCalendar()
        let leap = Birthday(name: "Sam", month: 2, day: 29, birthYear: 2000)
        // Non-leap year 2026 maps Feb 29 -> Feb 28
        #expect(leap.occurrenceDate(inYear: 2026, calendar: cal) == cal.date(from: DateComponents(year: 2026, month: 2, day: 28)))
        // Leap year 2028 stays Feb 29
        #expect(leap.occurrenceDate(inYear: 2028, calendar: cal) == cal.date(from: DateComponents(year: 2028, month: 2, day: 29)))
        #expect(leap.turningAge(inYear: 2026) == 26)
        #expect(leap.calendarTitle(inYear: 2026) == "Sam's Birthday")

        let fullName = Birthday(name: "Maya Patel", month: 12, day: 24, birthYear: 1998)
        #expect(fullName.calendarTitle(inYear: 2026) == "Maya's Birthday")

        let noYear = Birthday(name: "Maya", month: 12, day: 24)
        #expect(noYear.turningAge(inYear: 2026) == nil)
        #expect(noYear.calendarTitle(inYear: 2026) == "Maya's Birthday")
    }

    @Test @MainActor func persistsBirthdaysAndRespectsCalendarToggles() throws {
        let cal = utcCalendar()
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)

        let bday = store.createBirthday(name: "Maya", month: 12, day: 24, birthYear: 1998)!
        #expect(try repo.fetchBirthdays().count == 1)

        let range = DateInterval(
            start: cal.date(from: DateComponents(year: 2026, month: 12, day: 20))!,
            end: cal.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 23, minute: 59))!
        )

        let both = USHolidays.specialDays(birthdays: store.birthdays, showHolidays: true, showBirthdays: true, in: range, calendar: cal)
        #expect(both.contains { $0.kind == .birthday && $0.title == "Maya's Birthday" })
        #expect(both.contains { $0.kind == .holiday && $0.title == "Christmas Day" })

        let hidden = USHolidays.specialDays(birthdays: store.birthdays, showHolidays: false, showBirthdays: false, in: range, calendar: cal)
        #expect(hidden.isEmpty)

        store.deleteBirthday(id: bday.id)
        #expect(store.birthdays.isEmpty)
        let tombstones = try repo.fetchTombstones()
        #expect(tombstones.contains { $0.entityType == "birthday" && $0.recordID == bday.id })
    }

    @Test func appSettingsDecodesOlderJSONWithoutHolidayBirthdayKeys() throws {
        let legacyJSON = """
        {
          "appearanceMode": "dark",
          "weekStartsOn": 1,
          "showTasksOnCalendar": true,
          "showDeadlinesOnCalendar": true,
          "defaultTaskList": "have_to_do",
          "defaultCalendarMode": "week",
          "calendarScrollHour": 7,
          "sidebarCollapsed": false,
          "hiddenCategoryIDs": []
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        #expect(decoded.showHolidaysOnCalendar == true)
        #expect(decoded.showBirthdaysOnCalendar == true)
    }
}
