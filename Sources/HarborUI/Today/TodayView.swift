import SwiftUI
import HarborCore

public struct TodayView: View {
    @Environment(\.colorScheme) private var colorScheme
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
    @State private var creatingEvent: CalendarEvent? = nil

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
            VStack(alignment: .leading, spacing: 14) {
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
                    upNextStrip(upNext)
                }

                GeometryReader { geo in
                    let isWide = geo.size.width >= 640
                    if isWide {
                        HStack(alignment: .top, spacing: 16) {
                            tasksPanel(snapshot: snapshot, now: now)
                                .frame(width: (geo.size.width - 16) * 0.59, alignment: .topLeading)

                            schedulePanel(snapshot: snapshot, now: now)
                                .frame(width: (geo.size.width - 16) * 0.41, alignment: .topLeading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 16) {
                            tasksPanel(snapshot: snapshot, now: now)
                            schedulePanel(snapshot: snapshot, now: now)
                        }
                    }
                }
                .frame(minHeight: 460)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: HarborTheme.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(HarborTheme.canvasBackground(colorScheme))
        .sheet(item: $editingTask) { task in
            TaskEditorView(store: store, task: task)
        }
        .sheet(item: $schedulingTask) { task in
            ScheduleTaskSheet(store: store, task: task, initialDate: nowReference ?? Date())
        }
        .sheet(item: $editingEvent) { event in
            EventEditorSheet(store: store, event: event, isNew: false)
        }
        .sheet(item: $creatingEvent) { event in
            EventEditorSheet(store: store, event: event, isNew: true)
        }
    }

    // MARK: - Header

    private func header(now: Date) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(HarborTheme.fullDayFormatter.string(from: now))
                .font(.system(size: 21, weight: .semibold))
                .tracking(-0.3)
                .foregroundStyle(.primary)

            Spacer()

            Button(action: onQuickAdd) {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Add")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .padding(.horizontal, 11)
                .frame(height: 28)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius))
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .keyboardShortcut("n", modifiers: [.command])
        }
        .padding(.bottom, 4)
    }

    // MARK: - Up Next Strip

    private func upNextStrip(_ upNext: UpNextInfo) -> some View {
        let event = upNext.occurrence.event
        let color = HarborTheme.categoryColor(for: event.categoryID, in: store.categoriesByID)

        return HarborStripPanel(accentColor: color) {
            HStack(spacing: 10) {
                Text(upNext.isOngoing ? "NOW" : "UP NEXT")
                    .font(.system(size: 10.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(upNext.isOngoing ? color : .secondary)

                Text(event.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let catID = event.categoryID, let category = store.categoriesByID[catID] {
                    Text(category.name)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(HarborTheme.timeFormatter.string(from: upNext.occurrence.startAt))
                    .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(.primary.opacity(0.85))

                if !upNext.isOngoing, let minutes = upNext.minutesUntilStart {
                    Text(formatCountdown(minutes))
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            editingEvent = event
        }
    }

    // MARK: - Tasks Panel

    private func tasksPanel(snapshot: TodaySnapshot, now: Date) -> some View {
        let totalCount = snapshot.overdueTasks.count + snapshot.todayTasks.count

        return HarborPanel(
            title: "Tasks",
            count: totalCount,
            trailing: {
                HarborPanelAction("All", systemImage: "chevron.right", action: onOpenTasks)
            }
        ) {
            VStack(alignment: .leading, spacing: 0) {
                if !snapshot.hasTasks {
                    HarborEmptyState(
                        systemImage: "checkmark.circle",
                        title: "No tasks for today"
                    )
                    .frame(minHeight: 168)
                } else {
                    if !snapshot.overdueTasks.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.circle")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(HarborTheme.overdueColor)
                            Text("Overdue")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(HarborTheme.overdueColor)
                            Text("\(snapshot.overdueTasks.count)")
                                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                                .foregroundStyle(HarborTheme.overdueColor.opacity(0.8))
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(HarborTheme.overdueColor.opacity(colorScheme == .dark ? 0.08 : 0.045))

                        Rectangle()
                            .fill(HarborTheme.borderSubtle(colorScheme))
                            .frame(height: 1)

                        ForEach(Array(snapshot.overdueTasks.enumerated()), id: \.element.id) { idx, task in
                            todayTaskRow(task, now: now)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 1)

                            if idx < snapshot.overdueTasks.count - 1 || !snapshot.todayTasks.isEmpty {
                                Rectangle()
                                    .fill(HarborTheme.borderSubtle(colorScheme))
                                    .frame(height: 1)
                                    .padding(.leading, 44)
                            }
                        }
                    }

                    ForEach(Array(snapshot.todayTasks.enumerated()), id: \.element.id) { idx, task in
                        todayTaskRow(task, now: now)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 1)

                        if idx < snapshot.todayTasks.count - 1 {
                            Rectangle()
                                .fill(HarborTheme.borderSubtle(colorScheme))
                                .frame(height: 1)
                                .padding(.leading, 44)
                        }
                    }
                }

                // Anchored inline task creation bar
                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Add task", text: $inlineTaskInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .onSubmit {
                            addTodayTask(now: now)
                        }
                    if !inlineTaskInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button("Add") {
                            addTodayTask(now: now)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(HarborTheme.panelHeaderBackground(colorScheme).opacity(0.65))
            }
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

    // MARK: - Schedule Panel

    private func schedulePanel(snapshot: TodaySnapshot, now: Date) -> some View {
        let allDayItems = snapshot.agenda.filter { $0.occurrence.event.isAllDay }
        let timedItems = snapshot.agenda.filter { !$0.occurrence.event.isAllDay }

        return HarborPanel(
            title: "Schedule",
            count: snapshot.agenda.count,
            trailing: {
                HarborPanelAction("Calendar", systemImage: "chevron.right", action: onOpenCalendar)
            }
        ) {
            if snapshot.agenda.isEmpty {
                HarborEmptyState(
                    systemImage: "calendar",
                    title: "No events today",
                    actionTitle: "New event",
                    action: { openNewEvent(now: now) }
                )
                .frame(minHeight: 205)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    if !allDayItems.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(allDayItems.enumerated()), id: \.element.id) { idx, item in
                                agendaRow(item)
                                if idx < allDayItems.count - 1 {
                                    Rectangle()
                                        .fill(HarborTheme.borderSubtle(colorScheme))
                                        .frame(height: 1)
                                }
                            }
                        }
                        .background(HarborTheme.controlSurface(colorScheme).opacity(0.6))

                        if !timedItems.isEmpty {
                            Rectangle()
                                .fill(HarborTheme.borderSubtle(colorScheme))
                                .frame(height: 1)
                        }
                    }

                    ForEach(Array(timedItems.enumerated()), id: \.element.id) { idx, item in
                        agendaRow(item)
                        if idx < timedItems.count - 1 {
                            Rectangle()
                                .fill(HarborTheme.borderSubtle(colorScheme))
                                .frame(height: 1)
                                .padding(.leading, 80)
                        }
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
        let isCurrent = item.state == .current && !event.isAllDay

        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .trailing, spacing: 1) {
                if event.isAllDay {
                    Text("All day")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text(HarborTheme.timeFormatter.string(from: occ.startAt))
                        .font(.system(size: 11.5, weight: isCurrent ? .semibold : .medium).monospacedDigit())
                        .foregroundStyle(isPast ? Color.secondary.opacity(0.65) : (isCurrent ? color : Color.primary))
                    Text(HarborTheme.timeFormatter.string(from: occ.endAt))
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(width: 58, alignment: .trailing)

            RoundedRectangle(cornerRadius: 1.5)
                .fill(isPast ? color.opacity(0.35) : color)
                .frame(width: 2.5, height: event.isAllDay ? 18 : 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.system(size: 12.5, weight: isCurrent || event.isAllDay ? .semibold : .regular))
                    .foregroundStyle(isPast ? .secondary : .primary)
                    .lineLimit(1)

                if let catID = event.categoryID, let cat = store.categoriesByID[catID], !event.isAllDay {
                    Text(cat.name)
                        .font(.system(size: 11))
                        .foregroundStyle(isPast ? Color.secondary.opacity(0.65) : Color.secondary)
                }
            }

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, event.isAllDay ? 8 : 9)
        .background(isCurrent ? color.opacity(colorScheme == .dark ? 0.11 : 0.065) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture {
            editingEvent = event
        }
    }

    // MARK: - Helpers

    private func openNewEvent(now: Date) {
        let cal = Calendar.current
        let nextHour = cal.date(byAdding: .hour, value: 1, to: now) ?? now
        let start = cal.date(bySettingHour: cal.component(.hour, from: nextHour), minute: 0, second: 0, of: nextHour) ?? nextHour
        creatingEvent = CalendarEvent(title: "", startAt: start, endAt: start.addingTimeInterval(3600))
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
