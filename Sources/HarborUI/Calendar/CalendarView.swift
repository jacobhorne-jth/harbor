import SwiftUI
import HarborCore

public struct CalendarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    @State private var mode: CalendarViewMode
    @State private var anchorDate: Date
    @State private var editingEvent: EventDraft? = nil
    @State private var editingTask: TaskItem? = nil
    @State private var showingFilters = false
    private let nowReference: Date?

    public init(
        store: HarborStore,
        initialMode: CalendarViewMode? = nil,
        initialDate: Date = Date(),
        nowReference: Date? = nil
    ) {
        self.store = store
        self._mode = State(initialValue: initialMode ?? store.settings.defaultCalendarMode)
        self._anchorDate = State(initialValue: initialDate)
        self.nowReference = nowReference
    }

    public var body: some View {
        let now = nowReference ?? Date()
        let cal = Calendar.current
        let range = visibleRange(calendar: cal)
        let occurrences = RecurrenceEngine.expandAll(
            events: store.events,
            in: range,
            hiddenCategoryIDs: store.hiddenCategoryIDSet,
            calendar: cal
        )

        VStack(spacing: 0) {
            toolbar

            Rectangle()
                .fill(HarborTheme.border(colorScheme))
                .frame(height: 1)

            switch mode {
            case .day:
                TimeGridView(
                    store: store,
                    days: [cal.startOfDay(for: anchorDate)],
                    occurrences: occurrences,
                    nowReference: now,
                    onCreateRange: { start, end in
                        openNewEvent(start: start, end: end)
                    },
                    onSelectEvent: { event in
                        editingEvent = EventDraft(event: event, isNew: false)
                    },
                    onSelectTask: { task in
                        editingTask = task
                    }
                )

            case .week:
                let days = CalendarLayout.weekDays(containing: anchorDate, weekStartsOn: store.settings.weekStartsOn, calendar: cal)
                TimeGridView(
                    store: store,
                    days: days,
                    occurrences: occurrences,
                    nowReference: now,
                    onCreateRange: { start, end in
                        openNewEvent(start: start, end: end)
                    },
                    onSelectEvent: { event in
                        editingEvent = EventDraft(event: event, isNew: false)
                    },
                    onSelectTask: { task in
                        editingTask = task
                    }
                )

            case .month:
                MonthGridView(
                    store: store,
                    anchorDate: anchorDate,
                    occurrences: occurrences,
                    nowReference: now,
                    onSelectDay: { day in
                        anchorDate = day
                        mode = .day
                    },
                    onSelectEvent: { event in
                        editingEvent = EventDraft(event: event, isNew: false)
                    }
                )

            case .agenda:
                AgendaListView(
                    store: store,
                    startDate: anchorDate,
                    occurrences: occurrences,
                    nowReference: now,
                    onSelectEvent: { event in
                        editingEvent = EventDraft(event: event, isNew: false)
                    }
                )
            }
        }
        .sheet(item: $editingEvent) { draft in
            EventEditorSheet(store: store, event: draft.event, isNew: draft.isNew)
        }
        .sheet(item: $editingTask) { task in
            TaskEditorView(store: store, task: task)
        }
        .background(HarborTheme.panelBackground(colorScheme))
    }

    private var toolbar: some View {
        HStack(spacing: 14) {
            Text(periodTitle)
                .font(.system(size: 22, weight: .bold))
                .tracking(-0.35)
                .frame(minWidth: 180, alignment: .leading)

            HStack(spacing: 4) {
                Button {
                    shift(direction: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 10)
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))

                Button("Today") {
                    anchorDate = nowReference ?? Date()
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))

                Button {
                    shift(direction: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 10)
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))
            }

            Spacer()

            HarborSegmentedControl(
                options: CalendarViewMode.allCases,
                selection: $mode,
                title: { $0.displayName }
            )
            .onChange(of: mode) { _, newMode in
                store.updateSettings { $0.defaultCalendarMode = newMode }
            }

            if !store.activeCategories.isEmpty {
                Button {
                    showingFilters.toggle()
                } label: {
                    Image(systemName: store.hiddenCategoryIDSet.isEmpty ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
                        .font(.system(size: 13.5, weight: .medium))
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                .help("Filter categories")
                .popover(isPresented: $showingFilters, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(store.activeCategories) { cat in
                            let visible = !store.hiddenCategoryIDSet.contains(cat.id)
                            Toggle(isOn: Binding(
                                get: { visible },
                                set: { _ in store.toggleCategoryVisibility(cat.id) }
                            )) {
                                HStack(spacing: 8) {
                                    CategoryDot(colorHex: cat.colorHex, size: 9)
                                    Text(cat.name).font(.system(size: 13.5))
                                }
                            }
                        }
                    }
                    .padding(14)
                    .frame(minWidth: 180)
                }
            }

            Button {
                let cal = Calendar.current
                let base = cal.date(bySettingHour: 9, minute: 0, second: 0, of: anchorDate) ?? anchorDate
                openNewEvent(start: base, end: base.addingTimeInterval(3600))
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
        .padding(.horizontal, 22)
        .padding(.vertical, 13)
        .background(HarborTheme.panelHeaderBackground(colorScheme))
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
            return "\(HarborTheme.monthDayFormatter.string(from: first)) – \(HarborTheme.monthDayFormatter.string(from: last))"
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

    private func openNewEvent(start: Date, end: Date) {
        editingEvent = EventDraft(
            event: CalendarEvent(title: "", startAt: start, endAt: end),
            isNew: true
        )
    }
}

private struct EventDraft: Identifiable {
    let id = UUID()
    let event: CalendarEvent
    let isNew: Bool
}
