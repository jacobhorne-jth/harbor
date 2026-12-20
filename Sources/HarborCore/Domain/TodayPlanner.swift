import Foundation

public enum AgendaTimingState: Sendable, Equatable {
    case past
    case current
    case upcoming
}

public struct AgendaItem: Identifiable, Sendable, Equatable {
    public var id: String { occurrence.id }
    public let occurrence: CalendarEventOccurrence
    public let state: AgendaTimingState

    public init(occurrence: CalendarEventOccurrence, state: AgendaTimingState) {
        self.occurrence = occurrence
        self.state = state
    }
}

public struct UpNextInfo: Sendable, Equatable {
    public let occurrence: CalendarEventOccurrence
    public let isOngoing: Bool
    public let minutesUntilStart: Int?

    public init(occurrence: CalendarEventOccurrence, isOngoing: Bool, minutesUntilStart: Int?) {
        self.occurrence = occurrence
        self.isOngoing = isOngoing
        self.minutesUntilStart = minutesUntilStart
    }
}

public struct TodaySnapshot: Sendable, Equatable {
    public let upNext: UpNextInfo?
    public let overdueTasks: [TaskItem]
    public let todayTasks: [TaskItem]
    public let agenda: [AgendaItem]

    public init(
        upNext: UpNextInfo?,
        overdueTasks: [TaskItem],
        todayTasks: [TaskItem],
        agenda: [AgendaItem]
    ) {
        self.upNext = upNext
        self.overdueTasks = overdueTasks
        self.todayTasks = todayTasks
        self.agenda = agenda
    }

    public var hasTasks: Bool {
        !overdueTasks.isEmpty || !todayTasks.isEmpty
    }
}

public enum TodayPlanner {
    public static func buildSnapshot(
        tasks: [TaskItem],
        events: [CalendarEvent],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> TodaySnapshot {
        let startOfToday = calendar.startOfDay(for: now)
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now
        let todayRange = DateIntervalRange(start: startOfToday, end: startOfTomorrow)

        // Filter tasks: active, Have to Do only by default, deduplicated across overdue / due today / scheduled today
        let activeHaveToDo = tasks
            .filter { $0.isActive && $0.listType == .haveToDo }
            .sorted {
                if $0.priority != $1.priority { return $0.priority > $1.priority }
                if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                return $0.createdAt < $1.createdAt
            }

        var seenIDs = Set<UUID>()
        var overdue: [TaskItem] = []
        var todayList: [TaskItem] = []

        for task in activeHaveToDo {
            let isDueOverdue = task.dueDate.map { calendar.startOfDay(for: $0) < startOfToday } ?? false
            let isScheduledOverdue = task.scheduledDate.map { calendar.startOfDay(for: $0) < startOfToday } ?? false
            let isDueToday = task.dueDate.map { calendar.isDate($0, inSameDayAs: now) } ?? false
            let isScheduledToday = task.scheduledDate.map { calendar.isDate($0, inSameDayAs: now) } ?? false

            if (isDueOverdue || isScheduledOverdue) && !seenIDs.contains(task.id) {
                seenIDs.insert(task.id)
                overdue.append(task)
            } else if (isDueToday || isScheduledToday) && !seenIDs.contains(task.id) {
                seenIDs.insert(task.id)
                todayList.append(task)
            }
        }

        // Expand today's calendar occurrences
        let occurrences = RecurrenceEngine.expandAll(
            events: events,
            in: todayRange,
            hiddenCategoryIDs: [],
            calendar: calendar
        )

        let agenda: [AgendaItem] = occurrences.map { occurrence in
            let state: AgendaTimingState
            if occurrence.event.isAllDay {
                state = .current
            } else if occurrence.endAt <= now {
                state = .past
            } else if occurrence.startAt <= now && occurrence.endAt > now {
                state = .current
            } else {
                state = .upcoming
            }
            return AgendaItem(occurrence: occurrence, state: state)
        }

        // Determine Up Next (prefer ongoing timed event, otherwise nearest upcoming timed event)
        let timedAgenda = agenda.filter { !$0.occurrence.event.isAllDay }
        let upNext: UpNextInfo?
        if let ongoing = timedAgenda.first(where: { $0.state == .current }) {
            upNext = UpNextInfo(occurrence: ongoing.occurrence, isOngoing: true, minutesUntilStart: nil)
        } else if let upcoming = timedAgenda.first(where: { $0.state == .upcoming }) {
            let seconds = upcoming.occurrence.startAt.timeIntervalSince(now)
            let minutes = max(0, Int((seconds / 60.0).rounded(.up)))
            upNext = UpNextInfo(occurrence: upcoming.occurrence, isOngoing: false, minutesUntilStart: minutes)
        } else {
            upNext = nil
        }

        return TodaySnapshot(
            upNext: upNext,
            overdueTasks: overdue,
            todayTasks: todayList,
            agenda: agenda
        )
    }

    public static func tasksForTodayList(
        tasks: [TaskItem],
        includeWantToDo: Bool = false,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [TaskItem] {
        let startOfToday = calendar.startOfDay(for: now)
        var seen = Set<UUID>()
        return tasks.filter { task in
            guard task.isActive else { return false }
            if !includeWantToDo && task.listType != .haveToDo { return false }
            let matchDue = task.dueDate.map { calendar.startOfDay(for: $0) <= startOfToday } ?? false
            let matchSched = task.scheduledDate.map { calendar.startOfDay(for: $0) <= startOfToday } ?? false
            guard matchDue || matchSched else { return false }
            return seen.insert(task.id).inserted
        }
    }
}
