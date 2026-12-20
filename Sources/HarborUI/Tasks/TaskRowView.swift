import SwiftUI
import HarborCore

public struct TaskRowView: View {
    public let task: TaskItem
    public let categoriesByID: [UUID: HarborCategory]
    public let labelsByID: [UUID: HarborLabel]
    public var showListTag: Bool = false
    public var isCompact: Bool = false
    public var hasLinkedEvent: Bool = false
    public var nowReference: Date = Date()
    public let onToggleComplete: () -> Void
    public let onSelect: () -> Void
    public var onStartTimeBlock: (() -> Void)? = nil
    public var onScheduleOnCalendar: (() -> Void)? = nil
    public var onMoveToList: ((TaskListType) -> Void)? = nil
    public var onAssignCategory: ((UUID?) -> Void)? = nil
    public var onSetPriority: ((TaskPriority) -> Void)? = nil
    public var onRestore: (() -> Void)? = nil
    public var onDelete: (() -> Void)? = nil

    @State private var isHovered = false

    public init(
        task: TaskItem,
        categoriesByID: [UUID: HarborCategory],
        labelsByID: [UUID: HarborLabel] = [:],
        showListTag: Bool = false,
        isCompact: Bool = false,
        hasLinkedEvent: Bool = false,
        nowReference: Date = Date(),
        onToggleComplete: @escaping () -> Void,
        onSelect: @escaping () -> Void,
        onStartTimeBlock: (() -> Void)? = nil,
        onScheduleOnCalendar: (() -> Void)? = nil,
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
        self.hasLinkedEvent = hasLinkedEvent
        self.nowReference = nowReference
        self.onToggleComplete = onToggleComplete
        self.onSelect = onSelect
        self.onStartTimeBlock = onStartTimeBlock
        self.onScheduleOnCalendar = onScheduleOnCalendar
        self.onMoveToList = onMoveToList
        self.onAssignCategory = onAssignCategory
        self.onSetPriority = onSetPriority
        self.onRestore = onRestore
        self.onDelete = onDelete
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 10) {
            if !task.isTrashed {
                Button(action: onToggleComplete) {
                    ZStack {
                        Circle()
                            .strokeBorder(checkboxBorderColor, lineWidth: task.priority == .none ? 1.4 : 1.8)
                            .frame(width: 16, height: 16)
                        if task.isCompleted {
                            Circle()
                                .fill(Color.accentColor)
                                .frame(width: 16, height: 16)
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(task.title)
                        .font(.system(size: isCompact ? 13 : 13.5))
                        .foregroundStyle(task.isCompleted || task.isTrashed ? .secondary : .primary)
                        .strikethrough(task.isCompleted)
                        .lineLimit(1)

                    if task.recurrence != nil {
                        Image(systemName: "repeat")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }

                    if !task.subtasks.isEmpty {
                        let done = task.subtasks.filter(\.isCompleted).count
                        Text("\(done)/\(task.subtasks.count)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    if hasLinkedEvent {
                        Image(systemName: "calendar.circle")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.accentColor.opacity(0.8))
                            .help("Scheduled on calendar")
                    }
                }

                if hasMetadataRow {
                    HStack(spacing: 10) {
                        if let scheduled = task.scheduledDate {
                            let isPast = !task.isCompleted && Calendar.current.startOfDay(for: scheduled) < Calendar.current.startOfDay(for: nowReference)
                            HStack(spacing: 3) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 10))
                                Text(HarborTheme.shortDateLabel(scheduled, hasTime: task.scheduledHasTime, reference: nowReference))
                                    .font(.caption2)
                            }
                            .foregroundStyle(isPast ? HarborTheme.overdueColor : .secondary)
                        }

                        if let due = task.dueDate {
                            let isOverdue = !task.isCompleted && Calendar.current.startOfDay(for: due) < Calendar.current.startOfDay(for: nowReference)
                            HStack(spacing: 3) {
                                Image(systemName: "flag")
                                    .font(.system(size: 10))
                                Text(HarborTheme.shortDateLabel(due, hasTime: task.dueHasTime, reference: nowReference))
                                    .font(.caption2)
                            }
                            .foregroundStyle(isOverdue ? HarborTheme.overdueColor : HarborTheme.warningColor)
                        }

                        if let catID = task.categoryID, let category = categoriesByID[catID] {
                            CategoryDotLabel(category: category, font: .caption2)
                        }

                        if showListTag && task.listType == .wantToDo {
                            Text("Want to Do")
                                .font(.caption2)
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
                HStack(spacing: 2) {
                    if let onRestore {
                        Button(action: onRestore) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                        .help("Restore")
                    }
                    if let onStartTimeBlock, task.isActive {
                        Button(action: onStartTimeBlock) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                        .help("Start time block")
                    }
                    if let onScheduleOnCalendar, task.isActive {
                        Button(action: onScheduleOnCalendar) {
                            Image(systemName: "calendar.badge.plus")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                        .help("Schedule on calendar")
                    }
                    if let onDelete {
                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                        .help(task.isTrashed ? "Delete permanently" : "Move to Trash")
                    }
                }
            }
        }
        .padding(.vertical, isCompact ? 6 : 7)
        .padding(.horizontal, 6)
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
        task.scheduledDate != nil
            || task.dueDate != nil
            || task.categoryID != nil
            || (showListTag && task.listType == .wantToDo)
            || (!isCompact && !task.labelIDs.isEmpty)
    }

    private var checkboxBorderColor: Color {
        if task.isCompleted { return .accentColor }
        switch task.priority {
        case .high: return HarborTheme.overdueColor
        case .medium: return HarborTheme.warningColor
        case .low: return Color.accentColor
        case .none: return Color.secondary.opacity(0.55)
        }
    }
}
