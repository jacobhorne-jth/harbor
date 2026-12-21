import SwiftUI
import HarborCore

public struct CalendarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    @State private var mode: CalendarViewMode
    @State private var anchorDate: Date
    @State private var showMiniSidebar: Bool = true
    @State private var showingSearch: Bool = false
    @State private var searchQuery: String = ""
    @State private var pendingCreation: PendingSlotCreation? = nil
    @State private var inspectingEventID: UUID? = nil
    @State private var editingEvent: EventDraft? = nil
    @State private var editingTask: TaskItem? = nil
    @State private var showingBirthdaysSheet: Bool = false
    private let nowReference: Date?

    public init(
        store: HarborStore,
        initialMode: CalendarViewMode? = nil,
        initialDate: Date = Date(),
        nowReference: Date? = nil,
        initialPendingCreation: PendingSlotCreation? = nil
    ) {
        self.store = store
        self._mode = State(initialValue: initialMode ?? store.settings.defaultCalendarMode)
        self._anchorDate = State(initialValue: initialDate)
        self.nowReference = nowReference
        self._pendingCreation = State(initialValue: initialPendingCreation)
    }

    public var body: some View {
        let now = nowReference ?? Date()
        let cal = Calendar.current
        let range = visibleRange(calendar: cal)
        let expanded = RecurrenceEngine.expandAll(
            events: store.events,
            in: range,
            hiddenCategoryIDs: store.hiddenCategoryIDSet,
            calendar: cal
        )
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let occurrences = query.isEmpty ? expanded : expanded.filter {
            $0.event.title.localizedCaseInsensitiveContains(query)
                || $0.event.location.localizedCaseInsensitiveContains(query)
                || $0.event.notes.localizedCaseInsensitiveContains(query)
        }
        let specialDays = USHolidays.specialDays(
            birthdays: store.birthdays,
            showHolidays: store.settings.showHolidaysOnCalendar,
            showBirthdays: store.settings.showBirthdaysOnCalendar,
            in: DateInterval(start: range.start, end: range.end),
            calendar: cal
        )

        VStack(spacing: 0) {
            toolbar

            Rectangle()
                .fill(HarborTheme.border(colorScheme))
                .frame(height: 1)

            HStack(spacing: 0) {
                if showMiniSidebar {
                    CalendarMiniSidebar(
                        store: store,
                        anchorDate: $anchorDate,
                        nowReference: now
                    )
                    .transition(.move(edge: .leading).combined(with: .opacity))

                    Rectangle()
                        .fill(HarborTheme.border(colorScheme))
                        .frame(width: 1)
                }

                Group {
                    switch mode {
                    case .day:
                        TimeGridView(
                            store: store,
                            days: [cal.startOfDay(for: anchorDate)],
                            occurrences: occurrences,
                            specialDays: specialDays,
                            nowReference: now,
                            pendingCreation: $pendingCreation,
                            onCreateSlot: { start, end, idx in
                                startPendingSlot(start: start, end: end, dayIndex: idx, totalDays: 1)
                            },
                            onSelectEvent: { event in
                                pendingCreation = nil
                                withAnimation(.easeOut(duration: 0.14)) {
                                    inspectingEventID = event.id
                                }
                            },
                            onSelectTask: { task in
                                editingTask = task
                            },
                            onSelectBirthday: { showingBirthdaysSheet = true },
                            onSavePending: commitPendingCreation,
                            onMoreOptionsPending: expandPendingToFullEditor
                        )

                    case .week:
                        let days = CalendarLayout.weekDays(containing: anchorDate, weekStartsOn: store.settings.weekStartsOn, calendar: cal)
                        TimeGridView(
                            store: store,
                            days: days,
                            occurrences: occurrences,
                            specialDays: specialDays,
                            nowReference: now,
                            pendingCreation: $pendingCreation,
                            onCreateSlot: { start, end, idx in
                                startPendingSlot(start: start, end: end, dayIndex: idx, totalDays: days.count)
                            },
                            onSelectEvent: { event in
                                pendingCreation = nil
                                withAnimation(.easeOut(duration: 0.14)) {
                                    inspectingEventID = event.id
                                }
                            },
                            onSelectTask: { task in
                                editingTask = task
                            },
                            onSelectBirthday: { showingBirthdaysSheet = true },
                            onSavePending: commitPendingCreation,
                            onMoreOptionsPending: expandPendingToFullEditor
                        )

                    case .month:
                        MonthGridView(
                            store: store,
                            anchorDate: anchorDate,
                            occurrences: occurrences,
                            specialDays: specialDays,
                            nowReference: now,
                            onSelectDay: { day in
                                anchorDate = day
                                mode = .day
                            },
                            onSelectEvent: { event in
                                withAnimation(.easeOut(duration: 0.14)) {
                                    inspectingEventID = event.id
                                }
                            },
                            onSelectBirthday: { showingBirthdaysSheet = true }
                        )

                    case .agenda:
                        AgendaListView(
                            store: store,
                            startDate: anchorDate,
                            occurrences: occurrences,
                            specialDays: specialDays,
                            nowReference: now,
                            onSelectEvent: { event in
                                withAnimation(.easeOut(duration: 0.14)) {
                                    inspectingEventID = event.id
                                }
                            },
                            onSelectBirthday: { showingBirthdaysSheet = true }
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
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
                            editingEvent = EventDraft(event: event, isNew: false)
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
        .sheet(item: $editingEvent) { draft in
            EventEditorSheet(store: store, event: draft.event, isNew: draft.isNew)
        }
        .sheet(item: $editingTask) { task in
            TaskEditorView(store: store, task: task)
        }
        .sheet(isPresented: $showingBirthdaysSheet) {
            BirthdaysSheet(store: store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .harborDismissOverlay)) { _ in
            if inspectingEventID != nil {
                withAnimation(.easeOut(duration: 0.12)) {
                    inspectingEventID = nil
                }
            } else if pendingCreation != nil {
                withAnimation(.easeOut(duration: 0.12)) {
                    pendingCreation = nil
                }
            }
        }
        .background(HarborTheme.panelBackground(colorScheme))
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    showMiniSidebar.toggle()
                }
            } label: {
                Image(systemName: "sidebar.left")
                    .font(.system(size: 13.5, weight: .medium))
            }
            .buttonStyle(HarborSecondaryButtonStyle(compact: true))
            .help("Toggle mini calendar")

            Button("Today") {
                anchorDate = nowReference ?? Date()
            }
            .buttonStyle(HarborSecondaryButtonStyle(compact: true))

            HStack(spacing: 2) {
                Button {
                    shift(direction: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    shift(direction: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Text(periodTitle)
                .font(.system(size: 21, weight: .semibold))
                .tracking(-0.3)
                .frame(minWidth: 160, alignment: .leading)

            Spacer()

            if showingSearch {
                HarborInputBox(height: 30) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        TextField("Search events", text: $searchQuery)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                        Button {
                            searchQuery = ""
                            showingSearch = false
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(width: 200)
            } else {
                Button {
                    showingSearch = true
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .medium))
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                .help("Search events")
            }

            HarborSegmentedControl(
                options: CalendarViewMode.allCases,
                selection: Binding(
                    get: { mode },
                    set: { next in
                        withAnimation(.easeOut(duration: 0.16)) {
                            mode = next
                        }
                    }
                ),
                title: { $0.displayName }
            )
            .onChange(of: mode) { _, newMode in
                store.updateSettings { $0.defaultCalendarMode = newMode }
            }

            Button {
                let cal = Calendar.current
                let base = cal.date(bySettingHour: 10, minute: 0, second: 0, of: anchorDate) ?? anchorDate
                if mode == .week || mode == .day {
                    let days = mode == .week
                        ? CalendarLayout.weekDays(containing: anchorDate, weekStartsOn: store.settings.weekStartsOn, calendar: cal)
                        : [cal.startOfDay(for: anchorDate)]
                    let idx = days.firstIndex { cal.isDate($0, inSameDayAs: anchorDate) } ?? 0
                    startPendingSlot(start: base, end: base.addingTimeInterval(3600), dayIndex: idx, totalDays: days.count)
                } else {
                    editingEvent = EventDraft(
                        event: CalendarEvent(title: "", startAt: base, endAt: base.addingTimeInterval(3600)),
                        isNew: true
                    )
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 11.5, weight: .bold))
                    Text("Event")
                }
            }
            .buttonStyle(HarborPrimaryButtonStyle())
            .help("New event")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(HarborTheme.panelBackground(colorScheme))
    }

    private var periodTitle: String {
        let cal = Calendar.current
        switch mode {
        case .day:
            return HarborTheme.fullDayFormatter.string(from: anchorDate)
        case .week:
            let days = CalendarLayout.weekDays(containing: anchorDate, weekStartsOn: store.settings.weekStartsOn, calendar: cal)
            guard let first = days.first, let last = days.last else {
                return HarborTheme.monthYearFormatter.string(from: anchorDate)
            }
            if cal.component(.month, from: first) == cal.component(.month, from: last) {
                return HarborTheme.monthYearFormatter.string(from: first)
            }
            let year = cal.component(.year, from: last)
            let f1 = DateFormatter()
            f1.setLocalizedDateFormatFromTemplate("MMM")
            return "\(f1.string(from: first)) – \(f1.string(from: last)) \(year)"
        case .month:
            return HarborTheme.monthYearFormatter.string(from: anchorDate)
        case .agenda:
            return "Agenda"
        }
    }

    private func visibleRange(calendar: Calendar) -> DateIntervalRange {
        let startOfAnchor = calendar.startOfDay(for: anchorDate)
        switch mode {
        case .day:
            let end = calendar.date(byAdding: .day, value: 1, to: startOfAnchor) ?? startOfAnchor
            return DateIntervalRange(start: startOfAnchor, end: end)
        case .week:
            let days = CalendarLayout.weekDays(containing: anchorDate, weekStartsOn: store.settings.weekStartsOn, calendar: calendar)
            let start = days.first ?? startOfAnchor
            let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
            return DateIntervalRange(start: start, end: end)
        case .month:
            let grid = CalendarLayout.monthGridDays(for: anchorDate, weekStartsOn: store.settings.weekStartsOn, calendar: calendar)
            let start = grid.first ?? startOfAnchor
            let end = (grid.last.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) }) ?? startOfAnchor
            return DateIntervalRange(start: start, end: end)
        case .agenda:
            let end = calendar.date(byAdding: .day, value: 30, to: startOfAnchor) ?? startOfAnchor
            return DateIntervalRange(start: startOfAnchor, end: end)
        }
    }

    private func shift(direction: Int) {
        let cal = Calendar.current
        switch mode {
        case .day:
            anchorDate = cal.date(byAdding: .day, value: direction, to: anchorDate) ?? anchorDate
        case .week, .agenda:
            anchorDate = cal.date(byAdding: .day, value: 7 * direction, to: anchorDate) ?? anchorDate
        case .month:
            anchorDate = cal.date(byAdding: .month, value: direction, to: anchorDate) ?? anchorDate
        }
    }

    private func startPendingSlot(start: Date, end: Date, dayIndex: Int, totalDays: Int) {
        withAnimation(.easeInOut(duration: 0.14)) {
            pendingCreation = PendingSlotCreation(
                startAt: start,
                endAt: end,
                categoryID: store.activeCategories.first?.id,
                dayIndex: dayIndex,
                totalDays: totalDays
            )
        }
    }

    private func commitPendingCreation() {
        guard let pending = pendingCreation else { return }
        let title = pending.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = title.isEmpty ? "(No title)" : title

        switch pending.kind {
        case .event:
            store.createEvent(
                title: finalTitle,
                notes: pending.notes,
                location: pending.location,
                startAt: pending.startAt,
                endAt: pending.endAt,
                isAllDay: false,
                categoryID: pending.categoryID,
                recurrence: pending.recurrence,
                reminderMinutes: pending.reminderMinutes
            )
        case .task:
            store.createTask(
                title: finalTitle,
                notes: pending.notes,
                listType: .haveToDo,
                categoryID: pending.categoryID,
                scheduledDate: pending.startAt,
                scheduledHasTime: true,
                recurrence: pending.recurrence
            )
        }
        pendingCreation = nil
    }

    private func expandPendingToFullEditor() {
        guard let pending = pendingCreation else { return }
        pendingCreation = nil
        if pending.kind == .event {
            editingEvent = EventDraft(
                event: CalendarEvent(
                    title: pending.title,
                    notes: pending.notes,
                    location: pending.location,
                    startAt: pending.startAt,
                    endAt: pending.endAt,
                    isAllDay: false,
                    categoryID: pending.categoryID,
                    recurrence: pending.recurrence,
                    reminderMinutes: pending.reminderMinutes
                ),
                isNew: true
            )
        } else {
            let task = store.createTask(
                title: pending.title.isEmpty ? "New task" : pending.title,
                notes: pending.notes,
                listType: .haveToDo,
                categoryID: pending.categoryID,
                scheduledDate: pending.startAt,
                scheduledHasTime: true,
                recurrence: pending.recurrence
            )
            editingTask = task
        }
    }
}

private struct EventDraft: Identifiable {
    let id = UUID()
    let event: CalendarEvent
    let isNew: Bool
}
