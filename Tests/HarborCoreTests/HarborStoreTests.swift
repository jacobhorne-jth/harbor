import Foundation
import Testing
@testable import HarborCore

@Suite("HarborStore")
@MainActor
struct HarborStoreTests {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func recurringTaskLogsHistoryAndAdvancesNextDate() throws {
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        let start = date(2026, 12, 19)

        let created = store.createTask(
            title: "Review finances",
            scheduledDate: start,
            recurrence: RecurrenceRule(frequency: .weekly, interval: 1)
        )
        #expect(created != nil)

        store.toggleTaskCompletion(id: created!.id, now: start, calendar: calendar)

        let updated = store.tasksByID[created!.id]
        #expect(updated?.isCompleted == false)
        #expect(updated?.scheduledDate == date(2026, 12, 26))
        #expect(store.completionRecords.count == 1)
        #expect(store.completionRecords[0].taskTitle == "Review finances")

        // Undo reverts both the task and the completion record
        store.undo()
        #expect(store.tasksByID[created!.id]?.scheduledDate == start)
        #expect(store.completionRecords.isEmpty)
    }

    @Test func enforcesSingleActiveTimeBlock() throws {
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        let t1 = date(2026, 12, 19, hour: 9)
        let t2 = date(2026, 12, 19, hour: 10, minute: 5)

        let first = store.startTimeBlock(activityName: "Writing", startedAt: t1)
        let second = store.startTimeBlock(activityName: "Research", startedAt: t2)

        #expect(store.timeBlocks.filter(\.isActive).count == 1)
        #expect(store.activeTimeBlock?.id == second.id)
        let stoppedFirst = store.timeBlocks.first(where: { $0.id == first.id })
        #expect(stoppedFirst?.endedAt == t2)
        #expect(stoppedFirst?.adjustedDurationSeconds == 3600)
    }

    @Test func schedulesTaskOnCalendarWithoutDuplicatingTask() throws {
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        let cat = store.createCategory(name: "Work", colorHex: "#3B82F6")!
        let task = store.createTask(title: "Write proposal", categoryID: cat.id)!
        let slot = date(2026, 12, 20, hour: 14)

        let event = store.scheduleTaskOnCalendar(taskID: task.id, startAt: slot, durationMinutes: 90)
        #expect(event != nil)
        #expect(event?.linkedTaskID == task.id)
        #expect(store.tasks.count == 1)
        #expect(store.tasksByID[task.id]?.scheduledDate == slot)
        #expect(store.tasksByID[task.id]?.scheduledHasTime == true)
    }

    @Test func exportsValidJSONBundle() throws {
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        _ = store.createCategory(name: "Personal", colorHex: "#22C55E")
        _ = store.createTask(title: "Book dentist")
        let data = try store.exportJSONData()
        let decoded = try JSONDecoder().decode([String: AnyCodableMarker].self, from: data)
        #expect(decoded["categories"] != nil)
        #expect(decoded["tasks"] != nil)
    }

    @Test func undoClearsTombstoneForDeletedEvent() throws {
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        let event = store.createEvent(
            title: "Sync",
            startAt: date(2026, 12, 19, hour: 10),
            endAt: date(2026, 12, 19, hour: 11)
        )!

        store.deleteEvent(id: event.id)
        #expect(store.events.isEmpty)
        #expect(try repo.fetchTombstones().contains { $0.entityType == "calendar_event" && $0.recordID == event.id })

        store.undo()
        #expect(store.events.count == 1)
        #expect(try repo.fetchTombstones().isEmpty)
    }

    @Test func completingLinkedTaskUpdatesSingleRecordAndExposesUndo() throws {
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        let task = store.createTask(title: "Prepare demo")!
        let event = store.scheduleTaskOnCalendar(taskID: task.id, startAt: date(2026, 12, 20, hour: 15), durationMinutes: 45)!

        #expect(event.linkedTaskID == task.id)
        store.toggleTaskCompletion(id: task.id, now: date(2026, 12, 20, hour: 16), calendar: calendar)

        #expect(store.tasks.count == 1)
        #expect(store.tasksByID[event.linkedTaskID!]?.isCompleted == true)
        #expect(store.latestUndoAction != nil)

        store.undo()
        #expect(store.tasksByID[event.linkedTaskID!]?.isCompleted == false)
        #expect(store.latestUndoAction == nil)
    }
}

private struct AnyCodableMarker: Decodable {
    init(from decoder: Decoder) throws {}
}
