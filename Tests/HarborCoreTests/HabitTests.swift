import Testing
import Foundation
@testable import HarborCore

@Suite("Habits")
struct HabitTests {
    private func makeCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func day(_ offset: Int, from base: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: base))!
    }

    @Test func avoidanceHabitIsNeverCompleteBeforeDayEnds() {
        let cal = makeCalendar()
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 12))!
        let habit = Habit(name: "No late caffeine", kind: .avoidance, createdAt: day(-5, from: now, calendar: cal))

        let todayStatus = HabitAnalytics.status(for: habit, on: now, entriesByDay: [:], now: now, calendar: cal)
        let yesterdayStatus = HabitAnalytics.status(for: habit, on: day(-1, from: now, calendar: cal), entriesByDay: [:], now: now, calendar: cal)

        #expect(todayStatus == .pending)
        #expect(yesterdayStatus == .completed)

        let failKey = HabitAnalytics.dayKey(for: day(-2, from: now, calendar: cal), calendar: cal)
        let entries = [failKey: HabitEntry(habitID: habit.id, dayKey: failKey, isFailed: true)]
        #expect(HabitAnalytics.status(for: habit, on: day(-2, from: now, calendar: cal), entriesByDay: entries, now: now, calendar: cal) == .missed)
    }

    @Test func streakPreservesRestDaysAndInProgressToday() {
        let cal = makeCalendar()
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 10))!
        let habit = Habit(name: "Read", kind: .duration, targetValue: 30, unit: "min", createdAt: day(-10, from: now, calendar: cal))

        let entries = [
            HabitEntry(habitID: habit.id, dayKey: HabitAnalytics.dayKey(for: day(-1, from: now, calendar: cal), calendar: cal), value: 30),
            HabitEntry(habitID: habit.id, dayKey: HabitAnalytics.dayKey(for: day(-2, from: now, calendar: cal), calendar: cal), isSkipped: true),
            HabitEntry(habitID: habit.id, dayKey: HabitAnalytics.dayKey(for: day(-3, from: now, calendar: cal), calendar: cal), value: 45),
            HabitEntry(habitID: habit.id, dayKey: HabitAnalytics.dayKey(for: day(-4, from: now, calendar: cal), calendar: cal), value: 15) // partial -> breaks
        ]

        let map = HabitAnalytics.entryMap(for: habit.id, in: entries)
        #expect(HabitAnalytics.status(for: habit, on: day(-4, from: now, calendar: cal), entriesByDay: map, now: now, calendar: cal) == .partial)
        #expect(HabitAnalytics.status(for: habit, on: day(-2, from: now, calendar: cal), entriesByDay: map, now: now, calendar: cal) == .skipped)
        #expect(HabitAnalytics.currentStreak(for: habit, entries: entries, now: now, calendar: cal) == 2)
    }

    @Test func frequencyHabitTracksWeeklyStreak() {
        let cal = makeCalendar()
        // Saturday Dec 19, 2026
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 10))!
        let habit = Habit(name: "Gym", kind: .frequency, targetValue: 3, createdAt: day(-20, from: now, calendar: cal))

        // Current week (Sun 13 - Sat 19): 3 logs
        // Previous week (Sun 6 - Sat 12): 3 logs
        let loggedOffsets = [-1, -3, -5, -8, -10, -12]
        let entries = loggedOffsets.map { offset in
            HabitEntry(habitID: habit.id, dayKey: HabitAnalytics.dayKey(for: day(offset, from: now, calendar: cal), calendar: cal), value: 1)
        }

        let wk = HabitAnalytics.weeklyProgress(for: habit, containing: now, entries: entries, weekStartsOn: 1, calendar: cal)
        #expect(wk.done == 3)
        #expect(wk.target == 3)
        #expect(HabitAnalytics.currentStreak(for: habit, entries: entries, now: now, weekStartsOn: 1, calendar: cal) == 2)
    }

    @Test @MainActor func persistsHabitsAndNullifiesCategoryOnDelete() throws {
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        let health = store.createCategory(name: "Health", colorHex: "#22C55E")!
        let habit = store.createHabit(name: "Hydrate", kind: .count, targetValue: 8, unit: "glasses", categoryID: health.id)!

        store.logHabitDay(habitID: habit.id, date: Date(), value: 4)
        #expect(store.habitEntries(for: habit.id).first?.value == 4)

        store.deleteCategory(id: health.id)
        #expect(store.habits.first?.categoryID == nil)

        store.deleteHabit(id: habit.id)
        #expect(store.habits.isEmpty)
        let tombstones = try repo.fetchTombstones()
        #expect(tombstones.contains { $0.entityType == "habit" && $0.recordID == habit.id })
    }

    @Test @MainActor func backfillingMissedPastDayRestoresStreakAndRateLive() throws {
        let cal = makeCalendar()
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 9))!
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        let habit = store.createHabit(name: "Journal", kind: .boolean, createdAt: day(-5, from: now, calendar: cal))!

        // Logged days -3 and -2, forgot -1 (yesterday)
        store.logHabitDay(habitID: habit.id, date: day(-3, from: now, calendar: cal), value: 1, calendar: cal)
        store.logHabitDay(habitID: habit.id, date: day(-2, from: now, calendar: cal), value: 1, calendar: cal)
        #expect(HabitAnalytics.currentStreak(for: habit, entries: store.habitEntries(for: habit.id), now: now, calendar: cal) == 0)

        // Go back the next morning and log yesterday (-1) -> streak jumps immediately to 3!
        store.logHabitDay(habitID: habit.id, date: day(-1, from: now, calendar: cal), value: 1, calendar: cal)
        #expect(HabitAnalytics.currentStreak(for: habit, entries: store.habitEntries(for: habit.id), now: now, calendar: cal) == 3)
    }

    @Test @MainActor func backfillingBeforeCreatedAtCountsTowardStreak() throws {
        let cal = makeCalendar()
        // Created after midnight on Sunday Dec 20, 2026
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 2))!
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        let steps = store.createHabit(name: "10k steps", kind: .boolean, createdAt: now)!

        // Mark Saturday Dec 19 (before createdAt) complete -> streak must be 1, not 0
        store.logHabitDay(habitID: steps.id, date: day(-1, from: now, calendar: cal), value: 1, calendar: cal)
        #expect(HabitAnalytics.currentStreak(for: steps, entries: store.habitEntries(for: steps.id), now: now, calendar: cal) == 1)

        // Also backfill Friday Dec 18 -> streak becomes 2
        store.logHabitDay(habitID: steps.id, date: day(-2, from: now, calendar: cal), value: 1, calendar: cal)
        #expect(HabitAnalytics.currentStreak(for: steps, entries: store.habitEntries(for: steps.id), now: now, calendar: cal) == 2)

        // Avoidance habit created Sunday Dec 20, explicitly marked clean on Saturday Dec 19 -> streak 1
        let avoid = store.createHabit(name: "No SYSCS", kind: .avoidance, createdAt: now)!
        store.logHabitDay(habitID: avoid.id, date: day(-1, from: now, calendar: cal), value: 1, isSkipped: false, isFailed: false, calendar: cal)
        #expect(HabitAnalytics.currentStreak(for: avoid, entries: store.habitEntries(for: avoid.id), now: now, calendar: cal) == 1)
    }
}
