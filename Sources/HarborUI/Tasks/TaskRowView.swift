import SwiftUI
import HarborCore

public struct TaskRowView: View {
    public let task: TaskItem
    public let categoriesByID: [UUID: HarborCategory]
    public let labelsByID: [UUID: HarborLabel]
    public var showListTag: Bool = false
    public var isCompact: Bool = false
    public var hideTodayLabel: Bool = false
    public var hasLinkedEvent: Bool = false
    public var nowReference: Date = Date()
    public let onToggleComplete: () -> Void
    public let onSelect: () -> Void
    public var onStartTimeBlock: (() -> Void)? = nil
    public var onScheduleOnCalendar: (() -> Void)? = nil
    public var onSetScheduledDate: ((Date?, Bool) -> Void)? = nil
    public var onMoveToList: ((TaskListType) -> Void)? = nil
    public var onAssignCategory: ((UUID?) -> Void)? = nil
    public var onSetPriority: ((TaskPriority) -> Void)? = nil
    public var onRestore: (() -> Void)? = nil
    public var onDelete: (() -> Void)? = nil

    @State private var isHovered = false
    @State private var showingDatePopover = false
    @State private var showingCategoryPopover = false

    public init(
        task: TaskItem,
        categoriesByID: [UUID: HarborCategory],
        labelsByID: [UUID: HarborLabel] = [:],
        showListTag: Bool = false,
        isCompact: Bool = false,
        hideTodayLabel: Bool = false,
        hasLinkedEvent: Bool = false,
        nowReference: Date = Date(),
        onToggleComplete: @escaping () -> Void,
        onSelect: @escaping () -> Void,
        onStartTimeBlock: (() -> Void)? = nil,
        onScheduleOnCalendar: (() -> Void)? = nil,
        onSetScheduledDate: ((Date?, Bool) -> Void)? = nil,
        onMoveToList: ((TaskListType) -> Void)? = nil,
        onAssignCategory: ((UUID?) -> Void)? = nil,
        onSetPriority: ((TaskPriority) -> Void)? = nil,
        onRestore: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil
    ) {
        self.task = task
        self.categoriesByID = categoriesByID
        self.labelsByID = labelsByID
        self.showListTag = showListTag
        self.isCompact = isCompact
        self.hideTodayLabel = hideTodayLabel
        self.hasLinkedEvent = hasLinkedEvent
        self.nowReference = nowReference
        self.onToggleComplete = onToggleComplete
        self.onSelect = onSelect
        self.onStartTimeBlock = onStartTimeBlock
        self.onScheduleOnCalendar = onScheduleOnCalendar
        self.onSetScheduledDate = onSetScheduledDate
        self.onMoveToList = onMoveToList
        self.onAssignCategory = onAssignCategory
        self.onSetPriority = onSetPriority
        self.onRestore = onRestore
        self.onDelete = onDelete
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if !task.isTrashed {
                Button(action: onToggleComplete) {
                    ZStack {
                        Circle()
                            .strokeBorder(checkboxBorderColor, lineWidth: task.priority == .none ? 1.5 : 2)
                            .frame(width: 20, height: 20)
                        if task.isCompleted {
                            Circle()
                                .fill(Color.primary)
                                .frame(width: 20, height: 20)
                            Image(systemName: "checkmark")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(nsColor: .windowBackgroundColor))
                        }
                    }
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(task.title)
                        .font(.system(size: isCompact ? 14.5 : 15, weight: .medium))
                        .foregroundStyle(task.isCompleted || task.isTrashed ? .secondary : .primary)
                        .strikethrough(task.isCompleted)
                        .lineLimit(1)

                    if task.recurrence != nil {
                        Image(systemName: "repeat")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    if !task.subtasks.isEmpty {
                        let done = task.subtasks.filter(\.isCompleted).count
                        Text("\(done)/\(task.subtasks.count)")
                            .font(.system(size: 12, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    if hasLinkedEvent {
                        Image(systemName: "calendar.circle")
                            .font(.system(size: 13))
                            .foregroundStyle(HarborTheme.subtleAccent)
                            .help("Scheduled on calendar")
                    }
                }

                if hasMetadataRow {
                    HStack(spacing: 12) {
                        if let scheduled = task.scheduledDate, let text = scheduledDisplayText(scheduled) {
                            let isPast = !task.isCompleted && Calendar.current.startOfDay(for: scheduled) < Calendar.current.startOfDay(for: nowReference)
                            if let onSetScheduledDate {
                                Button {
                                    showingDatePopover = true
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "calendar")
                                            .font(.system(size: 11))
                                        Text(text)
                                            .font(.system(size: 12.5))
                                    }
                                    .foregroundStyle(isPast ? HarborTheme.overdueColor : .secondary)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .harborCursor(.pointingHand)
                                .popover(isPresented: $showingDatePopover, arrowEdge: .bottom) {
                                    TaskDatePopover(
                                        date: Binding(
                                            get: { task.scheduledDate },
                                            set: { newDate in onSetScheduledDate(newDate, task.scheduledHasTime) }
                                        ),
                                        hasTime: Binding(
                                            get: { task.scheduledHasTime },
                                            set: { newHasTime in onSetScheduledDate(task.scheduledDate, newHasTime) }
                                        ),
                                        referenceDate: nowReference,
                                        onSelect: { showingDatePopover = false }
                                    )
                                }
                            } else {
                                HStack(spacing: 4) {
                                    Image(systemName: "calendar")
                                        .font(.system(size: 11))
                                    Text(text)
                                        .font(.system(size: 12.5))
                                }
                                .foregroundStyle(isPast ? HarborTheme.overdueColor : .secondary)
                            }
                        }

                        if let due = task.dueDate {
                            let isOverdue = !task.isCompleted && Calendar.current.startOfDay(for: due) < Calendar.current.startOfDay(for: nowReference)
                            HStack(spacing: 4) {
                                Image(systemName: "flag")
                                    .font(.system(size: 11))
                                Text(dueDisplayText(due))
                                    .font(.system(size: 12.5))
                            }
                            .foregroundStyle(isOverdue ? HarborTheme.overdueColor : HarborTheme.warningColor)
                        }

                        if let catID = task.categoryID, let category = categoriesByID[catID] {
                            if let onAssignCategory {
                                Button {
                                    showingCategoryPopover = true
                                } label: {
                                    CategoryDotLabel(category: category, font: .system(size: 12.5))
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .harborCursor(.pointingHand)
                                .popover(isPresented: $showingCategoryPopover, arrowEdge: .bottom) {
                                    inlineCategoryPopover(currentID: task.categoryID, onAssign: onAssignCategory)
                                }
                            } else {
                                CategoryDotLabel(category: category, font: .system(size: 12.5))
                            }
                        }

                        if showListTag && task.listType == .wantToDo {
                            Text("Want to Do")
                                .font(.system(size: 12))
                                .foregroundStyle(.tertiary)
                        }

                        if !isCompact {
                            ForEach(task.labelIDs.compactMap { labelsByID[$0] }.prefix(3)) { label in
                                LabelChip(label: label)
                            }
                        }
                    }
                }
            }

            Spacer(minLength: 8)

            if isHovered {
                HStack(spacing: 4) {
                    if let onRestore {
                        Button(action: onRestore) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                        .help("Restore")
                    }
                    if let onStartTimeBlock, task.isActive {
                        Button(action: onStartTimeBlock) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                        .help("Start time block")
                    }
                    if let onSetScheduledDate, task.isActive {
                        Button {
                            showingDatePopover = true
                        } label: {
                            Image(systemName: "calendar")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)
                        .help("Set date")
                        .popover(isPresented: $showingDatePopover, arrowEdge: .bottom) {
                            TaskDatePopover(
                                date: Binding(
                                    get: { task.scheduledDate },
                                    set: { newDate in onSetScheduledDate(newDate, task.scheduledHasTime) }
                                ),
                                hasTime: Binding(
                                    get: { task.scheduledHasTime },
                                    set: { newHasTime in onSetScheduledDate(task.scheduledDate, newHasTime) }
                                ),
                                referenceDate: nowReference,
                                onSelect: { showingDatePopover = false }
                            )
                        }
                    }
                    if let onAssignCategory, !categoriesByID.isEmpty, task.isActive, task.categoryID == nil {
                        Button {
                            showingCategoryPopover = true
                        } label: {
                            Image(systemName: "folder")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)
                        .help("Set category")
                        .popover(isPresented: $showingCategoryPopover, arrowEdge: .bottom) {
                            inlineCategoryPopover(currentID: task.categoryID, onAssign: onAssignCategory)
                        }
                    }
                    if let onScheduleOnCalendar, task.isActive {
                        Button(action: onScheduleOnCalendar) {
                            Image(systemName: "calendar.badge.plus")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                        .help("Schedule on calendar")
                    }
                    if let onDelete {
                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                        .help(task.isTrashed ? "Delete permanently" : "Move to Trash")
                    }
                }
            }
        }
        .padding(.vertical, isCompact ? 9 : 11)
        .padding(.horizontal, 8)
        .background(
            isHovered ? Color.primary.opacity(0.035) : Color.clear,
            in: RoundedRectangle(cornerRadius: 6)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover { hovering in
            isHovered = hovering
        }
        .contextMenu {
            if !task.isTrashed {
                Button(task.isCompleted ? "Mark Incomplete" : "Complete", action: onToggleComplete)
                Button("Edit", action: onSelect)

                if let onStartTimeBlock, task.isActive {
                    Button("Start Time Block", action: onStartTimeBlock)
                }
                if let onSetScheduledDate, task.isActive {
                    Menu("Date") {
                        ForEach(TaskDatePopover.quickPresets(from: nowReference), id: \.id) { preset in
                            Button(preset.title) {
                                onSetScheduledDate(preset.date, false)
                            }
                        }
                        if task.scheduledDate != nil {
                            Divider()
                            Button("No date") {
                                onSetScheduledDate(nil, false)
                            }
                        }
                    }
                }
                if let onScheduleOnCalendar, task.isActive {
                    Button("Schedule on Calendar", action: onScheduleOnCalendar)
                }

                if let onMoveToList, task.isActive {
                    let target: TaskListType = task.listType == .haveToDo ? .wantToDo : .haveToDo
                    Button("Move to \(target.displayName)") {
                        onMoveToList(target)
                    }
                }

                if let onAssignCategory, !categoriesByID.isEmpty, task.isActive {
                    Menu("Category") {
                        Button("None") { onAssignCategory(nil) }
                        Divider()
                        ForEach(
                            categoriesByID.values
                                .filter { !$0.isArchived }
                                .sorted { $0.sortOrder < $1.sortOrder }
                        ) { cat in
                            Button(cat.name) { onAssignCategory(cat.id) }
                        }
                    }
                }

                if let onSetPriority, task.isActive {
                    Menu("Priority") {
                        ForEach(TaskPriority.allCases) { p in
                            Button(p.displayName) { onSetPriority(p) }
                        }
                    }
                }

                Divider()
            } else if let onRestore {
                Button("Restore", action: onRestore)
            }

            if let onDelete {
                Button(task.isTrashed ? "Delete Permanently" : "Move to Trash", role: .destructive, action: onDelete)
            }
        }
    }

    private var hasMetadataRow: Bool {
        let hasVisibleScheduled = task.scheduledDate.flatMap { scheduledDisplayText($0) } != nil
        return hasVisibleScheduled
            || task.dueDate != nil
            || task.categoryID != nil
            || (showListTag && task.listType == .wantToDo)
            || (!isCompact && !task.labelIDs.isEmpty)
    }

    private func scheduledDisplayText(_ date: Date) -> String? {
        if hideTodayLabel && Calendar.current.isDate(date, inSameDayAs: nowReference) {
            return task.scheduledHasTime ? HarborTheme.timeFormatter.string(from: date) : nil
        }
        return HarborTheme.shortDateLabel(date, hasTime: task.scheduledHasTime, reference: nowReference)
    }

    private func dueDisplayText(_ date: Date) -> String {
        if hideTodayLabel && Calendar.current.isDate(date, inSameDayAs: nowReference) {
            return task.dueHasTime ? HarborTheme.timeFormatter.string(from: date) : "Due"
        }
        return HarborTheme.shortDateLabel(date, hasTime: task.dueHasTime, reference: nowReference)
    }

    private func inlineCategoryPopover(currentID: UUID?, onAssign: @escaping (UUID?) -> Void) -> some View {
        let sorted = categoriesByID.values
            .filter { !$0.isArchived }
            .sorted { $0.sortOrder < $1.sortOrder }

        return VStack(alignment: .leading, spacing: 2) {
            Button {
                onAssign(nil)
                showingCategoryPopover = false
            } label: {
                HStack(spacing: 9) {
                    Circle()
                        .strokeBorder(Color.secondary.opacity(0.6), lineWidth: 1.25)
                        .frame(width: 10, height: 10)
                    Text("No category")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    if currentID == nil {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .harborCursor(.pointingHand)

            if !sorted.isEmpty {
                Divider().opacity(0.5).padding(.vertical, 2)
                ForEach(sorted) { cat in
                    let isSelected = currentID == cat.id
                    Button {
                        onAssign(cat.id)
                        showingCategoryPopover = false
                    } label: {
                        HStack(spacing: 9) {
                            Circle()
                                .fill(Color(harborHex: cat.colorHex))
                                .frame(width: 10, height: 10)
                            Text(cat.name)
                                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Color(harborHex: cat.colorHex))
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            isSelected ? Color(harborHex: cat.colorHex).opacity(0.14) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .harborCursor(.pointingHand)
                }
            }
        }
        .padding(6)
        .frame(minWidth: 180, maxWidth: 230)
    }

    private var checkboxBorderColor: Color {
        if task.isCompleted { return Color.primary }
        switch task.priority {
        case .high: return HarborTheme.overdueColor
        case .medium: return HarborTheme.warningColor
        case .low: return HarborTheme.subtleAccent
        case .none: return Color.secondary.opacity(0.55)
        }
    }
}
