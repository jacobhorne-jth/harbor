import SwiftUI
import HarborCore

public struct TodayView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public let onQuickAdd: () -> Void
    public let onEditTimeBlock: (TimeBlock) -> Void
    public let onOpenInbox: () -> Void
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
        onOpenInbox: @escaping () -> Void = {},
        onOpenCalendar: @escaping () -> Void,
        onOpenTasks: @escaping () -> Void,
        onOpenHabits: @escaping () -> Void = {}
    ) {
        self.store = store
        self.nowReference = nowReference
        self.onQuickAdd = onQuickAdd
        self.onEditTimeBlock = onEditTimeBlock
        self.onOpenInbox = onOpenInbox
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

                    QuickCaptureBar(
                        store: store,
                        placeholder: "Capture anything…",
                        showsInboxLink: true,
                        onOpenInbox: onOpenInbox
                    )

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

                        QuickCaptureBar(
                            store: store,
                            placeholder: "Capture anything…",
                            showsInboxLink: true,
                            onOpenInbox: onOpenInbox
                        )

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
        .onReceive(NotificationCenter.default.publisher(for: .harborDismissOverlay)) { _ in
            if inspectingEventID != nil {
                withAnimation(.easeOut(duration: 0.12)) {
                    inspectingEventID = nil
                }
            } else if inlineComposerOpen {
                withAnimation(.easeOut(duration: 0.12)) {
                    inlineComposerOpen = false
                }
            }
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
                    agendaRowsContent(allDayItems: allDayItems, timedItems: timedItems, now: now)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                agendaRowsContent(allDayItems: allDayItems, timedItems: timedItems, now: now)
            }
        }
    }

    private func agendaRowsContent(allDayItems: [AgendaItem], timedItems: [AgendaItem], now: Date) -> some View {
        let hasCurrent = timedItems.contains { $0.state == .current }
        let nowInsertIndex: Int? = {
            guard !timedItems.isEmpty && !hasCurrent else { return nil }
            return timedItems.firstIndex { $0.state != .past } ?? timedItems.count
        }()

        return VStack(alignment: .leading, spacing: 7) {
            if !allDayItems.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(allDayItems) { item in
                        allDayBlock(item)
                    }
                }
            }

            ForEach(Array(timedItems.enumerated()), id: \.element.id) { index, item in
                if nowInsertIndex == index {
                    nowIndicatorLine(now: now)
                }
                timedEventBlock(item)
            }

            if nowInsertIndex == timedItems.count {
                nowIndicatorLine(now: now)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private func nowIndicatorLine(now: Date) -> some View {
        HStack(spacing: 10) {
            Text(compactShortTime(now))
                .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                .foregroundStyle(HarborTheme.overdueColor)
                .frame(width: 60, alignment: .trailing)
                .lineLimit(1)

            HStack(spacing: 0) {
                Circle()
                    .fill(HarborTheme.overdueColor)
                    .frame(width: 7, height: 7)
                Rectangle()
                    .fill(HarborTheme.overdueColor)
                    .frame(height: 1.5)
            }
        }
        .padding(.vertical, 1)
    }

    private func allDayBlock(_ item: AgendaItem) -> some View {
        let event = item.occurrence.event
        let fill = HarborTheme.eventFillColor(for: event.categoryID, in: store.categoriesByID, colorScheme: colorScheme)
        let ink = HarborTheme.contrastingInk(on: fill)

        return HStack(spacing: 8) {
            Text(event.title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(ink)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text("All day")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(ink.opacity(0.75))
        }
        .padding(.horizontal, 10)
        .frame(height: 27)
        .background(fill, in: RoundedRectangle(cornerRadius: 5))
        .contentShape(Rectangle())
        .harborCursor(.pointingHand)
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.14)) {
                inspectingEventID = event.id
            }
        }
    }

    private func timedEventBlock(_ item: AgendaItem) -> some View {
        let occ = item.occurrence
        let event = occ.event
        let isPast = item.state == .past
        let isCurrent = item.state == .current
        let fill = HarborTheme.eventFillColor(
            for: event.categoryID,
            in: store.categoriesByID,
            colorScheme: colorScheme,
            isPast: false
        )
        let ink = HarborTheme.contrastingInk(on: fill)
        let durationMinutes = max(15, Int((occ.endAt.timeIntervalSince(occ.startAt) / 60.0).rounded()))
        let blockHeight: CGFloat = {
            if durationMinutes <= 30 { return 38 }
            if durationMinutes <= 60 { return 46 }
            if durationMinutes <= 90 { return 54 }
            return 64
        }()
        let subtitle: String? = {
            let loc = event.location.trimmingCharacters(in: .whitespacesAndNewlines)
            if !loc.isEmpty { return loc }
            if let catID = event.categoryID, let cat = store.categoriesByID[catID] { return cat.name }
            return nil
        }()

        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .trailing, spacing: 1.5) {
                Text(compactShortTime(occ.startAt))
                    .font(.system(size: 11.5, weight: isCurrent ? .bold : .medium).monospacedDigit())
                    .foregroundStyle(isPast ? Color.secondary.opacity(0.6) : (isCurrent ? Color.primary : Color.primary.opacity(0.88)))
                    .lineLimit(1)
                Text(compactShortTime(occ.endAt))
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(isPast ? Color.secondary.opacity(0.45) : Color.secondary.opacity(0.8))
                    .lineLimit(1)
            }
            .frame(width: 60, alignment: .trailing)
            .padding(.top, 5)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(event.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(isPast && colorScheme == .dark ? Color.white.opacity(0.68) : ink.opacity(isPast ? 0.75 : 1.0))
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if isCurrent {
                        Text("NOW")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.4)
                            .foregroundStyle(ink)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.black.opacity(0.14), in: RoundedRectangle(cornerRadius: 3))
                    } else {
                        Text(compactDurationLabel(minutes: durationMinutes))
                            .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(isPast && colorScheme == .dark ? Color.white.opacity(0.50) : ink.opacity(isPast ? 0.58 : 0.72))
                    }
                }

                if let subtitle, blockHeight >= 44 {
                    Text(subtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(isPast && colorScheme == .dark ? Color.white.opacity(0.52) : ink.opacity(isPast ? 0.60 : 0.78))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, minHeight: blockHeight, maxHeight: blockHeight, alignment: .topLeading)
            .background(fill.opacity(isPast ? (colorScheme == .dark ? 0.34 : 0.42) : 1.0), in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(
                        isCurrent ? (colorScheme == .dark ? Color.white.opacity(0.82) : Color.black.opacity(0.55)) : Color.clear,
                        lineWidth: isCurrent ? 1.5 : 0
                    )
            )
            .contentShape(Rectangle())
            .harborCursor(.pointingHand)
            .onTapGesture {
                withAnimation(.easeOut(duration: 0.14)) {
                    inspectingEventID = event.id
                }
            }
        }
        .opacity(isPast ? 0.78 : 1.0)
    }

    private func compactShortTime(_ date: Date) -> String {
        HarborTheme.timeFormatter.string(from: date)
            .replacingOccurrences(of: ":00", with: "")
    }

    private func compactDurationLabel(minutes: Int) -> String {
        if minutes < 60 { return "\(minutes)m" }
        let h = minutes / 60
        let m = minutes % 60
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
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
