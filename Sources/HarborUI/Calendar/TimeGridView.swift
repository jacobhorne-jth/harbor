import SwiftUI
import HarborCore

public struct TimeGridView: View {
    @Bindable public var store: HarborStore
    public let days: [Date]
    public let occurrences: [CalendarEventOccurrence]
    public var nowReference: Date = Date()
    public let onCreateRange: (Date, Date) -> Void
    public let onSelectEvent: (CalendarEvent) -> Void
    public let onSelectTask: (TaskItem) -> Void

    private let hourHeight: CGFloat = 52
    private let gutterWidth: CGFloat = 54

    @State private var dragCreateDayIndex: Int? = nil
    @State private var dragCreateStartMinute: Int = 0
    @State private var dragCreateCurrentMinute: Int = 0

    @State private var movingEventID: UUID? = nil
    @State private var moveOffset: CGSize = .zero

    @State private var resizingEventID: UUID? = nil
    @State private var resizeDeltaY: CGFloat = 0

    public init(
        store: HarborStore,
        days: [Date],
        occurrences: [CalendarEventOccurrence],
        nowReference: Date = Date(),
        onCreateRange: @escaping (Date, Date) -> Void,
        onSelectEvent: @escaping (CalendarEvent) -> Void,
        onSelectTask: @escaping (TaskItem) -> Void
    ) {
        self.store = store
        self.days = days
        self.occurrences = occurrences
        self.nowReference = nowReference
        self.onCreateRange = onCreateRange
        self.onSelectEvent = onSelectEvent
        self.onSelectTask = onSelectTask
    }

    public var body: some View {
        let cal = Calendar.current
        VStack(spacing: 0) {
            // Day column headers
            HStack(spacing: 0) {
                Color.clear.frame(width: gutterWidth, height: 1)

                ForEach(days, id: \.self) { day in
                    let isToday = cal.isDate(day, inSameDayAs: nowReference)
                    VStack(spacing: 2) {
                        Text(HarborTheme.weekdayShortFormatter.string(from: day).uppercased())
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(isToday ? Color.accentColor : Color.secondary)

                        Text("\(cal.component(.day, from: day))")
                            .font(.system(size: 15, weight: isToday ? .semibold : .regular).monospacedDigit())
                            .foregroundStyle(isToday ? Color.white : Color.primary)
                            .frame(width: 26, height: 26)
                            .background(isToday ? Color.accentColor : Color.clear, in: Circle())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            }

            // All-day & optional task markers strip
            if hasAllDayOrTaskRow {
                HStack(alignment: .top, spacing: 0) {
                    Text("All day")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(width: gutterWidth, alignment: .trailing)
                        .padding(.trailing, 8)
                        .padding(.top, 4)

                    ForEach(days, id: \.self) { day in
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(allDayOccurrences(for: day)) { occ in
                                allDayPill(occ)
                            }
                            ForEach(dayTasks(for: day)) { entry in
                                taskPill(entry.task, isDeadline: entry.isDeadline)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 2)
                        .padding(.vertical, 3)
                    }
                }
                .padding(.bottom, 4)
            }

            Divider().opacity(0.6)

            // Scrollable hourly grid
            ScrollViewReader { proxy in
                ScrollView {
                    HStack(alignment: .top, spacing: 0) {
                        // Hour gutter
                        VStack(spacing: 0) {
                            ForEach(0..<24, id: \.self) { hour in
                                Text(hourLabel(hour))
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundStyle(.tertiary)
                                    .frame(width: gutterWidth, height: hourHeight, alignment: .topTrailing)
                                    .padding(.trailing, 8)
                                    .padding(.top, 2)
                                    .id(hour)
                            }
                        }
                        .frame(width: gutterWidth)

                        // Columns
                        GeometryReader { geo in
                            let colWidth = geo.size.width / CGFloat(max(1, days.count))
                            ZStack(alignment: .topLeading) {
                                // Horizontal hour lines
                                ForEach(0..<24, id: \.self) { hour in
                                    Rectangle()
                                        .fill(HarborTheme.hairline)
                                        .frame(height: 1)
                                        .offset(y: CGFloat(hour) * hourHeight)
                                }

                                // Vertical day dividers + drag-create surfaces
                                ForEach(Array(days.enumerated()), id: \.offset) { idx, day in
                                    ZStack(alignment: .topLeading) {
                                        Color.clear
                                            .contentShape(Rectangle())
                                            .gesture(
                                                DragGesture(minimumDistance: 0)
                                                    .onChanged { value in
                                                        let startMin = snappedMinutes(y: value.startLocation.y)
                                                        let curMin = snappedMinutes(y: value.location.y)
                                                        dragCreateDayIndex = idx
                                                        dragCreateStartMinute = startMin
                                                        dragCreateCurrentMinute = curMin
                                                    }
                                                    .onEnded { value in
                                                        let startMin = snappedMinutes(y: value.startLocation.y)
                                                        let curMin = snappedMinutes(y: value.location.y)
                                                        let minM = min(startMin, curMin)
                                                        let maxM = max(startMin, curMin)
                                                        let endM = maxM - minM < 15 ? min(24 * 60, minM + 60) : maxM
                                                        if let s = cal.date(byAdding: .minute, value: minM, to: cal.startOfDay(for: day)),
                                                           let e = cal.date(byAdding: .minute, value: endM, to: cal.startOfDay(for: day)) {
                                                            onCreateRange(s, e)
                                                        }
                                                        dragCreateDayIndex = nil
                                                    }
                                            )

                                        if dragCreateDayIndex == idx {
                                            let topMin = min(dragCreateStartMinute, dragCreateCurrentMinute)
                                            let bottomMin = max(topMin + 15, max(dragCreateStartMinute, dragCreateCurrentMinute))
                                            RoundedRectangle(cornerRadius: 4)
                                                .fill(Color.accentColor.opacity(0.18))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 4)
                                                        .strokeBorder(Color.accentColor.opacity(0.55), lineWidth: 1)
                                                )
                                                .frame(width: max(8, colWidth - 6), height: CGFloat(bottomMin - topMin) / 60.0 * hourHeight)
                                                .offset(x: 3, y: CGFloat(topMin) / 60.0 * hourHeight)
                                        }

                                        // Positioned events
                                        let positioned = CalendarLayout.layoutDayEvents(occurrences, day: day, calendar: cal)
                                        ForEach(positioned) { item in
                                            eventBlock(item, day: day, dayIndex: idx, colWidth: colWidth)
                                        }

                                        // Current time indicator (behind event text)
                                        if cal.isDate(day, inSameDayAs: nowReference) {
                                            let comps = cal.dateComponents([.hour, .minute], from: nowReference)
                                            let frac = Double(comps.hour ?? 0) + Double(comps.minute ?? 0) / 60.0
                                            HStack(spacing: 0) {
                                                Circle()
                                                    .fill(HarborTheme.overdueColor)
                                                    .frame(width: 7, height: 7)
                                                    .offset(x: -3.5)
                                                Rectangle()
                                                    .fill(HarborTheme.overdueColor.opacity(0.75))
                                                    .frame(height: 1.5)
                                            }
                                            .frame(width: colWidth)
                                            .offset(y: CGFloat(frac) * hourHeight - 3.5)
                                            .zIndex(0.5)
                                        }

                                        if idx > 0 {
                                            Rectangle()
                                                .fill(HarborTheme.hairline)
                                                .frame(width: 1, height: hourHeight * 24)
                                        }
                                    }
                                    .frame(width: colWidth, height: hourHeight * 24)
                                    .offset(x: CGFloat(idx) * colWidth)
                                }
                            }
                        }
                        .frame(height: hourHeight * 24)
                    }
                    .padding(.top, 14)
                    .padding(.bottom, 8)
                }
                .onAppear {
                    proxy.scrollTo(store.settings.calendarScrollHour, anchor: .top)
                }
            }
        }
    }

    private func eventBlock(
        _ item: PositionedEventOccurrence,
        day: Date,
        dayIndex: Int,
        colWidth: CGFloat
    ) -> some View {
        let event = item.occurrence.event
        let color = HarborTheme.categoryColor(for: event.categoryID, in: store.categoriesByID)
        let innerWidth = (colWidth - 6) / CGFloat(item.columnCount)
        let xOffset = 3 + CGFloat(item.column) * innerWidth
        let baseY = CGFloat(item.startHour) * hourHeight
        let baseHeight = max(20, CGFloat(item.endHour - item.startHour) * hourHeight - 2)

        let isMoving = movingEventID == event.id
        let isResizing = resizingEventID == event.id
        let displayedHeight = max(18, baseHeight + (isResizing ? resizeDeltaY : 0))
        let linkedTask = event.linkedTaskID.flatMap { store.tasksByID[$0] }

        return ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if let linkedTask {
                        Button {
                            store.toggleTaskCompletion(id: linkedTask.id)
                        } label: {
                            Image(systemName: linkedTask.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 10))
                                .foregroundStyle(color)
                        }
                        .buttonStyle(.plain)
                    }

                    Text(event.title)
                        .font(.system(size: item.columnCount > 1 ? 10.5 : 11.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .strikethrough(linkedTask?.isCompleted == true)
                        .lineLimit(1)
                }

                if displayedHeight >= 34 {
                    Text("\(HarborTheme.timeFormatter.string(from: item.occurrence.startAt)) – \(HarborTheme.timeFormatter.string(from: item.occurrence.endAt))")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 4))
            .background(eventBackdrop, in: RoundedRectangle(cornerRadius: 4))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(color)
                    .frame(width: 3)
                    .padding(.vertical, 2)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(color.opacity(isMoving || isResizing ? 0.8 : 0.25), lineWidth: 1)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                onSelectEvent(event)
            }
            .contextMenu {
                Button("Edit") { onSelectEvent(event) }
                Button("Start Time Block") {
                    store.startTimeBlock(
                        activityName: event.title,
                        categoryID: event.categoryID,
                        labelIDs: event.labelIDs,
                        linkedTaskID: event.linkedTaskID,
                        linkedEventID: event.id
                    )
                }
                if let linkedTask {
                    Button(linkedTask.isCompleted ? "Mark Task Incomplete" : "Complete Linked Task") {
                        store.toggleTaskCompletion(id: linkedTask.id)
                    }
                }
                Divider()
                Button("Delete", role: .destructive) {
                    store.deleteEvent(id: event.id)
                }
            }
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        movingEventID = event.id
                        moveOffset = value.translation
                    }
                    .onEnded { value in
                        rescheduleEvent(event, byTranslation: value.translation, colWidth: colWidth)
                        movingEventID = nil
                        moveOffset = .zero
                    }
            )

            // Bottom resize handle
            Rectangle()
                .fill(Color.clear)
                .frame(height: 6)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { value in
                            resizingEventID = event.id
                            resizeDeltaY = value.translation.height
                        }
                        .onEnded { value in
                            resizeEvent(event, deltaY: value.translation.height)
                            resizingEventID = nil
                            resizeDeltaY = 0
                        }
                )
        }
        .frame(width: max(12, innerWidth - 2), height: displayedHeight)
        .offset(
            x: xOffset + (isMoving ? moveOffset.width : 0),
            y: baseY + (isMoving ? moveOffset.height : 0)
        )
        .zIndex(isMoving || isResizing ? 10 : 2)
    }

    private func allDayPill(_ occ: CalendarEventOccurrence) -> some View {
        let color = HarborTheme.categoryColor(for: occ.event.categoryID, in: store.categoriesByID)
        return Button {
            onSelectEvent(occ.event)
        } label: {
            Text(occ.event.title)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 3))
                .foregroundStyle(.primary)
        }
        .buttonStyle(.plain)
    }

    private func taskPill(_ task: TaskItem, isDeadline: Bool) -> some View {
        let color = isDeadline ? HarborTheme.overdueColor : HarborTheme.categoryColor(for: task.categoryID, in: store.categoriesByID)
        return Button {
            onSelectTask(task)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isDeadline ? "flag.fill" : "circle")
                    .font(.system(size: 8))
                    .foregroundStyle(color)
                Text(task.title)
                    .font(.caption2)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 3))
        }
        .buttonStyle(.plain)
    }

    private var hasAllDayOrTaskRow: Bool {
        days.contains { day in
            !allDayOccurrences(for: day).isEmpty || !dayTasks(for: day).isEmpty
        }
    }

    private func allDayOccurrences(for day: Date) -> [CalendarEventOccurrence] {
        let cal = Calendar.current
        let dayStart = cal.startOfDay(for: day)
        return occurrences.filter { occ in
            guard occ.event.isAllDay else { return false }
            let start = cal.startOfDay(for: occ.startAt)
            let end = cal.startOfDay(for: occ.endAt)
            return dayStart >= start && dayStart <= end
        }
    }

    private struct DayTaskEntry: Identifiable {
        var id: String { "\(task.id.uuidString)_\(isDeadline)" }
        let task: TaskItem
        let isDeadline: Bool
    }

    private func dayTasks(for day: Date) -> [DayTaskEntry] {
        guard store.settings.showTasksOnCalendar || store.settings.showDeadlinesOnCalendar else { return [] }
        let cal = Calendar.current
        var entries: [DayTaskEntry] = []
        let linkedIDs = Set(occurrences.compactMap { $0.event.linkedTaskID })

        for task in store.tasks where task.isActive && task.listType == .haveToDo {
            if let catID = task.categoryID, store.hiddenCategoryIDSet.contains(catID) { continue }
            if store.settings.showDeadlinesOnCalendar, let due = task.dueDate, cal.isDate(due, inSameDayAs: day) {
                entries.append(DayTaskEntry(task: task, isDeadline: true))
            } else if store.settings.showTasksOnCalendar,
                      !linkedIDs.contains(task.id),
                      let sched = task.scheduledDate,
                      cal.isDate(sched, inSameDayAs: day) {
                entries.append(DayTaskEntry(task: task, isDeadline: false))
            }
        }
        return entries
    }

    private func snappedMinutes(y: CGFloat) -> Int {
        let rawMinutes = (Double(y) / Double(hourHeight)) * 60.0
        let snapped = Int((rawMinutes / 15.0).rounded()) * 15
        return max(0, min(24 * 60 - 15, snapped))
    }

    private func rescheduleEvent(_ event: CalendarEvent, byTranslation translation: CGSize, colWidth: CGFloat) {
        let dayShift = days.count > 1 ? Int((translation.width / max(1, colWidth)).rounded()) : 0
        let minuteShift = Int(((Double(translation.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
        guard dayShift != 0 || minuteShift != 0 else { return }

        let cal = Calendar.current
        var updated = event
        if let shiftedStart = cal.date(byAdding: .day, value: dayShift, to: event.startAt),
           let finalStart = cal.date(byAdding: .minute, value: minuteShift, to: shiftedStart) {
            let duration = event.endAt.timeIntervalSince(event.startAt)
            updated.startAt = finalStart
            updated.endAt = finalStart.addingTimeInterval(max(900, duration))
            store.updateEvent(updated)
        }
    }

    private func resizeEvent(_ event: CalendarEvent, deltaY: CGFloat) {
        let deltaMinutes = Int(((Double(deltaY) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
        guard deltaMinutes != 0 else { return }
        var updated = event
        let proposedEnd = event.endAt.addingTimeInterval(TimeInterval(deltaMinutes * 60))
        updated.endAt = max(event.startAt.addingTimeInterval(900), proposedEnd)
        store.updateEvent(updated)
    }

    private func hourLabel(_ hour: Int) -> String {
        if hour == 0 { return "" }
        let cal = Calendar.current
        let d = cal.date(bySettingHour: hour, minute: 0, second: 0, of: nowReference) ?? nowReference
        return HarborTheme.hourLabelFormatter.string(from: d)
    }

    private var eventBackdrop: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemBackground)
        #endif
    }
}
