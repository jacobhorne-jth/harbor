import Foundation
import Testing
@testable import HarborCore

@Suite("TodayPlanner")
struct TodayPlannerTests {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func deduplicatesTasksAndExcludesWantToDo() {
        let now = date(2026, 12, 19, hour: 10, minute: 0)
        let overdueBoth = TaskItem(
            title: "Tax filing",
            listType: .haveToDo,
            scheduledDate: date(2026, 12, 18),
            dueDate: date(2026, 12, 17)
        )
        let todayBoth = TaskItem(
            title: "Design spec",
            listType: .haveToDo,
            scheduledDate: date(2026, 12, 19),
            dueDate: date(2026, 12, 19)
        )
        let wantToDo = TaskItem(
            title: "Try new coffee shop",
            listType: .wantToDo,
            scheduledDate: date(2026, 12, 19)
        )
        let completed = TaskItem(
            title: "Morning run",
            listType: .haveToDo,
            scheduledDate: date(2026, 12, 19),
            completedAt: now
        )

        let snapshot = TodayPlanner.buildSnapshot(
            tasks: [overdueBoth, todayBoth, wantToDo, completed],
            events: [],
            now: now,
            calendar: calendar
        )

        #expect(snapshot.overdueTasks.map(\.id) == [overdueBoth.id])
        #expect(snapshot.todayTasks.map(\.id) == [todayBoth.id])
        #expect(snapshot.upNext == nil)
    }

    @Test func prefersOngoingEventForUpNext() {
        let now = date(2026, 12, 19, hour: 10, minute: 15)
        let pastEvent = CalendarEvent(
            title: "Breakfast",
            startAt: date(2026, 12, 19, hour: 8, minute: 0),
            endAt: date(2026, 12, 19, hour: 9, minute: 0)
        )
        let ongoingEvent = CalendarEvent(
            title: "Deep work",
            startAt: date(2026, 12, 19, hour: 10, minute: 0),
            endAt: date(2026, 12, 19, hour: 11, minute: 30)
        )
        let nextEvent = CalendarEvent(
            title: "Lunch",
            startAt: date(2026, 12, 19, hour: 12, minute: 0),
            endAt: date(2026, 12, 19, hour: 13, minute: 0)
        )

        let snapshot = TodayPlanner.buildSnapshot(
            tasks: [],
            events: [pastEvent, ongoingEvent, nextEvent],
            now: now,
            calendar: calendar
        )

        #expect(snapshot.upNext?.occurrence.event.id == ongoingEvent.id)
        #expect(snapshot.upNext?.isOngoing == true)
        #expect(snapshot.agenda.map(\.state) == [.past, .current, .upcoming])
    }

    @Test func calculatesMinutesUntilNextEvent() {
        let now = date(2026, 12, 19, hour: 10, minute: 0)
        let nextEvent = CalendarEvent(
            title: "Standup",
            startAt: date(2026, 12, 19, hour: 10, minute: 25),
            endAt: date(2026, 12, 19, hour: 10, minute: 45)
        )
        let snapshot = TodayPlanner.buildSnapshot(tasks: [], events: [nextEvent], now: now, calendar: calendar)
        #expect(snapshot.upNext?.isOngoing == false)
        #expect(snapshot.upNext?.minutesUntilStart == 25)
    }
}
