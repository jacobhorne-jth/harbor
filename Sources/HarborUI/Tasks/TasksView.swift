import SwiftUI
import UniformTypeIdentifiers
import HarborCore

public enum TasksFilter: Hashable, Identifiable {
    case inbox
    case today
    case upcoming
    case haveToDo
    case wantToDo
    case category(UUID)
    case completed
    case trash

    public var id: String {
        switch self {
        case .inbox: return "inbox"
        case .today: return "today"
        case .upcoming: return "upcoming"
        case .haveToDo: return "haveToDo"
        case .wantToDo: return "wantToDo"
        case .category(let id): return "cat_\(id.uuidString)"
        case .completed: return "completed"
        case .trash: return "trash"
        }
    }

    public func title(categoriesByID: [UUID: HarborCategory]) -> String {
        switch self {
        case .inbox: return "Inbox"
        case .today: return "Today"
        case .upcoming: return "Upcoming"
        case .haveToDo: return "Have to Do"
        case .wantToDo: return "Want to Do"
        case .category(let id): return categoriesByID[id]?.name ?? "Category"
        case .completed: return "Completed"
        case .trash: return "Trash"
        }
    }
}

public struct TasksView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    @State private var selectedFilter: TasksFilter
    @State private var searchText: String = ""
    @State private var labelFilterID: UUID? = nil
    @State private var newTaskInput: String = ""
    @State private var editingTask: TaskItem? = nil
    @State private var schedulingTask: TaskItem? = nil
    @State private var draggingTaskID: UUID? = nil

    public init(store: HarborStore, initialFilter: TasksFilter = .haveToDo) {
        self.store = store
        self._selectedFilter = State(initialValue: initialFilter)
    }

    public var body: some View {
        HStack(spacing: 0) {
            filterSidebar

            Rectangle()
                .fill(HarborTheme.border(colorScheme))
                .frame(width: 1)

            mainListPane
        }
        .background(HarborTheme.canvasBackground(colorScheme))
        .sheet(item: $editingTask) { task in
            TaskEditorView(store: store, task: task)
        }
        .sheet(item: $schedulingTask) { task in
            ScheduleTaskSheet(store: store, task: task)
        }
    }

    private var filterSidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 3) {
                filterRow(.inbox, icon: "tray", count: inboxCount)
                filterRow(.today, icon: "sun.max", count: todayCount)
                filterRow(.upcoming, icon: "calendar", count: upcomingCount)

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)

                filterRow(.haveToDo, icon: "checkmark.circle", count: listCount(.haveToDo))
                filterRow(.wantToDo, icon: "sparkles", count: listCount(.wantToDo))

                if !store.activeCategories.isEmpty {
                    Rectangle()
                        .fill(HarborTheme.borderSubtle(colorScheme))
                        .frame(height: 1)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 10)

                    Text("CATEGORIES")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 4)

                    ForEach(store.activeCategories) { category in
                        categoryFilterRow(category)
                    }
                }

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)

                filterRow(.completed, icon: "clock.arrow.circlepath", count: nil)
                filterRow(.trash, icon: "trash", count: trashCount == 0 ? nil : trashCount)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 18)
        }
        .frame(width: 216)
        .background(HarborTheme.panelHeaderBackground(colorScheme))
    }

    private func filterRow(_ filter: TasksFilter, icon: String, count: Int?) -> some View {
        let isSelected = selectedFilter == filter
        return Button {
            selectedFilter = filter
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .frame(width: 18)
                Text(filter.title(categoriesByID: store.categoriesByID))
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.78))
                    .lineLimit(1)
                Spacer()
                if let count, count > 0 {
                    Text("\(count)")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(
                isSelected ? HarborTheme.panelBackground(colorScheme) : Color.clear,
                in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    .strokeBorder(isSelected ? HarborTheme.border(colorScheme) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func categoryFilterRow(_ category: HarborCategory) -> some View {
        let filter = TasksFilter.category(category.id)
        let isSelected = selectedFilter == filter
        let count = store.tasks.filter { $0.isActive && $0.categoryID == category.id }.count
        return Button {
            selectedFilter = filter
        } label: {
            HStack(spacing: 10) {
                CategoryDot(colorHex: category.colorHex, size: 8)
                    .frame(width: 18)
                Text(category.name)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.78))
                    .lineLimit(1)
                Spacer()
                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(
                isSelected ? HarborTheme.panelBackground(colorScheme) : Color.clear,
                in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    .strokeBorder(isSelected ? HarborTheme.border(colorScheme) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var mainListPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header
                HStack(spacing: 12) {
                    Text(selectedFilter.title(categoriesByID: store.categoriesByID))
                        .font(.system(size: 25, weight: .bold))
                        .tracking(-0.4)

                    Spacer()

                    if !store.labels.isEmpty && selectedFilter != .completed && selectedFilter != .trash {
                        Picker("Label", selection: $labelFilterID) {
                            Text("All labels").tag(Optional<UUID>.none)
                            ForEach(store.labels) { label in
                                Text(label.name).tag(Optional(label.id))
                            }
                        }
                        .labelsHidden()
                        .controlSize(.large)
                        .frame(width: 140)
                    }

                    HarborInputBox(height: 34) {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                            TextField("Search", text: $searchText)
                                .textFieldStyle(.plain)
                                .font(.system(size: 13.5))
                        }
                    }
                    .frame(width: 200)

                    if selectedFilter == .trash && trashCount > 0 {
                        Button("Empty Trash", role: .destructive) {
                            store.emptyTrash()
                        }
                        .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    }
                }

                // Inline task creation bar
                if selectedFilter != .completed && selectedFilter != .trash {
                    inlineAddBar
                }

                // Structured panel list
                let items = filteredTasks
                HarborPanel(
                    title: selectedFilter.title(categoriesByID: store.categoriesByID),
                    count: selectedFilter == .completed ? nil : items.count
                ) {
                    if selectedFilter == .completed {
                        completedHistoryContent
                    } else if items.isEmpty {
                        HarborEmptyState(
                            systemImage: "checkmark.circle",
                            title: "No tasks here"
                        )
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { idx, task in
                                TaskRowView(
                                    task: task,
                                    categoriesByID: store.categoriesByID,
                                    labelsByID: store.labelsByID,
                                    showListTag: showListTag,
                                    hideTodayLabel: selectedFilter == .today,
                                    hasLinkedEvent: linkedTaskIDs.contains(task.id),
                                    onToggleComplete: {
                                        store.toggleTaskCompletion(id: task.id)
                                    },
                                    onSelect: {
                                        editingTask = task
                                    },
                                    onStartTimeBlock: {
                                        store.startTimeBlock(
                                            activityName: task.title,
                                            categoryID: task.categoryID,
                                            labelIDs: task.labelIDs,
                                            linkedTaskID: task.id
                                        )
                                    },
                                    onScheduleOnCalendar: {
                                        schedulingTask = task
                                    },
                                    onMoveToList: { newList in
                                        var copy = task
                                        copy.listType = newList
                                        store.updateTask(copy)
                                    },
                                    onAssignCategory: { newCatID in
                                        var copy = task
                                        copy.categoryID = newCatID
                                        store.updateTask(copy)
                                    },
                                    onSetPriority: { newPriority in
                                        var copy = task
                                        copy.priority = newPriority
                                        store.updateTask(copy)
                                    },
                                    onRestore: task.isTrashed ? {
                                        store.restoreTaskFromTrash(id: task.id)
                                    } : nil,
                                    onDelete: {
                                        if task.isTrashed {
                                            store.deleteTaskPermanently(id: task.id)
                                        } else {
                                            store.moveTaskToTrash(id: task.id)
                                        }
                                    }
                                )
                                .padding(.horizontal, 10)
                                .onDrag {
                                    draggingTaskID = task.id
                                    return NSItemProvider(object: task.id.uuidString as NSString)
                                }
                                .onDrop(
                                    of: [UTType.text],
                                    delegate: TaskReorderDropDelegate(
                                        targetTask: task,
                                        tasks: items,
                                        draggingTaskID: $draggingTaskID,
                                        onReorder: { reordered in
                                            store.reorderTasks(reordered)
                                        }
                                    )
                                )

                                if idx < items.count - 1 {
                                    Rectangle()
                                        .fill(HarborTheme.borderSubtle(colorScheme))
                                        .frame(height: 1)
                                        .padding(.leading, 50)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .frame(maxWidth: 960, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private var inlineAddBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HarborInputBox(height: 46) {
                HStack(spacing: 10) {
                    Image(systemName: "plus")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Add a task (e.g. Review notes tomorrow)...", text: $newTaskInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14.5))
                        .onSubmit(addInlineTask)
                    if !newTaskInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button("Add", action: addInlineTask)
                            .buttonStyle(HarborPrimaryButtonStyle())
                    }
                }
            }

            let parsed = NaturalDateParser.parse(newTaskInput)
            if !newTaskInput.isEmpty && (parsed.scheduledDate != nil || parsed.recurrence != nil) {
                HStack(spacing: 12) {
                    if let d = parsed.scheduledDate {
                        Text(HarborTheme.shortDateLabel(d, hasTime: parsed.scheduledHasTime))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(HarborTheme.subtleAccent)
                    }
                    if let r = parsed.recurrence {
                        Text(r.shortLabel)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.leading, 4)
            }
        }
    }

    @ViewBuilder
    private var completedHistoryContent: some View {
        let completedTasks = filteredTasks
        let records = store.completionRecords.filter { rec in
            searchText.isEmpty || rec.taskTitle.localizedCaseInsensitiveContains(searchText)
        }

        if completedTasks.isEmpty && records.isEmpty {
            HarborEmptyState(
                systemImage: "clock.arrow.circlepath",
                title: "No completed tasks"
            )
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(completedTasks.enumerated()), id: \.element.id) { idx, task in
                    TaskRowView(
                        task: task,
                        categoriesByID: store.categoriesByID,
                        labelsByID: store.labelsByID,
                        onToggleComplete: { store.toggleTaskCompletion(id: task.id) },
                        onSelect: { editingTask = task },
                        onDelete: { store.moveTaskToTrash(id: task.id) }
                    )
                    .padding(.horizontal, 10)
                    if idx < completedTasks.count - 1 {
                        Rectangle()
                            .fill(HarborTheme.borderSubtle(colorScheme))
                            .frame(height: 1)
                            .padding(.leading, 50)
                    }
                }

                if !records.isEmpty {
                    Text("HISTORY")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(HarborTheme.controlSurface(colorScheme).opacity(0.6))

                    ForEach(Array(records.prefix(50).enumerated()), id: \.element.id) { idx, record in
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                            Text(record.taskTitle)
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if let catID = record.categoryID, let cat = store.categoriesByID[catID] {
                                CategoryDotLabel(category: cat, font: .system(size: 12))
                            }
                            Text(HarborTheme.shortDateLabel(record.completedAt, hasTime: true))
                                .font(.system(size: 12).monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 18)
                        if idx < min(50, records.count) - 1 {
                            Rectangle()
                                .fill(HarborTheme.borderSubtle(colorScheme))
                                .frame(height: 1)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Filtering

    private var showListTag: Bool {
        switch selectedFilter {
        case .inbox, .category, .completed, .trash: return true
        default: return false
        }
    }

    private var filteredTasks: [TaskItem] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        return store.tasks.filter { task in
            let matchesFilter: Bool
            switch selectedFilter {
            case .inbox:
                matchesFilter = task.isInbox
            case .today:
                guard task.isActive else { return false }
                let dueMatch = task.dueDate.map { cal.startOfDay(for: $0) <= todayStart } ?? false
                let schedMatch = task.scheduledDate.map { cal.startOfDay(for: $0) <= todayStart } ?? false
                matchesFilter = dueMatch || schedMatch
            case .upcoming:
                guard task.isActive else { return false }
                let futureDue = task.dueDate.map { cal.startOfDay(for: $0) > todayStart } ?? false
                let futureSched = task.scheduledDate.map { cal.startOfDay(for: $0) > todayStart } ?? false
                matchesFilter = futureDue || futureSched
            case .haveToDo:
                matchesFilter = task.isActive && task.listType == .haveToDo
            case .wantToDo:
                matchesFilter = task.isActive && task.listType == .wantToDo
            case .category(let id):
                matchesFilter = task.isActive && task.categoryID == id
            case .completed:
                matchesFilter = task.isCompleted && !task.isTrashed
            case .trash:
                matchesFilter = task.isTrashed
            }
            guard matchesFilter else { return false }

            if let labelFilterID, !task.labelIDs.contains(labelFilterID) {
                return false
            }

            if !query.isEmpty {
                let inTitle = task.title.localizedCaseInsensitiveContains(query)
                let inNotes = task.notes.localizedCaseInsensitiveContains(query)
                guard inTitle || inNotes else { return false }
            }
            return true
        }
        .sorted {
            if selectedFilter == .completed {
                return ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
            }
            if selectedFilter == .upcoming {
                let d0 = $0.scheduledDate ?? $0.dueDate ?? .distantFuture
                let d1 = $1.scheduledDate ?? $1.dueDate ?? .distantFuture
                if d0 != d1 { return d0 < d1 }
            }
            if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
            return $0.createdAt < $1.createdAt
        }
    }

    private var inboxCount: Int { store.tasks.filter(\.isInbox).count }
    private var todayCount: Int {
        TodayPlanner.tasksForTodayList(tasks: store.tasks, includeWantToDo: true).count
    }
    private var upcomingCount: Int {
        let todayStart = Calendar.current.startOfDay(for: Date())
        return store.tasks.filter { task in
            guard task.isActive else { return false }
            let futureDue = task.dueDate.map { Calendar.current.startOfDay(for: $0) > todayStart } ?? false
            let futureSched = task.scheduledDate.map { Calendar.current.startOfDay(for: $0) > todayStart } ?? false
            return futureDue || futureSched
        }.count
    }
    private func listCount(_ list: TaskListType) -> Int {
        store.tasks.filter { $0.isActive && $0.listType == list }.count
    }
    private var trashCount: Int { store.tasks.filter(\.isTrashed).count }
    private var linkedTaskIDs: Set<UUID> {
        Set(store.events.compactMap(\.linkedTaskID))
    }

    private func addInlineTask() {
        let trimmed = newTaskInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let targetList: TaskListType = selectedFilter == .wantToDo ? .wantToDo : .haveToDo
        let targetCategory: UUID?
        if case .category(let id) = selectedFilter {
            targetCategory = id
        } else {
            targetCategory = nil
        }
        let defaultScheduled: Date? = selectedFilter == .today ? Calendar.current.startOfDay(for: Date()) : nil

        store.createTaskFromInput(
            trimmed,
            listType: targetList,
            categoryID: targetCategory,
            defaultScheduledDate: defaultScheduled
        )
        newTaskInput = ""
    }
}

private struct TaskReorderDropDelegate: DropDelegate {
    let targetTask: TaskItem
    let tasks: [TaskItem]
    @Binding var draggingTaskID: UUID?
    let onReorder: ([TaskItem]) -> Void

    func performDrop(info: DropInfo) -> Bool {
        draggingTaskID = nil
        return true
    }

    func dropEntered(info: DropInfo) {
        guard let draggingTaskID,
              draggingTaskID != targetTask.id,
              let fromIndex = tasks.firstIndex(where: { $0.id == draggingTaskID }),
              let toIndex = tasks.firstIndex(where: { $0.id == targetTask.id }) else {
            return
        }
        var copy = tasks
        let moved = copy.remove(at: fromIndex)
        copy.insert(moved, at: toIndex)
        onReorder(copy)
    }
}
