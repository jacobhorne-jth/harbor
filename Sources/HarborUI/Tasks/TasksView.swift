import SwiftUI
import UniformTypeIdentifiers
import HarborCore

public enum TasksFilter: Hashable, Identifiable {
    case today
    case upcoming
    case haveToDo
    case wantToDo
    case category(UUID)
    case completed
    case trash

    public var id: String {
        switch self {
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
    @State private var labelFilterID: UUID? = nil
    @State private var editingTask: TaskItem? = nil
    @State private var schedulingTask: TaskItem? = nil
    @State private var draggingTaskID: UUID? = nil
    @State private var composerOpen: Bool = false

    @State private var showingNewCategory: Bool = false
    @State private var editingCategory: HarborCategory? = nil
    @State private var colorPopoverCategoryID: UUID? = nil
    private let nowReference: Date?

    public init(store: HarborStore, initialFilter: TasksFilter = .haveToDo, nowReference: Date? = nil) {
        self.store = store
        self._selectedFilter = State(initialValue: initialFilter)
        self.nowReference = nowReference
    }

    private var currentNow: Date {
        nowReference ?? Date()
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
        .onChange(of: selectedFilter) { _, _ in
            composerOpen = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .harborDismissOverlay)) { _ in
            if composerOpen {
                withAnimation(.easeOut(duration: 0.12)) {
                    composerOpen = false
                }
            }
        }
        .sheet(item: $editingTask) { task in
            TaskEditorView(store: store, task: task)
        }
        .sheet(item: $schedulingTask) { task in
            ScheduleTaskSheet(store: store, task: task)
        }
        .sheet(isPresented: $showingNewCategory) {
            NewCategorySheet(store: store) { created in
                selectedFilter = .category(created.id)
            }
        }
        .sheet(item: $editingCategory) { category in
            NewCategorySheet(store: store, editing: category)
        }
    }

    private var filterSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                filterRow(.today, icon: "sun.max", count: todayCount)
                filterRow(.upcoming, icon: "calendar", count: upcomingCount)
                filterRow(.haveToDo, icon: "checkmark.circle", count: haveToDoCount)

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)

                filterRow(.wantToDo, icon: "sparkles", count: listCount(.wantToDo))

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)
            }
            .padding(.horizontal, 10)
            .padding(.top, 18)

            // Categories header with + button
            HStack {
                Text("CATEGORIES")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    showingNewCategory = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
                .help("New category")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 4)

            // Scrollable categories list
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(store.activeCategories) { category in
                        categoryFilterRow(category)
                    }

                    if store.activeCategories.isEmpty {
                        Button {
                            showingNewCategory = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .frame(width: 18)
                                Text("New category")
                                    .font(.system(size: 13, weight: .medium))
                                Spacer()
                            }
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
            }
            .frame(maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 3) {
                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)

                filterRow(.completed, icon: "clock.arrow.circlepath", count: nil)
                filterRow(.trash, icon: "trash", count: trashCount == 0 ? nil : trashCount)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 18)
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
        .harborCursor(.pointingHand)
    }

    private func categoryFilterRow(_ category: HarborCategory) -> some View {
        let filter = TasksFilter.category(category.id)
        let isSelected = selectedFilter == filter
        let count = store.tasks.filter { $0.isActive && $0.categoryID == category.id }.count
        return HStack(spacing: 6) {
            Button {
                colorPopoverCategoryID = category.id
            } label: {
                CategoryDot(colorHex: category.colorHex, size: 8.5)
                    .frame(width: 18, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .harborCursor(.pointingHand)
            .help("Change color")
            .popover(
                isPresented: Binding(
                    get: { colorPopoverCategoryID == category.id },
                    set: { if !$0 && colorPopoverCategoryID == category.id { colorPopoverCategoryID = nil } }
                ),
                arrowEdge: .trailing
            ) {
                CategoryColorPopover(
                    colorHex: Binding(
                        get: { store.categoriesByID[category.id]?.colorHex ?? category.colorHex },
                        set: { newHex in
                            var updated = store.categoriesByID[category.id] ?? category
                            updated.colorHex = newHex
                            store.updateCategory(updated)
                        }
                    )
                )
            }

            Button {
                selectedFilter = filter
            } label: {
                HStack(spacing: 6) {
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
                .frame(height: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .harborCursor(.pointingHand)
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
        .contextMenu {
            Button("Edit…") { editingCategory = category }
            Button("Change color…") { colorPopoverCategoryID = category.id }
            Button("Archive") {
                if selectedFilter == .category(category.id) { selectedFilter = .haveToDo }
                store.archiveCategory(id: category.id, archived: true)
            }
            Divider()
            Button("Delete", role: .destructive) {
                if selectedFilter == .category(category.id) { selectedFilter = .haveToDo }
                store.deleteCategory(id: category.id)
            }
        }
    }

    private var mainListPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Simple single-line page header (no search bar)
                HStack(spacing: 12) {
                    Text(selectedFilter.title(categoriesByID: store.categoriesByID))
                        .font(.system(size: 26, weight: .bold))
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

                    if selectedFilter == .trash && trashCount > 0 {
                        Button("Empty Trash", role: .destructive) {
                            store.emptyTrash()
                        }
                        .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    }
                }

                // Clean headerless task list panel with bottom "+ Add task" footer
                let items = filteredTasks
                VStack(alignment: .leading, spacing: 0) {
                    if selectedFilter == .completed {
                        completedHistoryContent
                    } else if items.isEmpty && !composerOpen {
                        HarborEmptyState(
                            systemImage: "checkmark.circle",
                            title: "No tasks here"
                        )
                        .frame(minHeight: 160)
                    } else {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, task in
                            TaskRowView(
                                task: task,
                                categoriesByID: store.categoriesByID,
                                labelsByID: store.labelsByID,
                                showListTag: showListTag,
                                hideTodayLabel: selectedFilter == .today,
                                hasLinkedEvent: linkedTaskIDs.contains(task.id),
                                nowReference: currentNow,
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
                                onSetScheduledDate: { newDate, newHasTime in
                                    var copy = task
                                    copy.scheduledDate = newDate
                                    copy.scheduledHasTime = newDate != nil ? newHasTime : false
                                    store.updateTask(copy)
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

                    // Bottom "+ Add task" button inside every active list
                    if selectedFilter != .completed && selectedFilter != .trash {
                        if !items.isEmpty || !composerOpen {
                            Rectangle()
                                .fill(HarborTheme.borderSubtle(colorScheme))
                                .frame(height: 1)
                        }

                        if composerOpen {
                            TaskQuickComposer(
                                store: store,
                                defaultListType: selectedFilter == .wantToDo ? .wantToDo : .haveToDo,
                                defaultCategoryID: composerDefaultCategoryID,
                                defaultScheduledDate: composerDefaultScheduledDate,
                                referenceDate: currentNow,
                                startsExpanded: true,
                                placeholder: "Task name (use @category or date)...",
                                onAdded: {
                                    // Keep composer open for rapid entry
                                },
                                onCancel: {
                                    withAnimation(.easeOut(duration: 0.12)) {
                                        composerOpen = false
                                    }
                                }
                            )
                            .padding(10)
                            .background(HarborTheme.panelHeaderBackground(colorScheme).opacity(0.55))
                        } else {
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    composerOpen = true
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    Text("Add task")
                                        .font(.system(size: 14.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                }
                                .padding(.horizontal, 16)
                                .frame(height: 46)
                                .background(HarborTheme.panelHeaderBackground(colorScheme).opacity(0.6))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .harborCursor(.pointingHand)
                        }
                    }
                }
                .background(HarborTheme.panelBackground(colorScheme))
                .clipShape(RoundedRectangle(cornerRadius: HarborTheme.panelRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
                        .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
                )
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .frame(maxWidth: 920, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private var composerDefaultCategoryID: UUID? {
        if case .category(let id) = selectedFilter { return id }
        return nil
    }

    private var composerDefaultScheduledDate: Date? {
        if selectedFilter == .today {
            return Calendar.current.startOfDay(for: currentNow)
        }
        return nil
    }

    @ViewBuilder
    private var completedHistoryContent: some View {
        let completedTasks = filteredTasks
        let records = store.completionRecords

        if completedTasks.isEmpty && records.isEmpty {
            HarborEmptyState(
                systemImage: "clock.arrow.circlepath",
                title: "No completed tasks"
            )
            .frame(minHeight: 160)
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
                    if idx < completedTasks.count - 1 {
                        Rectangle()
                            .fill(HarborTheme.borderSubtle(colorScheme))
                            .frame(height: 1)
                            .padding(.leading, 50)
                    }
                }

                if !records.isEmpty {
                    Rectangle()
                        .fill(HarborTheme.borderSubtle(colorScheme))
                        .frame(height: 1)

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
        case .haveToDo, .category, .completed, .trash: return true
        default: return false
        }
    }

    private var filteredTasks: [TaskItem] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: currentNow)

        return store.tasks.filter { task in
            let matchesFilter: Bool
            switch selectedFilter {
            case .haveToDo:
                // Have to Do shows all active default tasks regardless of category or date.
                matchesFilter = task.isActive && task.listType == .haveToDo
            case .today:
                // Today shows default (Have to Do) tasks dated for today (including overdue).
                guard task.isActive && task.listType == .haveToDo else { return false }
                let dueMatch = task.dueDate.map { cal.startOfDay(for: $0) <= todayStart } ?? false
                let schedMatch = task.scheduledDate.map { cal.startOfDay(for: $0) <= todayStart } ?? false
                matchesFilter = dueMatch || schedMatch
            case .upcoming:
                // Upcoming shows all dated default (Have to Do) tasks.
                guard task.isActive && task.listType == .haveToDo else { return false }
                matchesFilter = task.scheduledDate != nil || task.dueDate != nil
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

    private var haveToDoCount: Int { store.tasks.filter { $0.isActive && $0.listType == .haveToDo }.count }
    private var todayCount: Int {
        let todayStart = Calendar.current.startOfDay(for: currentNow)
        return store.tasks.filter { task in
            guard task.isActive && task.listType == .haveToDo else { return false }
            let dueMatch = task.dueDate.map { Calendar.current.startOfDay(for: $0) <= todayStart } ?? false
            let schedMatch = task.scheduledDate.map { Calendar.current.startOfDay(for: $0) <= todayStart } ?? false
            return dueMatch || schedMatch
        }.count
    }
    private var upcomingCount: Int {
        store.tasks.filter { $0.isActive && $0.listType == .haveToDo && ($0.scheduledDate != nil || $0.dueDate != nil) }.count
    }
    private func listCount(_ list: TaskListType) -> Int {
        store.tasks.filter { $0.isActive && $0.listType == list }.count
    }
    private var trashCount: Int { store.tasks.filter(\.isTrashed).count }
    private var linkedTaskIDs: Set<UUID> {
        Set(store.events.compactMap(\.linkedTaskID))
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
