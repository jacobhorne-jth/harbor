import SwiftUI
import HarborCore

public struct TodayView: View {
    @Bindable public var store: HarborStore
    public let onQuickAdd: () -> Void
    public let onEditTimeBlock: (TimeBlock) -> Void
    public let onOpenCalendar: () -> Void
    public let onOpenTasks: () -> Void
    private let nowReference: Date?

    @State private var inlineTaskInput = ""
    @State private var editingTask: TaskItem? = nil
    @State private var schedulingTask: TaskItem? = nil
    @State private var editingEvent: CalendarEvent? = nil

    public init(
        store: HarborStore,
        nowReference: Date? = nil,
        onQuickAdd: @escaping () -> Void,
        onEditTimeBlock: @escaping (TimeBlock) -> Void,
        onOpenCalendar: @escaping () -> Void,
        onOpenTasks: @escaping () -> Void
    ) {
        self.store = store
        self.nowReference = nowReference
        self.onQuickAdd = onQuickAdd
        self.onEditTimeBlock = onEditTimeBlock
        self.onOpenCalendar = onOpenCalendar
        self.onOpenTasks = onOpenTasks
    }

    public var body: some View {
        let now = nowReference ?? Date()
        let snapshot = TodayPlanner.buildSnapshot(
            tasks: store.tasks,
            events: store.events,
            now: now
        )

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header(now: now)

                if let activeBlock = store.activeTimeBlock {
                    ActiveTimeBlockBar(
                        block: activeBlock,
                        categoriesByID: store.categoriesByID,
                        nowOverride: nowReference,
                        onStop: {
                            if let stopped = store.stopActiveTimeBlock(at: nowReference ?? Date()) {
                                onEditTimeBlock(stopped)
                            }
                        },
                        onEdit: {
                            onEditTimeBlock(activeBlock)
                        }
                    )
                }

                if let upNext = snapshot.upNext {
                    upNextSection(upNext)
                }

                GeometryReader { geo in
                    let isWide = geo.size.width >= 640
                    if isWide {
                        HStack(alignment: .top, spacing: 28) {
                            tasksColumn(snapshot: snapshot, now: now)
                                .frame(width: (geo.size.width - 28) * 0.60, alignment: .leading)

                            scheduleColumn(snapshot: snapshot)
                                .frame(width: (geo.size.width - 28) * 0.40, alignment: .leading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 28) {
                            tasksColumn(snapshot: snapshot, now: now)
                            scheduleColumn(snapshot: snapshot)
                        }
                    }
                }
                .frame(minHeight: 420)
            }
            .padding(28)
            .frame(maxWidth: 1080, alignment: .leading)
        }
        .sheet(item: $editingTask) { task in
            TaskEditorView(store: store, task: task)
        }
        .sheet(item: $schedulingTask) { task in
            ScheduleTaskSheet(store: store, task: task, initialDate: nowReference ?? Date())
        }
        .sheet(item: $editingEvent) { event in
            EventEditorSheet(store: store, event: event, isNew: false)
        }
    }

    private func header(now: Date) -> some View {
        HStack(alignment: .center) {
            Text(HarborTheme.fullDayFormatter.string(from: now))
                .font(.system(size: 24, weight: .semibold))

            Spacer()

            Button(action: onQuickAdd) {
                Label("Add", systemImage: "plus")
                    .font(.callout.weight(.medium))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
        }
    }

    private func upNextSection(_ upNext: UpNextInfo) -> some View {
        let event = upNext.occurrence.event
        let color = HarborTheme.categoryColor(for: event.categoryID, in: store.categoriesByID)

        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(color)
                .frame(width: 3, height: 22)

            Text(upNext.isOngoing ? "Now" : "Up Next")
                .font(.caption.weight(.semibold))
                .foregroundStyle(upNext.isOngoing ? color : .secondary)
                .textCase(.uppercase)

            Text(event.title)
                .font(.body.weight(.medium))
                .lineLimit(1)

            Spacer()

            Text(HarborTheme.timeFormatter.string(from: upNext.occurrence.startAt))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)

            if !upNext.isOngoing, let minutes = upNext.minutesUntilStart {
                Text(formatCountdown(minutes))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .onTapGesture {
            editingEvent = event
        }
    }

    private func tasksColumn(snapshot: TodaySnapshot, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Tasks")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("All") { onOpenTasks() }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Divider().opacity(0.6)

            if !snapshot.overdueTasks.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Overdue")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(HarborTheme.overdueColor)
                        .padding(.horizontal, 6)
                        .padding(.top, 4)
                        .padding(.bottom, 2)

                    ForEach(snapshot.overdueTasks) { task in
                        todayTaskRow(task, now: now)
                        Divider().opacity(0.35).padding(.leading, 38)
                    }
                }
                .padding(.bottom, 6)
            }

            if !snapshot.todayTasks.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(snapshot.todayTasks) { task in
                        todayTaskRow(task, now: now)
                        Divider().opacity(0.35).padding(.leading, 38)
                    }
                }
            } else if snapshot.overdueTasks.isEmpty {
                Text("Clear for today")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 16)
                    .padding(.horizontal, 6)
            }

            // Inline task creation
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                TextField("Add task", text: $inlineTaskInput)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .onSubmit {
                        addTodayTask(now: now)
                    }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .padding(.top, 4)
        }
    }

    private func todayTaskRow(_ task: TaskItem, now: Date) -> some View {
        let isScheduledEvent = store.events.contains { $0.linkedTaskID == task.id }
        return TaskRowView(
            task: task,
            categoriesByID: store.categoriesByID,
            labelsByID: store.labelsByID,
            isCompact: true,
            hasLinkedEvent: isScheduledEvent,
            nowReference: now,
            onToggleComplete: {
                store.toggleTaskCompletion(id: task.id, now: now)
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
            onDelete: {
                store.moveTaskToTrash(id: task.id, now: now)
            }
        )
    }

    private func scheduleColumn(snapshot: TodaySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Schedule")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Calendar") { onOpenCalendar() }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Divider().opacity(0.6)

            if snapshot.agenda.isEmpty {
                Text("No events today")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 16)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(snapshot.agenda) { item in
                        agendaRow(item)
                    }
                }
            }
        }
    }

    private func agendaRow(_ item: AgendaItem) -> some View {
        let occ = item.occurrence
        let event = occ.event
        let color = HarborTheme.categoryColor(for: event.categoryID, in: store.categoriesByID)
        let isPast = item.state == .past
        let isCurrent = item.state == .current

        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .trailing, spacing: 1) {
                if event.isAllDay {
                    Text("All day")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text(HarborTheme.timeFormatter.string(from: occ.startAt))
                        .font(.caption.monospacedDigit().weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(isPast ? Color.secondary.opacity(0.65) : (isCurrent ? color : Color.primary))
                    Text(HarborTheme.timeFormatter.string(from: occ.endAt))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(width: 58, alignment: .trailing)

            RoundedRectangle(cornerRadius: 1.5)
                .fill(isPast ? color.opacity(0.35) : color)
                .frame(width: 2.5, height: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.system(size: 13, weight: isCurrent ? .medium : .regular))
                    .foregroundStyle(isPast ? .secondary : .primary)
                    .lineLimit(1)

                if let catID = event.categoryID, let cat = store.categoriesByID[catID] {
                    Text(cat.name)
                        .font(.caption2)
                        .foregroundStyle(isPast ? Color.secondary.opacity(0.65) : Color.secondary)
                }
            }

            Spacer()
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 6)
        .background(
            isCurrent ? color.opacity(0.07) : Color.clear,
            in: RoundedRectangle(cornerRadius: 5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            editingEvent = event
        }
    }

    private func addTodayTask(now: Date) {
        let trimmed = inlineTaskInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.createTaskFromInput(
            trimmed,
            listType: .haveToDo,
            defaultScheduledDate: Calendar.current.startOfDay(for: now),
            referenceDate: now
        )
        inlineTaskInput = ""
    }

    private func formatCountdown(_ minutes: Int) -> String {
        if minutes < 60 {
            return "in \(minutes)m"
        }
        let hours = minutes / 60
        let rem = minutes % 60
        if rem == 0 {
            return "in \(hours)h"
        }
        return "in \(hours)h \(rem)m"
    }
}
