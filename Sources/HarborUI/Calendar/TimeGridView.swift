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

    private let hourHeight: CGFloat = 60
    private let gutterWidth: CGFloat = 66
    private let tickWidth: CGFloat = 8
    private let gridTopPadding: CGFloat = 10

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
        let gridLine = HarborTheme.border(colorScheme)
        let panelBg = HarborTheme.panelBackground(colorScheme)
        let gcalAccent = Color(red: 0.102, green: 0.451, blue: 0.910) // #1A73E8
        let currentTimeRed = Color(red: 0.918, green: 0.263, blue: 0.208) // #EA4335

        VStack(spacing: 0) {
            // Google Calendar-style clean day header row (no heavy boxes, short bottom tick marks)
            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .trailing, spacing: 0) {
                    Spacer(minLength: 0)
                    Text(timeZoneLabel)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.trailing, 10)
                        .padding(.bottom, 6)
                }
                .frame(width: gutterWidth, alignment: .trailing)

                ForEach(Array(days.enumerated()), id: \.offset) { idx, day in
                    let isToday = cal.isDate(day, inSameDayAs: nowReference)
                    HStack(alignment: .bottom, spacing: 0) {
                        // Signature short vertical tick mark above the grid border
                        Rectangle()
                            .fill(idx == 0 ? gridLine : gridLine)
                            .frame(width: 1, height: 18)

                        VStack(spacing: 3) {
                            Text(HarborTheme.weekdayShortFormatter.string(from: day).uppercased())
                                .font(.system(size: 11, weight: .semibold))
                                .tracking(0.6)
                                .foregroundStyle(isToday ? gcalAccent : Color.secondary)

                            Text("\(cal.component(.day, from: day))")
                                .font(.system(size: 24, weight: .regular).monospacedDigit())
                                .foregroundStyle(isToday ? Color.white : Color.primary.opacity(0.88))
                                .frame(width: 44, height: 44)
                                .background(isToday ? gcalAccent : Color.clear, in: Circle())
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 10)
                        .padding(.bottom, 8)
                    }
                }
            }
            .background(panelBg)
            .fixedSize(horizontal: false, vertical: true)

            // All-day & scheduled task strip aligned cleanly beneath day headers
            if hasAllDayOrTaskRow {
                HStack(alignment: .top, spacing: 0) {
                    Color.clear
                        .frame(width: gutterWidth, height: 1)

                    ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                        HStack(alignment: .top, spacing: 0) {
                            Rectangle()
                                .fill(gridLine)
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
                            .padding(.bottom, 5)
                        }
                    }
                }
                .background(panelBg)
                .fixedSize(horizontal: false, vertical: true)
            }

            Rectangle()
                .fill(gridLine)
                .frame(height: 1)

            // Scrollable single-surface hourly grid with short Google Calendar hour ticks
            ScrollViewReader { proxy in
                ScrollView {
                    HStack(alignment: .top, spacing: 0) {
                        // Hour gutter with scroll anchors + short horizontal tick marks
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
                                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: gutterWidth - tickWidth - 6, height: 14, alignment: .trailing)
                                    .position(
                                        x: (gutterWidth - tickWidth - 6) / 2,
                                        y: CGFloat(hour) * hourHeight
                                    )

                                Rectangle()
                                    .fill(gridLine)
                                    .frame(width: tickWidth, height: 1)
                                    .position(
                                        x: gutterWidth - tickWidth / 2,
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
                                panelBg

                                // Clean 1-hour horizontal lines only (Google Calendar simplicity)
                                ForEach(0..<24, id: \.self) { hour in
                                    Rectangle()
                                        .fill(gridLine)
                                        .frame(width: geo.size.width, height: 1)
                                        .offset(y: CGFloat(hour) * hourHeight)
                                }

                                // Day columns, dividers, events, current-time indicator
                                ForEach(Array(days.enumerated()), id: \.offset) { idx, day in
                                    ZStack(alignment: .topLeading) {
                                        Rectangle()
                                            .fill(gridLine)
                                            .frame(width: 1, height: hourHeight * 24)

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
                                                .fill(gcalAccent.opacity(0.85))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 4)
                                                        .strokeBorder(panelBg, lineWidth: 1)
                                                )
                                                .frame(width: max(8, colWidth - 10), height: CGFloat(bottomMin - topMin) / 60.0 * hourHeight)
                                                .offset(x: 2, y: CGFloat(topMin) / 60.0 * hourHeight)
                                                .zIndex(5)
                                        }

                                        let positioned = CalendarLayout.layoutDayEvents(occurrences, day: day, calendar: cal)
                                        ForEach(positioned) { item in
                                            eventBlock(item, day: day, dayIndex: idx, colWidth: colWidth, panelBg: panelBg)
                                        }

                                        if cal.isDate(day, inSameDayAs: nowReference) {
                                            let comps = cal.dateComponents([.hour, .minute], from: nowReference)
                                            let frac = Double(comps.hour ?? 0) + Double(comps.minute ?? 0) / 60.0
                                            Rectangle()
                                                .fill(currentTimeRed)
                                                .frame(width: colWidth, height: 2)
                                                .position(
                                                    x: colWidth / 2,
                                                    y: CGFloat(frac) * hourHeight
                                                )
                                                .zIndex(1.5)

                                            Circle()
                                                .fill(currentTimeRed)
                                                .frame(width: 11, height: 11)
                                                .position(
                                                    x: 0.5,
                                                    y: CGFloat(frac) * hourHeight
                                                )
                                                .zIndex(6)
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
        // Small breathing gap on right edge just like Google Calendar
        let usableWidth = colWidth - 8
        let innerWidth = usableWidth / CGFloat(item.columnCount)
        let xOffset = 2 + CGFloat(item.column) * innerWidth
        let baseY = CGFloat(item.startHour) * hourHeight + 1
        let baseHeight = max(22, CGFloat(item.endHour - item.startHour) * hourHeight - 2)

        let isMoving = movingEventID == event.id
        let isResizing = resizingEventID == event.id
        let displayedHeight = max(20, baseHeight + (isResizing ? resizeDeltaY : 0))
        let linkedTask = event.linkedTaskID.flatMap { store.tasksByID[$0] }
        let isPast = item.occurrence.endAt <= nowReference

        return ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 1.5) {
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
                        .font(.system(size: item.columnCount > 1 ? 11.5 : 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .strikethrough(linkedTask?.isCompleted == true)
                        .lineLimit(1)
                }

                if displayedHeight >= 38 {
                    Text(shortTimeRange(start: item.occurrence.startAt, end: item.occurrence.endAt))
                        .font(.system(size: 11, weight: .regular).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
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
        .frame(width: max(14, innerWidth - 1), height: displayedHeight)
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
                .font(.system(size: 11.5, weight: .semibold))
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
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                    .foregroundStyle(.primary.opacity(0.88))
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
    }

    private var timeZoneLabel: String {
        let seconds = TimeZone.current.secondsFromGMT(for: nowReference)
        let hours = seconds / 3600
        return hours >= 0 ? "GMT+\(hours)" : "GMT\(hours)"
    }

    private func eventFill(_ baseColor: Color, isPast: Bool) -> Color {
        if colorScheme == .dark {
            return isPast ? baseColor.opacity(0.62) : baseColor.opacity(0.90)
        }
        return isPast ? baseColor.opacity(0.70) : baseColor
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
