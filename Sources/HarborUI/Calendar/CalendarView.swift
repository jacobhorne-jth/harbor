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
        HStack(spacing: 12) {
            Text(periodTitle)
                .font(.system(size: 19, weight: .semibold))
                .frame(minWidth: 160, alignment: .leading)

            HStack(spacing: 2) {
                Button {
                    shift(direction: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.semibold))
                        .frame(width: 26, height: 24)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Today") {
                    anchorDate = nowReference ?? Date()
                }
                .controlSize(.small)

                Button {
                    shift(direction: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .frame(width: 26, height: 24)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Spacer()

            Picker("", selection: $mode) {
                ForEach(CalendarViewMode.allCases) { item in
                    Text(item.displayName).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 240)
            .onChange(of: mode) { _, newMode in
                store.updateSettings { $0.defaultCalendarMode = newMode }
            }

            if !store.activeCategories.isEmpty {
                Button {
                    showingFilters.toggle()
                } label: {
                    Image(systemName: store.hiddenCategoryIDSet.isEmpty ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                }
                .help("Filter categories")
                .popover(isPresented: $showingFilters, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(store.activeCategories) { cat in
                            let visible = !store.hiddenCategoryIDSet.contains(cat.id)
                            Toggle(isOn: Binding(
                                get: { visible },
                                set: { _ in store.toggleCategoryVisibility(cat.id) }
                            )) {
                                HStack(spacing: 6) {
                                    CategoryDot(colorHex: cat.colorHex, size: 8)
                                    Text(cat.name).font(.callout)
                                }
                            }
                        }
                    }
                    .padding(12)
                    .frame(minWidth: 160)
                }
            }

            Button {
                let cal = Calendar.current
                let base = cal.date(bySettingHour: 9, minute: 0, second: 0, of: anchorDate) ?? anchorDate
                openNewEvent(start: base, end: base.addingTimeInterval(3600))
            } label: {
                Image(systemName: "plus")
            }
            .help("New event")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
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
