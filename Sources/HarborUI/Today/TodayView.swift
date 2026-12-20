import SwiftUI
import HarborCore

public struct TodayView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public let onQuickAdd: () -> Void
    public let onEditTimeBlock: (TimeBlock) -> Void
    public let onOpenCalendar: () -> Void
    public let onOpenTasks: () -> Void
    public let onOpenHabits: () -> Void
    private let nowReference: Date?

    @State private var inlineComposerOpen = false
    @State private var editingTask: TaskItem? = nil
    @State private var schedulingTask: TaskItem? = nil
    @State private var inspectingEventID: UUID? = nil
    @State private var editingEvent: CalendarEvent? = nil
    @State private var creatingEvent: CalendarEvent? = nil

    public init(
        store: HarborStore,
        nowReference: Date? = nil,
        onQuickAdd: @escaping () -> Void,
        onEditTimeBlock: @escaping (TimeBlock) -> Void,
        onOpenCalendar: @escaping () -> Void,
        onOpenTasks: @escaping () -> Void,
        onOpenHabits: @escaping () -> Void = {}
    ) {
        self.store = store
        self.nowReference = nowReference
        self.onQuickAdd = onQuickAdd
        self.onEditTimeBlock = onEditTimeBlock
        self.onOpenCalendar = onOpenCalendar
        self.onOpenTasks = onOpenTasks
        self.onOpenHabits = onOpenHabits
    }

    public var body: some View {
        let now = nowReference ?? Date()
        let snapshot = TodayPlanner.buildSnapshot(
            tasks: store.tasks,
            events: store.events,
            now: now
        )

        GeometryReader { outerGeo in
            let isWide = outerGeo.size.width >= 760
            if isWide {
                VStack(alignment: .leading, spacing: 18) {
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

                    GeometryReader { panelsGeo in
                        let colWidth = panelsGeo.size.width
                        let totalHeight = max(320, panelsGeo.size.height)
                        let hasHabits = !store.activeHabits.isEmpty
                        let panelGap: CGFloat = 18
                        let scheduleHeight = hasHabits ? (totalHeight - panelGap) * 0.52 : totalHeight
                        let habitsHeight = (totalHeight - panelGap) - scheduleHeight

                        HStack(alignment: .top, spacing: 20) {
                            tasksPanel(snapshot: snapshot, now: now, scrollsInternally: true)
                                .frame(width: (colWidth - 20) * 0.58, height: totalHeight, alignment: .topLeading)

                            VStack(alignment: .leading, spacing: panelGap) {
                                schedulePanel(snapshot: snapshot, now: now, scrollsInternally: true)
                                    .frame(height: scheduleHeight, alignment: .topLeading)

                                if hasHabits {
                                    habitsPanel(now: now, scrollsInternally: true)
                                        .frame(height: habitsHeight, alignment: .topLeading)
                                }
                            }
                            .frame(width: (colWidth - 20) * 0.42, height: totalHeight, alignment: .topLeading)
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
                .padding(.horizontal, 32)
                .padding(.top, 28)
                .padding(.bottom, 24)
                .frame(maxWidth: HarborTheme.contentMaxWidth, maxHeight: .infinity, alignment: .topLeading)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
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

                        VStack(alignment: .leading, spacing: 20) {
                            tasksPanel(snapshot: snapshot, now: now, scrollsInternally: false)
                            schedulePanel(snapshot: snapshot, now: now, scrollsInternally: false)
                            if !store.activeHabits.isEmpty {
                                habitsPanel(now: now, scrollsInternally: false)
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }
        }
        .background(HarborTheme.canvasBackground(colorScheme))
        .sheet(item: $editingTask) { task in
            TaskEditorView(store: store, task: task)
        }
        .sheet(item: $schedulingTask) { task in
            ScheduleTaskSheet(store: store, task: task, initialDate: nowReference ?? Date())
        }
        .overlay {
            if let eventID = inspectingEventID {
                ZStack {
                    Color.black.opacity(colorScheme == .dark ? 0.28 : 0.14)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.12)) {
                                inspectingEventID = nil
                            }
                        }

                    EventQuickCard(
                        store: store,
                        eventID: eventID,
                        onEdit: { event in
                            inspectingEventID = nil
                            editingEvent = event
                        },
                        onClose: {
                            withAnimation(.easeOut(duration: 0.12)) {
                                inspectingEventID = nil
                            }
                        }
                    )
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                }
            }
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
        HStack(alignment: .center, spacing: 14) {
            Text(HarborTheme.fullDayFormatter.string(from: now))
                .font(.system(size: 27, weight: .bold))
                .tracking(-0.5)
                .foregroundStyle(.primary)

            Spacer()

            Button(action: onQuickAdd) {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("Add")
                }
            }
            .buttonStyle(HarborPrimaryButtonStyle())
        }
        .padding(.bottom, 2)
    }

    // MARK: - Up Next Strip

    private func upNextStrip(_ upNext: UpNextInfo) -> some View {
        let event = upNext.occurrence.event
        let color = HarborTheme.eventCategoryColor(for: event.categoryID, in: store.categoriesByID)

        return HarborStripPanel(accentColor: color) {
            HStack(spacing: 12) {
                Text(upNext.isOngoing ? "NOW" : "UP NEXT")
                    .font(.system(size: 11.5, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(upNext.isOngoing ? color : .secondary)

                Text(event.title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let catID = event.categoryID, let category = store.categoriesByID[catID] {
                    Text(category.name)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 10)

                Text(HarborTheme.timeFormatter.string(from: upNext.occurrence.startAt))
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.primary.opacity(0.88))

                if !upNext.isOngoing, let minutes = upNext.minutesUntilStart {
                    Text(formatCountdown(minutes))
                        .font(.system(size: 13).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.14)) {
                inspectingEventID = event.id
            }
        }
    }

    // MARK: - Tasks Panel

    private func tasksPanel(snapshot: TodaySnapshot, now: Date, scrollsInternally: Bool) -> some View {
        let totalCount = snapshot.overdueTasks.count + snapshot.todayTasks.count

        return HarborPanel(
            title: "Tasks",
            count: totalCount,
            fillsHeight: scrollsInternally,
            trailing: {
                HarborPanelAction("All", systemImage: "chevron.right", action: onOpenTasks)
            }
        ) {
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    if !snapshot.hasTasks {
                        HarborEmptyState(
                            systemImage: "checkmark.circle",
                            title: "No tasks for today"
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .frame(minHeight: scrollsInternally ? 0 : 180)
                    } else if scrollsInternally {
                        ScrollView(showsIndicators: true) {
                            taskRowsContent(snapshot: snapshot, now: now)
                                .frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    } else {
                        taskRowsContent(snapshot: snapshot, now: now)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: scrollsInternally ? .infinity : nil, alignment: .topLeading)

                // Anchored inline task creation bar (expands into Todoist-style composer on click)
                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                if inlineComposerOpen {
                    TaskQuickComposer(
                        store: store,
                        defaultListType: .haveToDo,
                        defaultScheduledDate: Calendar.current.startOfDay(for: now),
                        referenceDate: now,
                        startsExpanded: true,
                        placeholder: "Task name...",
                        onAdded: { inlineComposerOpen = false },
                        onCancel: {
                            withAnimation(.easeOut(duration: 0.12)) {
                                inlineComposerOpen = false
                            }
                        }
                    )
                    .padding(10)
                    .background(HarborTheme.panelHeaderBackground(colorScheme).opacity(0.6))
                } else {
                    Button {
                        withAnimation(.easeOut(duration: 0.14)) {
                            inlineComposerOpen = true
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text("Add a task...")
                                .font(.system(size: 14.5))
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 18)
                        .frame(height: 48)
                        .background(HarborTheme.panelHeaderBackground(colorScheme).opacity(0.7))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .harborCursor(.pointingHand)
                }
            }
        }
    }

    @ViewBuilder
    private func taskRowsContent(snapshot: TodaySnapshot, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !snapshot.overdueTasks.isEmpty {
                HStack(spacing: 7) {
                    Image(systemName: "exclamationmark.circle")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(HarborTheme.overdueColor)
                    Text("Overdue")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(HarborTheme.overdueColor)
                    Text("\(snapshot.overdueTasks.count)")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(HarborTheme.overdueColor.opacity(0.85))
                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(HarborTheme.overdueColor.opacity(colorScheme == .dark ? 0.10 : 0.055))

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                ForEach(Array(snapshot.overdueTasks.enumerated()), id: \.element.id) { idx, task in
                    todayTaskRow(task, now: now)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 2)

                    if idx < snapshot.overdueTasks.count - 1 || !snapshot.todayTasks.isEmpty {
                        Rectangle()
                            .fill(HarborTheme.borderSubtle(colorScheme))
                            .frame(height: 1)
                            .padding(.leading, 50)
                    }
                }
            }

            ForEach(Array(snapshot.todayTasks.enumerated()), id: \.element.id) { idx, task in
                todayTaskRow(task, now: now)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 2)

                if idx < snapshot.todayTasks.count - 1 {
                    Rectangle()
                        .fill(HarborTheme.borderSubtle(colorScheme))
                        .frame(height: 1)
                        .padding(.leading, 50)
                }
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
            hideTodayLabel: true,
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

    private func schedulePanel(snapshot: TodaySnapshot, now: Date, scrollsInternally: Bool) -> some View {
        let allDayItems = snapshot.agenda.filter { $0.occurrence.event.isAllDay }
        let timedItems = snapshot.agenda.filter { !$0.occurrence.event.isAllDay }

        return HarborPanel(
            title: "Schedule",
            count: snapshot.agenda.count,
            fillsHeight: scrollsInternally,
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
                .frame(maxWidth: .infinity, maxHeight: scrollsInternally ? .infinity : nil)
                .frame(minHeight: scrollsInternally ? 0 : 180)
            } else if scrollsInternally {
                ScrollView(showsIndicators: true) {
                    agendaRowsContent(allDayItems: allDayItems, timedItems: timedItems)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                agendaRowsContent(allDayItems: allDayItems, timedItems: timedItems)
            }
        }
    }

    private func agendaRowsContent(allDayItems: [AgendaItem], timedItems: [AgendaItem]) -> some View {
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
                .background(HarborTheme.controlSurface(colorScheme).opacity(0.65))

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
                        .padding(.leading, 94)
                }
            }
        }
    }

    private func agendaRow(_ item: AgendaItem) -> some View {
        let occ = item.occurrence
        let event = occ.event
        let color = HarborTheme.eventCategoryColor(for: event.categoryID, in: store.categoriesByID)
        let isPast = item.state == .past
        let isCurrent = item.state == .current && !event.isAllDay

        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                if event.isAllDay {
                    Text("All day")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text(HarborTheme.timeFormatter.string(from: occ.startAt))
                        .font(.system(size: 13, weight: isCurrent ? .semibold : .medium).monospacedDigit())
                        .foregroundStyle(isPast ? Color.secondary.opacity(0.65) : (isCurrent ? color : Color.primary))
                    Text(HarborTheme.timeFormatter.string(from: occ.endAt))
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(width: 68, alignment: .trailing)

            RoundedRectangle(cornerRadius: 1.5)
                .fill(isPast ? color.opacity(0.35) : color)
                .frame(width: 3, height: event.isAllDay ? 22 : 34)

            VStack(alignment: .leading, spacing: 3) {
                Text(event.title)
                    .font(.system(size: 14.5, weight: isCurrent || event.isAllDay ? .semibold : .medium))
                    .foregroundStyle(isPast ? .secondary : .primary)
                    .lineLimit(1)

                if let catID = event.categoryID, let cat = store.categoriesByID[catID], !event.isAllDay {
                    Text(cat.name)
                        .font(.system(size: 12.5))
                        .foregroundStyle(isPast ? Color.secondary.opacity(0.65) : Color.secondary)
                }
            }

            Spacer(minLength: 6)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, event.isAllDay ? 10 : 12)
        .background(isCurrent ? color.opacity(colorScheme == .dark ? 0.12 : 0.07) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.14)) {
                inspectingEventID = event.id
            }
        }
    }

    // MARK: - Habits Panel (Compact Today Check-In)

    private func habitsPanel(now: Date, scrollsInternally: Bool) -> some View {
        let cal = Calendar.current
        let remaining = store.activeHabits.filter { habit in
            let entries = store.habitEntries(for: habit.id)
            let entryMap = HabitAnalytics.entryMap(for: habit.id, in: entries)
            let todayStatus = HabitAnalytics.status(for: habit, on: now, entriesByDay: entryMap, now: now, calendar: cal)
            return todayStatus == .pending || todayStatus == .partial || todayStatus == .missed
        }

        return HarborPanel(
            title: "Habits",
            count: remaining.count,
            fillsHeight: scrollsInternally,
            trailing: {
                HarborPanelAction("All", systemImage: "chevron.right", action: onOpenHabits)
            }
        ) {
            if remaining.isEmpty {
                HarborEmptyState(
                    systemImage: "checkmark.circle",
                    title: "All done for today"
                )
                .frame(maxWidth: .infinity, maxHeight: scrollsInternally ? .infinity : nil)
                .frame(minHeight: scrollsInternally ? 0 : 120)
            } else if scrollsInternally {
                ScrollView(showsIndicators: true) {
                    compactHabitRows(remaining, now: now)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                compactHabitRows(remaining, now: now)
            }
        }
    }

    private func compactHabitRows(_ habits: [Habit], now: Date) -> some View {
        let cal = Calendar.current
        let recent = HabitAnalytics.recentDays(count: 5, endingAt: now, calendar: cal)

        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(habits.enumerated()), id: \.element.id) { idx, habit in
                let entries = store.habitEntries(for: habit.id)
                let entryMap = HabitAnalytics.entryMap(for: habit.id, in: entries)
                let todayKey = HabitAnalytics.dayKey(for: now, calendar: cal)
                let todayVal = entryMap[todayKey]?.value ?? 0
                let todayStatus = HabitAnalytics.status(for: habit, on: now, entriesByDay: entryMap, now: now, calendar: cal)
                let streak = HabitAnalytics.currentStreak(for: habit, entries: entries, now: now, weekStartsOn: store.settings.weekStartsOn, calendar: cal)
                let streakColor = HabitStatusStyle.streakColor(for: streak)

                HStack(spacing: 10) {
                    CategoryDot(colorHex: habit.categoryID.flatMap { store.categoriesByID[$0]?.colorHex }, size: 8)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(habit.name)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if habit.kind == .frequency {
                            let wk = HabitAnalytics.weeklyProgress(for: habit, containing: now, entries: entries, weekStartsOn: store.settings.weekStartsOn, calendar: cal)
                            Text("\(wk.done)/\(wk.target) wk")
                                .font(.system(size: 11).monospacedDigit())
                                .foregroundStyle(.secondary)
                        } else if habit.kind.usesIncrementalValue && todayStatus == .partial {
                            Text("\(HabitDaySquare.formatNumber(todayVal))/\(HabitDaySquare.formatNumber(habit.targetValue))")
                                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                .foregroundStyle(HabitStatusStyle.partialYellow)
                        }
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 4) {
                        ForEach(recent, id: \.self) { day in
                            let key = HabitAnalytics.dayKey(for: day, calendar: cal)
                            let val = entryMap[key]?.value ?? 0
                            let st = HabitAnalytics.status(for: habit, on: day, entriesByDay: entryMap, now: now, calendar: cal)
                            let isToday = cal.isDate(day, inSameDayAs: now)
                            HabitDaySquare(
                                status: st,
                                value: val,
                                targetValue: habit.targetValue,
                                unit: habit.unit,
                                size: 18,
                                isToday: isToday,
                                action: {
                                    store.cycleHabitDay(habitID: habit.id, date: day, now: now, calendar: cal)
                                },
                                onMarkDone: {
                                    store.logHabitDay(habitID: habit.id, date: day, value: habit.targetValue, calendar: cal)
                                },
                                onToggleSkip: {
                                    store.toggleSkipHabitDay(habitID: habit.id, date: day, calendar: cal)
                                },
                                onClear: {
                                    store.clearHabitDay(habitID: habit.id, date: day, calendar: cal)
                                }
                            )
                        }
                    }

                    HStack(spacing: 2) {
                        Image(systemName: streak > 0 ? "flame.fill" : "flame")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(streakColor)
                        Text(habit.kind == .frequency ? "\(streak)w" : "\(streak)d")
                            .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                            .foregroundStyle(streak > 0 ? Color.primary : Color.secondary)
                    }
                    .frame(width: 34, alignment: .trailing)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                if idx < habits.count - 1 {
                    Rectangle()
                        .fill(HarborTheme.borderSubtle(colorScheme))
                        .frame(height: 1)
                }
            }
        }
    }

    // MARK: - Helpers

    private func openNewEvent(now: Date) {
        let cal = Calendar.current
        let nextHour = cal.date(byAdding: .hour, value: 1, to: now) ?? now
        let start = cal.date(bySettingHour: cal.component(.hour, from: nextHour), minute: 0, second: 0, of: nextHour) ?? nextHour
        creatingEvent = CalendarEvent(title: "", startAt: start, endAt: start.addingTimeInterval(3600))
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
