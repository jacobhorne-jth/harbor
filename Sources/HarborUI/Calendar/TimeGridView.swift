import SwiftUI
import HarborCore

public struct TimeGridView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public let days: [Date]
    public let occurrences: [CalendarEventOccurrence]
    public var nowReference: Date = Date()
    public let onCreateRange: (Date, Date) -> Void
    public let onSelectEvent: (CalendarEvent) -> Void
    public let onSelectTask: (TaskItem) -> Void

    private let hourHeight: CGFloat = 64
    private let gutterWidth: CGFloat = 68
    private let gridTopPadding: CGFloat = 12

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
        let gridBorder = HarborTheme.border(colorScheme)
        let subtleBorder = HarborTheme.borderSubtle(colorScheme)
        let panelBg = HarborTheme.panelBackground(colorScheme)
        let headerBg = HarborTheme.panelHeaderBackground(colorScheme)

        VStack(spacing: 0) {
            // Day column headers (solid Google Calendar header band)
            HStack(spacing: 0) {
                Color.clear
                    .frame(width: gutterWidth, height: 1)

                ForEach(Array(days.enumerated()), id: \.offset) { idx, day in
                    let isToday = cal.isDate(day, inSameDayAs: nowReference)
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(subtleBorder)
                            .frame(width: 1)

                        VStack(spacing: 3) {
                            Text(HarborTheme.weekdayShortFormatter.string(from: day).uppercased())
                                .font(.system(size: 11.5, weight: .semibold))
                                .tracking(0.5)
                                .foregroundStyle(isToday ? Color.primary : Color.secondary)

                            Text("\(cal.component(.day, from: day))")
                                .font(.system(size: 20, weight: isToday ? .bold : .medium).monospacedDigit())
                                .foregroundStyle(isToday ? HarborTheme.inkOnPrimary(colorScheme) : Color.primary)
                                .frame(width: 36, height: 36)
                                .background(isToday ? HarborTheme.inkPrimary(colorScheme) : Color.clear, in: Circle())
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                }
            }
            .background(headerBg)
            .fixedSize(horizontal: false, vertical: true)

            // All-day & optional task markers strip
            if hasAllDayOrTaskRow {
                Rectangle()
                    .fill(subtleBorder)
                    .frame(height: 1)

                HStack(alignment: .top, spacing: 0) {
                    Text("All day")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: gutterWidth, alignment: .trailing)
                        .padding(.trailing, 8)
                        .padding(.top, 6)

                    ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                        HStack(alignment: .top, spacing: 0) {
                            Rectangle()
                                .fill(subtleBorder)
                                .frame(width: 1)

                            VStack(alignment: .leading, spacing: 2) {
                                ForEach(allDayOccurrences(for: day)) { occ in
                                    allDayPill(occ)
                                }
                                ForEach(dayTasks(for: day)) { entry in
                                    taskPill(entry.task, isDeadline: entry.isDeadline)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 3)
                            .padding(.vertical, 4)
                        }
                    }
                }
                .background(panelBg)
                .fixedSize(horizontal: false, vertical: true)
            }

            Rectangle()
                .fill(gridBorder)
                .frame(height: 1)

            // Scrollable hourly grid — gutter labels and hour lines share exact Y coordinates
            ScrollViewReader { proxy in
                ScrollView {
                    HStack(alignment: .top, spacing: 0) {
                        // Hour gutter (VStack anchors offset slightly above hour line + exact Y-aligned labels)
                        VStack(spacing: 0) {
                            ForEach(0..<24, id: \.self) { hour in
                                Color.clear
                                    .frame(width: gutterWidth, height: hourHeight)
                                    .overlay(alignment: .top) {
                                        Color.clear
                                            .frame(height: 1)
                                            .offset(y: -14)
                                            .id(hour)
                                    }
                            }
                        }
                        .overlay(alignment: .topLeading) {
                            ForEach(1..<24, id: \.self) { hour in
                                Text(hourLabel(hour))
                                    .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: gutterWidth - 10, height: 16, alignment: .trailing)
                                    .position(
                                        x: (gutterWidth - 10) / 2,
                                        y: CGFloat(hour) * hourHeight
                                    )
                            }
                        }
                        .frame(width: gutterWidth, height: hourHeight * 24)
                        .background(panelBg)

                        // Day columns
                        GeometryReader { geo in
                            let colWidth = geo.size.width / CGFloat(max(1, days.count))
                            ZStack(alignment: .topLeading) {
                                // Solid panel backdrop
                                panelBg

                                // Subtle tint behind Today's column
                                ForEach(Array(days.enumerated()), id: \.offset) { idx, day in
                                    if cal.isDate(day, inSameDayAs: nowReference) && days.count > 1 {
                                        Rectangle()
                                            .fill(Color.accentColor.opacity(colorScheme == .dark ? 0.035 : 0.02))
                                            .frame(width: colWidth, height: hourHeight * 24)
                                            .offset(x: CGFloat(idx) * colWidth)
                                    }
                                }

                                // Horizontal hour lines (crisp) and half-hour lines (subtle)
                                ForEach(0..<24, id: \.self) { hour in
                                    Rectangle()
                                        .fill(gridBorder)
                                        .frame(width: geo.size.width, height: 1)
                                        .offset(y: CGFloat(hour) * hourHeight)

                                    Rectangle()
                                        .fill(subtleBorder.opacity(colorScheme == .dark ? 0.45 : 0.55))
                                        .frame(width: geo.size.width, height: 1)
                                        .offset(y: (CGFloat(hour) + 0.5) * hourHeight)
                                }

                                // Vertical day dividers, drag-create surfaces, events, and current-time line
                                ForEach(Array(days.enumerated()), id: \.offset) { idx, day in
                                    ZStack(alignment: .topLeading) {
                                        // Full-height left border separating gutter / adjacent day
                                        Rectangle()
                                            .fill(gridBorder)
                                            .frame(width: 1, height: hourHeight * 24)

                                        // Click/drag empty slot to create event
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

                                        // Drag-create preview tile
                                        if dragCreateDayIndex == idx {
                                            let topMin = min(dragCreateStartMinute, dragCreateCurrentMinute)
                                            let bottomMin = max(topMin + 15, max(dragCreateStartMinute, dragCreateCurrentMinute))
                                            RoundedRectangle(cornerRadius: 4)
                                                .fill(Color.accentColor.opacity(0.85))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 4)
                                                        .strokeBorder(panelBg, lineWidth: 1)
                                                )
                                                .frame(width: max(8, colWidth - 6), height: CGFloat(bottomMin - topMin) / 60.0 * hourHeight)
                                                .offset(x: 3, y: CGFloat(topMin) / 60.0 * hourHeight)
                                                .zIndex(5)
                                        }

                                        // Positioned solid event tiles
                                        let positioned = CalendarLayout.layoutDayEvents(occurrences, day: day, calendar: cal)
                                        ForEach(positioned) { item in
                                            eventBlock(item, day: day, dayIndex: idx, colWidth: colWidth, panelBg: panelBg)
                                        }

                                        // Current time indicator (line behind event text, dot clearly on column edge)
                                        if cal.isDate(day, inSameDayAs: nowReference) {
                                            let comps = cal.dateComponents([.hour, .minute], from: nowReference)
                                            let frac = Double(comps.hour ?? 0) + Double(comps.minute ?? 0) / 60.0
                                            Rectangle()
                                                .fill(HarborTheme.overdueColor)
                                                .frame(width: colWidth, height: 2)
                                                .position(
                                                    x: colWidth / 2,
                                                    y: CGFloat(frac) * hourHeight
                                                )
                                                .zIndex(1.5)

                                            Circle()
                                                .fill(HarborTheme.overdueColor)
                                                .frame(width: 9, height: 9)
                                                .position(
                                                    x: 0,
                                                    y: CGFloat(frac) * hourHeight
                                                )
                                                .zIndex(5)
                                        }
                                    }
                                    .frame(width: colWidth, height: hourHeight * 24)
                                    .offset(x: CGFloat(idx) * colWidth)
                                }
                            }
                        }
                        .frame(height: hourHeight * 24)
                    }
                    .padding(.top, gridTopPadding)
                    .padding(.bottom, 12)
                    .background(panelBg)
                }
                .background(panelBg)
                .onAppear {
                    proxy.scrollTo(store.settings.calendarScrollHour, anchor: .top)
                }
                .onChange(of: store.settings.calendarScrollHour) { _, target in
                    proxy.scrollTo(target, anchor: .top)
                }
            }
        }
        .background(panelBg)
    }

    private func eventBlock(
        _ item: PositionedEventOccurrence,
        day: Date,
        dayIndex: Int,
        colWidth: CGFloat,
        panelBg: Color
    ) -> some View {
        let event = item.occurrence.event
        let baseColor = HarborTheme.categoryColor(for: event.categoryID, in: store.categoriesByID)
        let innerWidth = (colWidth - 6) / CGFloat(item.columnCount)
        let xOffset = 3 + CGFloat(item.column) * innerWidth
        let baseY = CGFloat(item.startHour) * hourHeight
        let baseHeight = max(22, CGFloat(item.endHour - item.startHour) * hourHeight - 2)

        let isMoving = movingEventID == event.id
        let isResizing = resizingEventID == event.id
        let displayedHeight = max(20, baseHeight + (isResizing ? resizeDeltaY : 0))
        let linkedTask = event.linkedTaskID.flatMap { store.tasksByID[$0] }
        let isPast = item.occurrence.endAt <= nowReference

        return ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if let linkedTask {
                        Button {
                            store.toggleTaskCompletion(id: linkedTask.id)
                        } label: {
                            Image(systemName: linkedTask.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.95))
                        }
                        .buttonStyle(.plain)
                    }

                    Text(event.title)
                        .font(.system(size: item.columnCount > 1 ? 11.5 : 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .strikethrough(linkedTask?.isCompleted == true)
                        .lineLimit(1)
                }

                if displayedHeight >= 40 {
                    Text(shortTimeRange(start: item.occurrence.startAt, end: item.occurrence.endAt))
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                eventFill(baseColor, isPast: isPast),
                in: RoundedRectangle(cornerRadius: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(isMoving || isResizing ? Color.white.opacity(0.9) : panelBg, lineWidth: 1)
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
        .frame(width: max(14, innerWidth - 2), height: displayedHeight)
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
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(color, in: RoundedRectangle(cornerRadius: 4))
                .foregroundStyle(.white)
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
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(color)
                Text(task.title)
                    .font(.system(size: 10.5, weight: .medium))
                    .lineLimit(1)
                    .foregroundStyle(.primary.opacity(0.85))
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 2.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: 3))
            .overlay(
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func eventFill(_ baseColor: Color, isPast: Bool) -> Color {
        if colorScheme == .dark {
            return isPast ? baseColor.opacity(0.62) : baseColor.opacity(0.88)
        }
        return isPast ? baseColor.opacity(0.72) : baseColor
    }

    private func shortTimeRange(start: Date, end: Date) -> String {
        "\(HarborTheme.timeFormatter.string(from: start)) – \(HarborTheme.timeFormatter.string(from: end))"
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
        let cal = Calendar.current
        let d = cal.date(bySettingHour: hour, minute: 0, second: 0, of: nowReference) ?? nowReference
        return HarborTheme.hourLabelFormatter.string(from: d)
    }
}
