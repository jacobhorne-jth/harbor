import Foundation
import Observation

public struct UndoAction: Sendable, Identifiable {
    public let id = UUID()
    public let label: String
    fileprivate let kind: Kind

    fileprivate enum Kind: Sendable {
        case restoreTask(TaskItem)
        case deleteCompletionRecord(UUID)
        case restoreEvent(CalendarEvent)
        case restoreTimeBlock(TimeBlock)
        case restoreTaskSnapshot(TaskItem, completionRecordID: UUID?)
    }
}

@MainActor
@Observable
public final class HarborStore {
    public private(set) var categories: [HarborCategory] = []
    public private(set) var labels: [HarborLabel] = []
    public private(set) var tasks: [TaskItem] = []
    public private(set) var completionRecords: [TaskCompletionRecord] = []
    public private(set) var events: [CalendarEvent] = []
    public private(set) var timeBlocks: [TimeBlock] = []
    public private(set) var habits: [Habit] = []
    public private(set) var habitEntries: [HabitEntry] = []
    public private(set) var shoppingItems: [ShoppingItem] = []
    public private(set) var wishListItems: [WishListItem] = []
    public private(set) var birthdays: [Birthday] = []
    public private(set) var captureItems: [CaptureItem] = []
    public var settings: AppSettings = .default

    public var lastError: String?
    public private(set) var undoStack: [UndoAction] = []

    public let repository: HarborRepository
    public let syncProvider: any CalendarSyncProvider

    public init(
        repository: HarborRepository,
        syncProvider: any CalendarSyncProvider = GoogleCalendarSyncProvider()
    ) {
        self.repository = repository
        self.syncProvider = syncProvider
        reloadAll()
    }

    public func reloadAll() {
        do {
            categories = try repository.fetchCategories()
            labels = try repository.fetchLabels()
            tasks = try repository.fetchTasks()
            completionRecords = try repository.fetchCompletionRecords()
            events = try repository.fetchEvents()
            timeBlocks = try repository.fetchTimeBlocks()
            habits = try repository.fetchHabits()
            habitEntries = try repository.fetchHabitEntries()
            shoppingItems = try repository.fetchShoppingItems()
            wishListItems = try repository.fetchWishListItems()
            birthdays = try repository.fetchBirthdays()
            captureItems = try repository.fetchCaptureItems()
            settings = try repository.fetchSettings()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - Lookup Helpers

    public var activeCategories: [HarborCategory] {
        categories.filter { !$0.isArchived }
    }

    public var archivedCategories: [HarborCategory] {
        categories.filter { $0.isArchived }
    }

    public var categoriesByID: [UUID: HarborCategory] {
        Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
    }

    public var labelsByID: [UUID: HarborLabel] {
        Dictionary(uniqueKeysWithValues: labels.map { ($0.id, $0) })
    }

    public var tasksByID: [UUID: TaskItem] {
        Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
    }

    public var eventsByID: [UUID: CalendarEvent] {
        Dictionary(uniqueKeysWithValues: events.map { ($0.id, $0) })
    }

    public var activeTimeBlock: TimeBlock? {
        timeBlocks.first(where: { $0.isActive })
    }

    public var activeHabits: [Habit] {
        habits.filter { !$0.isArchived }
    }

    public var archivedHabits: [Habit] {
        habits.filter { $0.isArchived }
    }

    public var hiddenCategoryIDSet: Set<UUID> {
        Set(settings.hiddenCategoryIDs)
    }

    // MARK: - Settings

    public func updateSettings(_ transform: (inout AppSettings) -> Void) {
        var next = settings
        transform(&next)
        settings = next
        persist { try repository.saveSettings(next) }
    }

    public func toggleCategoryVisibility(_ categoryID: UUID) {
        updateSettings { s in
            if s.hiddenCategoryIDs.contains(categoryID) {
                s.hiddenCategoryIDs.removeAll { $0 == categoryID }
            } else {
                s.hiddenCategoryIDs.append(categoryID)
            }
        }
    }

    // MARK: - Categories

    @discardableResult
    public func createCategory(name: String, colorHex: String) -> HarborCategory? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let nextOrder = (categories.map(\.sortOrder).max() ?? -1) + 1
        let category = HarborCategory(name: trimmed, colorHex: colorHex, sortOrder: nextOrder)
        persist {
            try repository.saveCategory(category)
            categories = try repository.fetchCategories()
        }
        return category
    }

    public func updateCategory(_ category: HarborCategory) {
        var copy = category
        copy.updatedAt = Date()
        persist {
            try repository.saveCategory(copy)
            categories = try repository.fetchCategories()
        }
    }

    public func reorderCategories(_ ordered: [HarborCategory]) {
        persist {
            let now = Date()
            for (index, item) in ordered.enumerated() {
                var copy = item
                copy.sortOrder = index
                copy.updatedAt = now
                try repository.saveCategory(copy)
            }
            categories = try repository.fetchCategories()
        }
    }

    public func archiveCategory(id: UUID, archived: Bool) {
        guard var cat = categoriesByID[id] else { return }
        cat.isArchived = archived
        updateCategory(cat)
    }

    public func deleteCategory(id: UUID) {
        persist {
            try repository.deleteCategory(id: id)
            categories = try repository.fetchCategories()
            tasks = try repository.fetchTasks()
            events = try repository.fetchEvents()
            timeBlocks = try repository.fetchTimeBlocks()
            habits = try repository.fetchHabits()
            shoppingItems = try repository.fetchShoppingItems()
            wishListItems = try repository.fetchWishListItems()
            if settings.hiddenCategoryIDs.contains(id) {
                settings.hiddenCategoryIDs.removeAll { $0 == id }
                try repository.saveSettings(settings)
            }
        }
    }

    // MARK: - Labels

    @discardableResult
    public func createLabel(name: String, colorHex: String = "#64748B") -> HarborLabel? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let label = HarborLabel(name: trimmed, colorHex: colorHex)
        persist {
            try repository.saveLabel(label)
            labels = try repository.fetchLabels()
        }
        return label
    }

    public func updateLabel(_ label: HarborLabel) {
        var copy = label
        copy.updatedAt = Date()
        persist {
            try repository.saveLabel(copy)
            labels = try repository.fetchLabels()
        }
    }

    public func deleteLabel(id: UUID) {
        persist {
            try repository.deleteLabel(id: id)
            labels = try repository.fetchLabels()
            tasks = try repository.fetchTasks()
            events = try repository.fetchEvents()
            timeBlocks = try repository.fetchTimeBlocks()
        }
    }

    // MARK: - Tasks

    @discardableResult
    public func createTaskFromInput(
        _ rawInput: String,
        listType: TaskListType? = nil,
        categoryID: UUID? = nil,
        defaultScheduledDate: Date? = nil,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> TaskItem? {
        let parsed = NaturalDateParser.parse(rawInput, referenceDate: referenceDate, calendar: calendar)
        guard !parsed.title.isEmpty else { return nil }
        return createTask(
            title: parsed.title,
            listType: listType ?? settings.defaultTaskList,
            categoryID: categoryID,
            scheduledDate: parsed.scheduledDate ?? defaultScheduledDate,
            scheduledHasTime: parsed.scheduledDate != nil ? parsed.scheduledHasTime : false,
            recurrence: parsed.recurrence
        )
    }

    @discardableResult
    public func createTask(
        title: String,
        notes: String = "",
        listType: TaskListType = .haveToDo,
        categoryID: UUID? = nil,
        labelIDs: [UUID] = [],
        scheduledDate: Date? = nil,
        scheduledHasTime: Bool = false,
        dueDate: Date? = nil,
        dueHasTime: Bool = false,
        recurrence: RecurrenceRule? = nil,
        priority: TaskPriority = .none,
        subtasks: [TaskSubtask] = []
    ) -> TaskItem? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let nextOrder = (tasks.map(\.sortOrder).max() ?? -1) + 1
        let now = Date()
        let task = TaskItem(
            title: trimmed,
            notes: notes,
            listType: listType,
            categoryID: categoryID,
            labelIDs: labelIDs,
            scheduledDate: scheduledDate,
            scheduledHasTime: scheduledHasTime,
            dueDate: dueDate,
            dueHasTime: dueHasTime,
            recurrence: recurrence,
            priority: priority,
            subtasks: subtasks,
            sortOrder: nextOrder,
            createdAt: now,
            updatedAt: now
        )
        persist {
            try repository.saveTask(task)
            tasks = try repository.fetchTasks()
        }
        return task
    }

    public func updateTask(_ task: TaskItem) {
        var copy = task
        copy.updatedAt = Date()
        persist {
            try repository.saveTask(copy)
            tasks = try repository.fetchTasks()
        }
    }

    public func toggleTaskCompletion(id: UUID, now: Date = Date(), calendar: Calendar = .current) {
        guard var task = tasksByID[id] else { return }
        let snapshot = task

        if task.isCompleted {
            task.completedAt = nil
            task.updatedAt = now
            persist {
                try repository.saveTask(task)
                tasks = try repository.fetchTasks()
            }
            pushUndo(UndoAction(label: "Restore task", kind: .restoreTask(snapshot)))
            return
        }

        // Completing a task always logs a completion record
        let record = TaskCompletionRecord(
            taskID: task.id,
            taskTitle: task.title,
            categoryID: task.categoryID,
            completedAt: now
        )

        if let rule = task.recurrence {
            // Advance recurring task while retaining completion history
            let baseScheduled = task.scheduledDate ?? now
            let nextScheduled = RecurrenceEngine.nextDate(after: baseScheduled, rule: rule, calendar: calendar)
            let nextDue: Date? = task.dueDate.flatMap { due in
                RecurrenceEngine.nextDate(after: due, rule: rule, calendar: calendar)
            }

            if nextScheduled == nil && nextDue == nil {
                task.completedAt = now
            } else {
                if task.scheduledDate != nil {
                    task.scheduledDate = nextScheduled
                } else if task.dueDate == nil {
                    task.scheduledDate = nextScheduled
                }
                if task.dueDate != nil {
                    task.dueDate = nextDue
                }
                task.subtasks = task.subtasks.map { sub in
                    TaskSubtask(id: sub.id, title: sub.title, isCompleted: false)
                }
            }
        } else {
            task.completedAt = now
        }
        task.updatedAt = now

        persist {
            try repository.saveCompletionRecord(record)
            try repository.saveTask(task)
            tasks = try repository.fetchTasks()
            completionRecords = try repository.fetchCompletionRecords()
        }
        pushUndo(UndoAction(label: "Complete \(snapshot.title)", kind: .restoreTaskSnapshot(snapshot, completionRecordID: record.id)))
    }

    public func toggleSubtask(taskID: UUID, subtaskID: UUID) {
        guard var task = tasksByID[taskID],
              let idx = task.subtasks.firstIndex(where: { $0.id == subtaskID }) else { return }
        task.subtasks[idx].isCompleted.toggle()
        updateTask(task)
    }

    public func moveTaskToTrash(id: UUID, now: Date = Date()) {
        guard var task = tasksByID[id] else { return }
        let snapshot = task
        task.deletedAt = now
        task.updatedAt = now
        persist {
            try repository.saveTask(task)
            tasks = try repository.fetchTasks()
        }
        pushUndo(UndoAction(label: "Delete \(snapshot.title)", kind: .restoreTask(snapshot)))
    }

    public func restoreTaskFromTrash(id: UUID) {
        guard var task = tasksByID[id] else { return }
        task.deletedAt = nil
        task.updatedAt = Date()
        updateTask(task)
    }

    public func deleteTaskPermanently(id: UUID) {
        persist {
            try repository.deleteTaskPermanently(id: id)
            tasks = try repository.fetchTasks()
            events = try repository.fetchEvents()
            timeBlocks = try repository.fetchTimeBlocks()
        }
    }

    public func emptyTrash() {
        let trashed = tasks.filter(\.isTrashed)
        persist {
            for item in trashed {
                try repository.deleteTaskPermanently(id: item.id)
            }
            tasks = try repository.fetchTasks()
            events = try repository.fetchEvents()
            timeBlocks = try repository.fetchTimeBlocks()
        }
    }

    public func reorderTasks(_ orderedSubset: [TaskItem]) {
        persist {
            let now = Date()
            for (index, item) in orderedSubset.enumerated() {
                var copy = item
                copy.sortOrder = index
                copy.updatedAt = now
                try repository.saveTask(copy)
            }
            tasks = try repository.fetchTasks()
        }
    }

    // MARK: - Calendar Events

    @discardableResult
    public func createEvent(
        title: String,
        notes: String = "",
        location: String = "",
        startAt: Date,
        endAt: Date,
        isAllDay: Bool = false,
        categoryID: UUID? = nil,
        labelIDs: [UUID] = [],
        recurrence: RecurrenceRule? = nil,
        reminderMinutes: Int? = nil,
        linkedTaskID: UUID? = nil
    ) -> CalendarEvent? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let now = Date()
        let event = CalendarEvent(
            title: trimmed,
            notes: notes,
            location: location,
            startAt: startAt,
            endAt: endAt,
            isAllDay: isAllDay,
            categoryID: categoryID,
            labelIDs: labelIDs,
            recurrence: recurrence,
            reminderMinutes: reminderMinutes,
            linkedTaskID: linkedTaskID,
            createdAt: now,
            updatedAt: now
        )
        persist {
            try repository.saveEvent(event)
            events = try repository.fetchEvents()
        }
        return event
    }

    public func updateEvent(_ event: CalendarEvent) {
        var copy = event
        copy.updatedAt = Date()
        persist {
            try repository.saveEvent(copy)
            events = try repository.fetchEvents()
        }
    }

    public func deleteEvent(id: UUID) {
        guard let snapshot = eventsByID[id] else { return }
        persist {
            try repository.deleteEvent(id: id)
            events = try repository.fetchEvents()
            timeBlocks = try repository.fetchTimeBlocks()
        }
        pushUndo(UndoAction(label: "Delete \(snapshot.title)", kind: .restoreEvent(snapshot)))
    }

    @discardableResult
    public func scheduleTaskOnCalendar(
        taskID: UUID,
        startAt: Date,
        durationMinutes: Int = 60
    ) -> CalendarEvent? {
        guard var task = tasksByID[taskID] else { return nil }
        let endAt = startAt.addingTimeInterval(TimeInterval(max(15, durationMinutes) * 60))
        task.scheduledDate = startAt
        task.scheduledHasTime = true
        task.updatedAt = Date()

        let event = createEvent(
            title: task.title,
            notes: task.notes,
            startAt: startAt,
            endAt: endAt,
            isAllDay: false,
            categoryID: task.categoryID,
            labelIDs: task.labelIDs,
            linkedTaskID: task.id
        )
        updateTask(task)
        return event
    }

    // MARK: - Time Blocks

    @discardableResult
    public func startTimeBlock(
        activityName: String = "",
        notes: String = "",
        categoryID: UUID? = nil,
        labelIDs: [UUID] = [],
        linkedTaskID: UUID? = nil,
        linkedEventID: UUID? = nil,
        startedAt: Date = Date()
    ) -> TimeBlock {
        // Ensure only one active time block at a time
        if var existing = activeTimeBlock {
            existing.endedAt = startedAt
            existing.adjustedDurationSeconds = TimeBlockAnalytics.roundToQuarterHour(existing.rawElapsedSeconds(now: startedAt))
            existing.updatedAt = startedAt
            try? repository.saveTimeBlock(existing)
        }

        let block = TimeBlock(
            activityName: activityName.trimmingCharacters(in: .whitespacesAndNewlines),
            notes: notes,
            categoryID: categoryID,
            labelIDs: labelIDs,
            startedAt: startedAt,
            endedAt: nil,
            adjustedDurationSeconds: nil,
            linkedTaskID: linkedTaskID,
            linkedEventID: linkedEventID,
            createdAt: startedAt,
            updatedAt: startedAt
        )
        persist {
            try repository.saveTimeBlock(block)
            timeBlocks = try repository.fetchTimeBlocks()
        }
        return block
    }

    @discardableResult
    public func stopActiveTimeBlock(at endedAt: Date = Date()) -> TimeBlock? {
        guard var active = activeTimeBlock else { return nil }
        let safeEnd = max(active.startedAt, endedAt)
        active.endedAt = safeEnd
        active.adjustedDurationSeconds = TimeBlockAnalytics.roundToQuarterHour(active.rawElapsedSeconds(now: safeEnd))
        active.updatedAt = safeEnd
        persist {
            try repository.saveTimeBlock(active)
            timeBlocks = try repository.fetchTimeBlocks()
        }
        return active
    }

    @discardableResult
    public func createManualTimeBlock(
        activityName: String,
        notes: String = "",
        categoryID: UUID? = nil,
        labelIDs: [UUID] = [],
        startedAt: Date,
        endedAt: Date,
        adjustedDurationSeconds: Int? = nil,
        linkedTaskID: UUID? = nil,
        linkedEventID: UUID? = nil
    ) -> TimeBlock {
        let safeEnd = max(startedAt, endedAt)
        let now = Date()
        let block = TimeBlock(
            activityName: activityName.trimmingCharacters(in: .whitespacesAndNewlines),
            notes: notes,
            categoryID: categoryID,
            labelIDs: labelIDs,
            startedAt: startedAt,
            endedAt: safeEnd,
            adjustedDurationSeconds: adjustedDurationSeconds,
            linkedTaskID: linkedTaskID,
            linkedEventID: linkedEventID,
            createdAt: now,
            updatedAt: now
        )
        persist {
            try repository.saveTimeBlock(block)
            timeBlocks = try repository.fetchTimeBlocks()
        }
        return block
    }

    public func updateTimeBlock(_ block: TimeBlock) {
        var copy = block
        copy.updatedAt = Date()
        persist {
            try repository.saveTimeBlock(copy)
            timeBlocks = try repository.fetchTimeBlocks()
        }
    }

    public func deleteTimeBlock(id: UUID) {
        guard let snapshot = timeBlocks.first(where: { $0.id == id }) else { return }
        persist {
            try repository.deleteTimeBlock(id: id)
            timeBlocks = try repository.fetchTimeBlocks()
        }
        pushUndo(UndoAction(label: "Delete time block", kind: .restoreTimeBlock(snapshot)))
    }

    // MARK: - Undo

    public var canUndo: Bool { !undoStack.isEmpty }

    public var nextUndoLabel: String? { undoStack.last?.label }

    public var latestUndoAction: UndoAction? { undoStack.last }

    public func undo() {
        guard let action = undoStack.popLast() else { return }
        switch action.kind {
        case .restoreTask(let task):
            persist {
                try repository.saveTask(task)
                tasks = try repository.fetchTasks()
            }
        case .deleteCompletionRecord(let recordID):
            persist {
                try repository.deleteCompletionRecord(id: recordID)
                completionRecords = try repository.fetchCompletionRecords()
            }
        case .restoreTaskSnapshot(let task, let recordID):
            persist {
                try repository.saveTask(task)
                if let recordID {
                    try repository.deleteCompletionRecord(id: recordID)
                }
                tasks = try repository.fetchTasks()
                completionRecords = try repository.fetchCompletionRecords()
            }
        case .restoreEvent(let event):
            persist {
                try repository.saveEvent(event)
                try repository.clearTombstone(entityType: "calendar_event", recordID: event.id)
                events = try repository.fetchEvents()
            }
        case .restoreTimeBlock(let block):
            persist {
                try repository.saveTimeBlock(block)
                try repository.clearTombstone(entityType: "time_block", recordID: block.id)
                timeBlocks = try repository.fetchTimeBlocks()
            }
        }
    }

    // MARK: - Habits

    @discardableResult
    public func createHabit(
        name: String,
        kind: HabitKind = .boolean,
        targetValue: Double? = nil,
        unit: String? = nil,
        categoryID: UUID? = nil,
        scheduledWeekdays: [Int] = [],
        createdAt: Date = Date()
    ) -> Habit? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let nextOrder = (habits.map(\.sortOrder).max() ?? -1) + 1
        let habit = Habit(
            name: trimmed,
            kind: kind,
            targetValue: targetValue,
            unit: unit,
            categoryID: categoryID,
            scheduledWeekdays: scheduledWeekdays,
            sortOrder: nextOrder,
            createdAt: createdAt
        )
        persist {
            try repository.saveHabit(habit)
            habits = try repository.fetchHabits()
        }
        return habit
    }

    public func updateHabit(_ habit: Habit) {
        var copy = habit
        copy.updatedAt = Date()
        persist {
            try repository.saveHabit(copy)
            habits = try repository.fetchHabits()
        }
    }

    public func archiveHabit(id: UUID, archived: Bool) {
        guard var habit = habits.first(where: { $0.id == id }) else { return }
        habit.isArchived = archived
        updateHabit(habit)
    }

    public func deleteHabit(id: UUID) {
        persist {
            try repository.deleteHabit(id: id)
            habits = try repository.fetchHabits()
            habitEntries = try repository.fetchHabitEntries()
        }
    }

    public func saveHabitEntry(_ entry: HabitEntry) {
        persist {
            try repository.saveHabitEntry(entry)
            habitEntries = try repository.fetchHabitEntries()
        }
    }

    public func logHabitDay(
        habitID: UUID,
        date: Date,
        value: Double,
        isSkipped: Bool = false,
        isFailed: Bool = false,
        calendar: Calendar = .current
    ) {
        let key = HabitAnalytics.dayKey(for: date, calendar: calendar)
        let existing = habitEntries.first { $0.habitID == habitID && $0.dayKey == key }
        let entry = HabitEntry(
            id: existing?.id ?? UUID(),
            habitID: habitID,
            dayKey: key,
            value: max(0, value),
            isSkipped: isSkipped,
            isFailed: isFailed,
            notes: existing?.notes ?? "",
            updatedAt: Date()
        )
        persist {
            try repository.saveHabitEntry(entry)
            habitEntries = try repository.fetchHabitEntries()
        }
    }

    public func clearHabitDay(habitID: UUID, date: Date, calendar: Calendar = .current) {
        let key = HabitAnalytics.dayKey(for: date, calendar: calendar)
        guard let existing = habitEntries.first(where: { $0.habitID == habitID && $0.dayKey == key }) else { return }
        persist {
            try repository.deleteHabitEntry(id: existing.id)
            habitEntries = try repository.fetchHabitEntries()
        }
    }

    /// Toggles/cycles a day cell on click so the habit grid feels instant and effortless.
    public func cycleHabitDay(habitID: UUID, date: Date, now: Date = Date(), calendar: Calendar = .current) {
        guard let habit = habits.first(where: { $0.id == habitID }) else { return }
        let key = HabitAnalytics.dayKey(for: date, calendar: calendar)
        let existing = habitEntries.first { $0.habitID == habitID && $0.dayKey == key }
        let currentVal = existing?.value ?? 0

        switch habit.kind {
        case .boolean, .frequency:
            if existing?.isSkipped == true {
                clearHabitDay(habitID: habitID, date: date, calendar: calendar)
            } else if currentVal >= 1 {
                clearHabitDay(habitID: habitID, date: date, calendar: calendar)
            } else {
                logHabitDay(habitID: habitID, date: date, value: 1, calendar: calendar)
            }

        case .avoidance:
            let dayStart = calendar.startOfDay(for: date)
            let todayStart = calendar.startOfDay(for: now)
            let createdStart = calendar.startOfDay(for: habit.createdAt)
            if existing?.isSkipped == true {
                clearHabitDay(habitID: habitID, date: date, calendar: calendar)
            } else if existing?.isFailed == true {
                logHabitDay(habitID: habitID, date: date, value: 0, isSkipped: true, isFailed: false, calendar: calendar)
            } else if existing == nil && dayStart < todayStart && dayStart < createdStart {
                // Retroactively clicking a blank pre-start day marks it clean/avoided first,
                // then cycles to Slipped (X), Rest (-), and Clear.
                logHabitDay(habitID: habitID, date: date, value: 1, isSkipped: false, isFailed: false, calendar: calendar)
            } else {
                logHabitDay(habitID: habitID, date: date, value: 0, isSkipped: false, isFailed: true, calendar: calendar)
            }

        case .count, .quantity, .duration:
            let step: Double = habit.kind == .duration ? 15 : 1
            if existing?.isSkipped == true {
                clearHabitDay(habitID: habitID, date: date, calendar: calendar)
            } else if currentVal >= habit.targetValue {
                clearHabitDay(habitID: habitID, date: date, calendar: calendar)
            } else {
                logHabitDay(habitID: habitID, date: date, value: min(habit.targetValue, currentVal + step), calendar: calendar)
            }
        }
    }

    public func toggleSkipHabitDay(habitID: UUID, date: Date, calendar: Calendar = .current) {
        let key = HabitAnalytics.dayKey(for: date, calendar: calendar)
        let existing = habitEntries.first { $0.habitID == habitID && $0.dayKey == key }
        if existing?.isSkipped == true {
            clearHabitDay(habitID: habitID, date: date, calendar: calendar)
        } else {
            logHabitDay(habitID: habitID, date: date, value: 0, isSkipped: true, isFailed: false, calendar: calendar)
        }
    }

    public func habitEntries(for habitID: UUID) -> [HabitEntry] {
        habitEntries.filter { $0.habitID == habitID }
    }

    // MARK: - Shopping List

    public var activeShoppingItems: [ShoppingItem] {
        shoppingItems.filter { !$0.isPurchased }
    }

    public var purchasedShoppingItems: [ShoppingItem] {
        shoppingItems.filter(\.isPurchased)
    }

    public var shoppingListNames: [String] {
        let names = Set(shoppingItems.map(\.listName))
        return names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    @discardableResult
    public func createShoppingItem(
        name: String,
        quantity: String = "",
        storeName: String = "",
        listName: String = "Shopping",
        categoryID: UUID? = nil
    ) -> ShoppingItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let item = ShoppingItem(
            name: trimmed,
            quantity: quantity.trimmingCharacters(in: .whitespacesAndNewlines),
            storeName: storeName.trimmingCharacters(in: .whitespacesAndNewlines),
            listName: listName,
            categoryID: categoryID
        )
        persist {
            try repository.saveShoppingItem(item)
            shoppingItems = try repository.fetchShoppingItems()
        }
        return item
    }

    public func updateShoppingItem(_ item: ShoppingItem) {
        var copy = item
        copy.updatedAt = Date()
        persist {
            try repository.saveShoppingItem(copy)
            shoppingItems = try repository.fetchShoppingItems()
        }
    }

    public func toggleShoppingItemPurchased(id: UUID, now: Date = Date()) {
        guard var item = shoppingItems.first(where: { $0.id == id }) else { return }
        item.purchasedAt = item.isPurchased ? nil : now
        updateShoppingItem(item)
    }

    /// Re-adds a previously purchased item as a fresh active entry while keeping purchase history intact.
    @discardableResult
    public func reAddShoppingItem(from historyItem: ShoppingItem) -> ShoppingItem? {
        createShoppingItem(
            name: historyItem.name,
            quantity: historyItem.quantity,
            storeName: historyItem.storeName,
            listName: historyItem.listName,
            categoryID: historyItem.categoryID
        )
    }

    public func deleteShoppingItem(id: UUID) {
        persist {
            try repository.deleteShoppingItem(id: id)
            shoppingItems = try repository.fetchShoppingItems()
        }
    }

    // MARK: - Wish List

    public var activeWishListItems: [WishListItem] {
        wishListItems.filter { !$0.isPurchased }
    }

    public var purchasedWishListItems: [WishListItem] {
        wishListItems.filter(\.isPurchased)
    }

    @discardableResult
    public func createWishListItem(
        name: String,
        urlString: String = "",
        price: Double? = nil,
        notes: String = "",
        priority: TaskPriority = .none,
        categoryID: UUID? = nil
    ) -> WishListItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let item = WishListItem(
            name: trimmed,
            urlString: urlString.trimmingCharacters(in: .whitespacesAndNewlines),
            price: price,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            priority: priority,
            categoryID: categoryID
        )
        persist {
            try repository.saveWishListItem(item)
            wishListItems = try repository.fetchWishListItems()
        }
        return item
    }

    public func updateWishListItem(_ item: WishListItem) {
        var copy = item
        copy.updatedAt = Date()
        persist {
            try repository.saveWishListItem(copy)
            wishListItems = try repository.fetchWishListItems()
        }
    }

    public func toggleWishListItemPurchased(id: UUID, now: Date = Date()) {
        guard var item = wishListItems.first(where: { $0.id == id }) else { return }
        item.purchasedAt = item.isPurchased ? nil : now
        updateWishListItem(item)
    }

    public func deleteWishListItem(id: UUID) {
        persist {
            try repository.deleteWishListItem(id: id)
            wishListItems = try repository.fetchWishListItems()
        }
    }

    // MARK: - Birthdays

    @discardableResult
    public func createBirthday(
        name: String,
        month: Int,
        day: Int,
        birthYear: Int? = nil,
        notes: String = ""
    ) -> Birthday? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let now = Date()
        let birthday = Birthday(
            name: trimmed,
            month: month,
            day: day,
            birthYear: birthYear,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: now,
            updatedAt: now
        )
        persist {
            try repository.saveBirthday(birthday)
            birthdays = try repository.fetchBirthdays()
        }
        return birthday
    }

    public func updateBirthday(_ birthday: Birthday) {
        var copy = birthday
        copy.updatedAt = Date()
        persist {
            try repository.saveBirthday(copy)
            birthdays = try repository.fetchBirthdays()
        }
    }

    public func deleteBirthday(id: UUID) {
        persist {
            try repository.deleteBirthday(id: id)
            birthdays = try repository.fetchBirthdays()
        }
    }

    // MARK: - Capture Items (Universal Inbox)

    public var pendingCaptureItems: [CaptureItem] {
        captureItems.filter { !$0.isProcessed }
    }

    public var processedCaptureItems: [CaptureItem] {
        captureItems
            .filter(\.isProcessed)
            .sorted { ($0.processedAt ?? $0.updatedAt) > ($1.processedAt ?? $1.updatedAt) }
    }

    @discardableResult
    public func createCaptureItem(
        text: String,
        source: CaptureSource = .text,
        createdAt: Date = Date()
    ) -> CaptureItem? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let item = CaptureItem(
            text: trimmed,
            source: source,
            createdAt: createdAt,
            updatedAt: createdAt
        )
        persist {
            try repository.saveCaptureItem(item)
            captureItems = try repository.fetchCaptureItems()
        }
        return item
    }

    public func updateCaptureItem(_ item: CaptureItem) {
        var copy = item
        copy.updatedAt = Date()
        persist {
            try repository.saveCaptureItem(copy)
            captureItems = try repository.fetchCaptureItems()
        }
    }

    public func deleteCaptureItem(id: UUID) {
        persist {
            try repository.deleteCaptureItem(id: id)
            captureItems = try repository.fetchCaptureItems()
        }
    }

    public func markCaptureProcessed(
        id: UUID,
        target: String,
        recordID: UUID? = nil,
        now: Date = Date()
    ) {
        guard var item = captureItems.first(where: { $0.id == id }) else { return }
        item.processedAt = now
        item.processedTarget = target
        item.processedRecordID = recordID
        item.updatedAt = now
        persist {
            try repository.saveCaptureItem(item)
            captureItems = try repository.fetchCaptureItems()
        }
    }

    public func restoreCaptureItem(id: UUID) {
        guard var item = captureItems.first(where: { $0.id == id }) else { return }
        item.processedAt = nil
        item.processedTarget = nil
        item.processedRecordID = nil
        item.updatedAt = Date()
        persist {
            try repository.saveCaptureItem(item)
            captureItems = try repository.fetchCaptureItems()
        }
    }

    /// Promotes a capture directly into a task (parsing any natural-language dates/recurrence).
    @discardableResult
    public func promoteCaptureToTask(
        id: UUID,
        listType: TaskListType = .haveToDo,
        categoryID: UUID? = nil,
        referenceDate: Date = Date()
    ) -> TaskItem? {
        guard let item = captureItems.first(where: { $0.id == id }) else { return nil }
        let parsed = NaturalDateParser.parse(item.text, referenceDate: referenceDate)
        let title = parsed.title.isEmpty ? item.text : parsed.title
        guard let task = createTask(
            title: title,
            listType: listType,
            categoryID: categoryID,
            scheduledDate: parsed.scheduledDate,
            scheduledHasTime: parsed.scheduledHasTime,
            recurrence: parsed.recurrence
        ) else { return nil }
        markCaptureProcessed(id: id, target: "task", recordID: task.id, now: referenceDate)
        return task
    }

    @discardableResult
    public func promoteCaptureToShoppingItem(
        id: UUID,
        listName: String = "Shopping",
        categoryID: UUID? = nil,
        now: Date = Date()
    ) -> ShoppingItem? {
        guard let item = captureItems.first(where: { $0.id == id }) else { return nil }
        guard let shopping = createShoppingItem(
            name: item.text,
            listName: listName,
            categoryID: categoryID
        ) else { return nil }
        markCaptureProcessed(id: id, target: "shopping", recordID: shopping.id, now: now)
        return shopping
    }

    @discardableResult
    public func promoteCaptureToWishListItem(
        id: UUID,
        categoryID: UUID? = nil,
        now: Date = Date()
    ) -> WishListItem? {
        guard let item = captureItems.first(where: { $0.id == id }) else { return nil }
        guard let wish = createWishListItem(
            name: item.text,
            categoryID: categoryID
        ) else { return nil }
        markCaptureProcessed(id: id, target: "wishlist", recordID: wish.id, now: now)
        return wish
    }

    // MARK: - Export

    public func exportJSONData() throws -> Data {
        let version = try DatabaseMigrations.appliedVersion(in: repository.database)
        let bundle = HarborExportBundle(
            schemaVersion: version,
            categories: categories,
            labels: labels,
            tasks: tasks,
            completionRecords: completionRecords,
            events: events,
            timeBlocks: timeBlocks,
            habits: habits,
            habitEntries: habitEntries,
            shoppingItems: shoppingItems,
            wishListItems: wishListItems,
            birthdays: birthdays,
            captureItems: captureItems,
            settings: settings
        )
        return try ExportService.encodeJSON(bundle)
    }

    // MARK: - Private

    private func pushUndo(_ action: UndoAction) {
        undoStack.append(action)
        if undoStack.count > 25 {
            undoStack.removeFirst(undoStack.count - 25)
        }
    }

    private func persist(_ work: () throws -> Void) {
        do {
            try work()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }
}
