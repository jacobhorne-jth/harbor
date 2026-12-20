import SwiftUI
import HarborCore

public struct TimeGridView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public let days: [Date]
    public let occurrences: [CalendarEventOccurrence]
    public var nowReference: Date = Date()
    @Binding public var pendingCreation: PendingSlotCreation?
    public let onCreateSlot: (Date, Date, Int) -> Void
    public let onSelectEvent: (CalendarEvent) -> Void
    public let onSelectTask: (TaskItem) -> Void
    public let onSavePending: () -> Void
    public let onMoreOptionsPending: () -> Void

    private let hourHeight: CGFloat = 54
    private let gutterWidth: CGFloat = 52
    private let tickWidth: CGFloat = 7
    private let gridTopPadding: CGFloat = 8
    private let maxCollapsedAllDayItems: Int = 2

    @State private var dragCreateDayIndex: Int? = nil
    @State private var dragCreateStartMinute: Int = 0
    @State private var dragCreateCurrentMinute: Int = 0

    @State private var movingEventID: UUID? = nil
    @State private var moveOffset: CGSize = .zero

    @State private var resizingEventID: UUID? = nil
    @State private var resizeDeltaY: CGFloat = 0

    @State private var expandedAllDay: Bool = false
    @State private var measuredHeaderWidth: CGFloat = 0
    @State private var measuredScrollColumnsWidth: CGFloat = 0

    public init(
        store: HarborStore,
        days: [Date],
        occurrences: [CalendarEventOccurrence],
        nowReference: Date = Date(),
        pendingCreation: Binding<PendingSlotCreation?> = .constant(nil),
        onCreateSlot: @escaping (Date, Date, Int) -> Void,
        onSelectEvent: @escaping (CalendarEvent) -> Void,
        onSelectTask: @escaping (TaskItem) -> Void,
        onSavePending: @escaping () -> Void = {},
        onMoreOptionsPending: @escaping () -> Void = {}
    ) {
        self.store = store
        self.days = days
        self.occurrences = occurrences
        self.nowReference = nowReference
        self._pendingCreation = pendingCreation
        self.onCreateSlot = onCreateSlot
        self.onSelectEvent = onSelectEvent
        self.onSelectTask = onSelectTask
        self.onSavePending = onSavePending
        self.onMoreOptionsPending = onMoreOptionsPending
    }

    public var body: some View {
        let cal = Calendar.current
        let gridLine = HarborTheme.border(colorScheme)
        let panelBg = HarborTheme.panelBackground(colorScheme)
        let gcalAccent = Color(red: 0.102, green: 0.451, blue: 0.910) // #1A73E8
        let currentTimeRed = Color(red: 0.918, green: 0.263, blue: 0.208) // #EA4335
        let scrollbarInset = (measuredHeaderWidth > 0 && measuredScrollColumnsWidth > 0)
            ? max(0, (measuredHeaderWidth - gutterWidth) - measuredScrollColumnsWidth)
            : 0

        ZStack {
            VStack(spacing: 0) {
                // Day header row — locked to the exact width of scrollable day columns
                HStack(alignment: .bottom, spacing: 0) {
                    Text(shortTimeZoneLabel)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: gutterWidth - tickWidth - 6, alignment: .trailing)
                        .padding(.trailing, tickWidth + 6)
                        .padding(.bottom, 6)
                        .frame(width: gutterWidth, alignment: .trailing)

                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                            let isToday = cal.isDate(day, inSameDayAs: nowReference)
                            VStack(spacing: 3) {
                                Text(HarborTheme.weekdayShortFormatter.string(from: day).uppercased())
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .tracking(0.6)
                                    .foregroundStyle(isToday ? gcalAccent : Color.secondary)

                                Text("\(cal.component(.day, from: day))")
                                    .font(.system(size: 21, weight: .regular).monospacedDigit())
                                    .foregroundStyle(isToday ? Color.white : Color.primary.opacity(0.90))
                                    .frame(width: 36, height: 36)
                                    .background(isToday ? gcalAccent : Color.clear, in: Circle())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                            .padding(.bottom, 6)
                            .overlay(alignment: .bottomLeading) {
                                Rectangle()
                                    .fill(gridLine)
                                    .frame(width: 1, height: hasAllDayOrTaskRow ? 18 : 16)
                            }
                        }
                    }

                    if scrollbarInset > 0.5 {
                        Color.clear.frame(width: scrollbarInset, height: 1)
                    }
                }
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(key: CalendarHeaderWidthKey.self, value: geo.size.width)
                    }
                )
                .background(panelBg)
                .fixedSize(horizontal: false, vertical: true)

                // Compact All-day & scheduled task row with full-height column dividers
                if hasAllDayOrTaskRow {
                    HStack(alignment: .top, spacing: 0) {
                        Color.clear
                            .frame(width: gutterWidth, height: 1)

                        HStack(alignment: .top, spacing: 0) {
                            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                                let items = allDayRowItems(for: day)
                                let visibleCount = expandedAllDay ? items.count : min(items.count, maxCollapsedAllDayItems)
                                let hiddenCount = items.count - visibleCount

                                VStack(alignment: .leading, spacing: 2) {
                                    ForEach(items.prefix(visibleCount)) { item in
                                        switch item {
                                        case .event(let occ):
                                            allDayPill(occ)
                                        case .task(let task, let isDeadline):
                                            taskPill(task, isDeadline: isDeadline)
                                        }
                                    }
                                    if hiddenCount > 0 {
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.14)) {
                                                expandedAllDay = true
                                            }
                                        } label: {
                                            Text("+\(hiddenCount) more")
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1.5)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                        .buttonStyle(.plain)
                                    } else if expandedAllDay && items.count > maxCollapsedAllDayItems {
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.14)) {
                                                expandedAllDay = false
                                            }
                                        } label: {
                                            Text("Show less")
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1.5)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 2)
                                .padding(.top, 2)
                                .padding(.bottom, 4)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            }
                        }
                        .overlay {
                            GeometryReader { stripGeo in
                                let colWidth = stripGeo.size.width / CGFloat(max(1, days.count))
                                ForEach(0..<days.count, id: \.self) { idx in
                                    Rectangle()
                                        .fill(gridLine)
                                        .frame(width: 1, height: stripGeo.size.height)
                                        .offset(x: CGFloat(idx) * colWidth)
                                }
                            }
                            .allowsHitTesting(false)
                        }

                        if scrollbarInset > 0.5 {
                            Color.clear.frame(width: scrollbarInset, height: 1)
                        }
                    }
                    .background(panelBg)
                    .fixedSize(horizontal: false, vertical: true)
                }

                Rectangle()
                    .fill(gridLine)
                    .frame(height: 1)

                // Scrollable hourly grid
                ScrollViewReader { proxy in
                    ScrollView {
                        HStack(alignment: .top, spacing: 0) {
                            // Hour gutter — string scroll anchors avoid ForEach Int ID collision
                            VStack(spacing: 0) {
                                ForEach(0..<24, id: \.self) { hour in
                                    VStack(spacing: 0) {
                                        Color.clear
                                            .frame(width: gutterWidth, height: hourHeight * 0.65)
                                            .id(hour == 0 ? "scroll-0" : "scroll-top-\(hour)")
                                        Color.clear
                                            .frame(width: gutterWidth, height: hourHeight * 0.35)
                                            .id(hour < 23 ? "scroll-\(hour + 1)" : "scroll-end")
                                    }
                                    .frame(width: gutterWidth, height: hourHeight)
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

                            // Day columns (exact equal width via GeometryReader, reported to header)
                            GeometryReader { geo in
                                let colWidth = geo.size.width / CGFloat(max(1, days.count))
                                ZStack(alignment: .topLeading) {
                                    panelBg

                                    ForEach(0..<24, id: \.self) { hour in
                                        Rectangle()
                                            .fill(gridLine)
                                            .frame(width: geo.size.width, height: 1)
                                            .offset(y: CGFloat(hour) * hourHeight)
                                    }

                                    ForEach(Array(days.enumerated()), id: \.offset) { idx, day in
                                        ZStack(alignment: .topLeading) {
                                            // Full-height left border at exact x = 0 inside column
                                            Rectangle()
                                                .fill(gridLine)
                                                .frame(width: 1, height: hourHeight * 24)

                                            // Click/drag empty slot to open live preview + floating popover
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
                                                                onCreateSlot(s, e, idx)
                                                            }
                                                            dragCreateDayIndex = nil
                                                        }
                                                )

                                            // Active drag-to-select preview
                                            if dragCreateDayIndex == idx {
                                                let topMin = min(dragCreateStartMinute, dragCreateCurrentMinute)
                                                let bottomMin = max(topMin + 15, max(dragCreateStartMinute, dragCreateCurrentMinute))
                                                let previewColor = eventTileColor(store.activeCategories.first.map { Color(harborHex: $0.colorHex) } ?? gcalAccent)
                                                RoundedRectangle(cornerRadius: 4)
                                                    .fill(previewColor)
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 4)
                                                            .strokeBorder(panelBg, lineWidth: 1)
                                                    )
                                                    .frame(width: max(12, colWidth - 6), height: CGFloat(bottomMin - topMin) / 60.0 * hourHeight)
                                                    .offset(x: 2, y: CGFloat(topMin) / 60.0 * hourHeight)
                                                    .zIndex(5)
                                            }

                                            // Committed event blocks
                                            let positioned = CalendarLayout.layoutDayEvents(occurrences, day: day, calendar: cal)
                                            ForEach(positioned) { item in
                                                eventBlock(item, day: day, colWidth: colWidth, panelBg: panelBg)
                                            }

                                            // Live "(No title)" preview block for floating QuickEventPopover
                                            if let pending = pendingCreation, cal.isDate(pending.startAt, inSameDayAs: day) {
                                                previewTile(pending, day: day, colWidth: colWidth, panelBg: panelBg, calendar: cal)
                                            }

                                            // Current time indicator
                                            if cal.isDate(day, inSameDayAs: nowReference) {
                                                let comps = cal.dateComponents([.hour, .minute], from: nowReference)
                                                let frac = Double(comps.hour ?? 0) + Double(comps.minute ?? 0) / 60.0
                                                Rectangle()
                                                    .fill(currentTimeRed)
                                                    .frame(width: colWidth, height: 2)
                                                    .position(x: colWidth / 2, y: CGFloat(frac) * hourHeight)
                                                    .zIndex(1.5)

                                                Circle()
                                                    .fill(currentTimeRed)
                                                    .frame(width: 10, height: 10)
                                                    .position(x: 0.5, y: CGFloat(frac) * hourHeight)
                                                    .zIndex(8)
                                            }
                                        }
                                        .frame(width: colWidth, height: hourHeight * 24)
                                        .offset(x: CGFloat(idx) * colWidth)
                                    }
                                }
                                .preference(key: CalendarScrollColumnsWidthKey.self, value: geo.size.width)
                            }
                            .frame(height: hourHeight * 24)
                        }
                        .padding(.top, gridTopPadding)
                        .padding(.bottom, 12)
                        .background(panelBg)
                    }
                    .clipped()
                    .background(panelBg)
                    .onAppear {
                        proxy.scrollTo("scroll-\(store.settings.calendarScrollHour)", anchor: .top)
                    }
                    .onChange(of: store.settings.calendarScrollHour) { _, target in
                        proxy.scrollTo("scroll-\(target)", anchor: .top)
                    }
                }
            }
            .onPreferenceChange(CalendarHeaderWidthKey.self) { width in
                if width > 0 && abs(measuredHeaderWidth - width) > 0.25 {
                    measuredHeaderWidth = width
                }
            }
            .onPreferenceChange(CalendarScrollColumnsWidthKey.self) { width in
                if width > 0 && abs(measuredScrollColumnsWidth - width) > 0.25 {
                    measuredScrollColumnsWidth = width
                }
            }

            // Floating Quick-Create Popover using a CRASH-SAFE non-force-unwrapping binding
            if let currentPending = pendingCreation {
                let safeBinding = Binding<PendingSlotCreation>(
                    get: { pendingCreation ?? currentPending },
                    set: { newValue in
                        if pendingCreation != nil {
                            pendingCreation = newValue
                        }
                    }
                )
                GeometryReader { overlayGeo in
                    let placeOnLeft = currentPending.dayIndex >= max(1, days.count / 2)
                    let xAnchor = placeOnLeft
                        ? max(215, overlayGeo.size.width * 0.34)
                        : min(overlayGeo.size.width - 215, overlayGeo.size.width * 0.62)

                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            pendingCreation = nil
                        }

                    QuickEventPopover(
                        store: store,
                        pending: safeBinding,
                        onSave: onSavePending,
                        onMoreOptions: onMoreOptionsPending,
                        onCancel: { pendingCreation = nil }
                    )
                    .position(
                        x: xAnchor,
                        y: min(max(240, overlayGeo.size.height * 0.46), max(240, overlayGeo.size.height - 230))
                    )
                }
                .zIndex(20)
            }
        }
        .background(panelBg)
    }

    // MARK: - Event Tiles (Dark ink on soft-saturated Google Calendar fills + cascade + location)

    private func eventBlock(
        _ item: PositionedEventOccurrence,
        day: Date,
        colWidth: CGFloat,
        panelBg: Color
    ) -> some View {
        let event = item.occurrence.event
        let baseColor = HarborTheme.categoryColor(for: event.categoryID, in: store.categoriesByID)
        let fill = eventTileColor(baseColor, isPast: item.occurrence.endAt <= nowReference)
        let inkColor = Color(red: 0.08, green: 0.08, blue: 0.10)

        let usableWidth = colWidth - 4
        let cascade = cascadingFrame(column: item.column, columnCount: item.columnCount, usableWidth: usableWidth)
        let baseY = CGFloat(item.startHour) * hourHeight + 1
        let baseHeight = max(20, CGFloat(item.endHour - item.startHour) * hourHeight - 2)

        let isMoving = movingEventID == event.id
        let isResizing = resizingEventID == event.id
        let displayedHeight = max(20, baseHeight + (isResizing ? resizeDeltaY : 0))
        let linkedTask = event.linkedTaskID.flatMap { store.tasksByID[$0] }
        let trimmedLocation = event.location.trimmingCharacters(in: .whitespacesAndNewlines)

        return ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 3) {
                    if let linkedTask {
                        Button {
                            store.toggleTaskCompletion(id: linkedTask.id)
                        } label: {
                            Image(systemName: linkedTask.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(inkColor.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                    }

                    Text(event.title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(inkColor)
                        .strikethrough(linkedTask?.isCompleted == true)
                        .lineLimit(1)
                }

                if displayedHeight >= 32 {
                    Text(compactTimeRange(start: item.occurrence.startAt, end: item.occurrence.endAt))
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(inkColor.opacity(0.82))
                        .lineLimit(1)
                }

                if displayedHeight >= 48 && !trimmedLocation.isEmpty {
                    Text(trimmedLocation)
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(inkColor.opacity(0.75))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(fill, in: RoundedRectangle(cornerRadius: 4))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(isMoving || isResizing ? Color.white : panelBg, lineWidth: 1)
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
        .frame(width: max(30, cascade.width), height: displayedHeight)
        .offset(
            x: 2 + cascade.x + (isMoving ? moveOffset.width : 0),
            y: baseY + (isMoving ? moveOffset.height : 0)
        )
        .zIndex(isMoving || isResizing ? 12 : Double(2 + item.column))
    }

    private func previewTile(
        _ pending: PendingSlotCreation,
        day: Date,
        colWidth: CGFloat,
        panelBg: Color,
        calendar: Calendar
    ) -> some View {
        let dayStart = calendar.startOfDay(for: day)
        let startHours = max(0, pending.startAt.timeIntervalSince(dayStart) / 3600.0)
        let endHours = min(24, max(startHours + 0.5, pending.endAt.timeIntervalSince(dayStart) / 3600.0))
        let baseColor = HarborTheme.categoryColor(for: pending.categoryID, in: store.categoriesByID)
        let fill = eventTileColor(baseColor, isPast: false)
        let inkColor = Color(red: 0.08, green: 0.08, blue: 0.10)
        let titleText = pending.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "(No title)" : pending.title

        return VStack(alignment: .leading, spacing: 2) {
            Text(titleText)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(inkColor)
                .lineLimit(1)
            if pending.kind == .event {
                Text(compactTimeRange(start: pending.startAt, end: pending.endAt))
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(inkColor.opacity(0.8))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .frame(width: max(30, colWidth - 6), height: max(26, CGFloat(endHours - startHours) * hourHeight - 2), alignment: .topLeading)
        .background(fill, in: RoundedRectangle(cornerRadius: 4))
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(panelBg, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 8, y: 3)
        .offset(x: 2, y: CGFloat(startHours) * hourHeight + 1)
        .zIndex(15)
    }

    private func cascadingFrame(column: Int, columnCount: Int, usableWidth: CGFloat) -> (x: CGFloat, width: CGFloat) {
        if columnCount <= 1 {
            return (0, usableWidth)
        }
        if columnCount == 2 {
            let step = usableWidth * 0.36
            let width = usableWidth - step
            return (CGFloat(column) * step, width)
        }
        let step = (usableWidth * 0.60) / CGFloat(columnCount - 1)
        let width = usableWidth - step * CGFloat(columnCount - 1)
        return (CGFloat(column) * step, max(usableWidth * 0.42, width))
    }

    private func allDayPill(_ occ: CalendarEventOccurrence) -> some View {
        let baseColor = HarborTheme.categoryColor(for: occ.event.categoryID, in: store.categoriesByID)
        let fill = eventTileColor(baseColor, isPast: false)
        let inkColor = Color(red: 0.08, green: 0.08, blue: 0.10)
        return Button {
            onSelectEvent(occ.event)
        } label: {
            Text(occ.event.title)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill, in: RoundedRectangle(cornerRadius: 4))
                .foregroundStyle(inkColor)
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
                    .foregroundStyle(.primary.opacity(0.88))
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
    }

    private func eventTileColor(_ base: Color, isPast: Bool = false) -> Color {
        let mixAmount: CGFloat = colorScheme == .dark ? (isPast ? 0.14 : 0.24) : (isPast ? 0.42 : 0.28)
        let nsBase = NSColor(base).usingColorSpace(.sRGB) ?? .systemBlue
        let blended = nsBase.blended(withFraction: mixAmount, of: .white) ?? nsBase
        return Color(nsColor: isPast ? blended.withAlphaComponent(0.78) : blended)
    }

    private var shortTimeZoneLabel: String {
        let abbr = TimeZone.current.abbreviation(for: nowReference) ?? ""
        switch abbr {
        case "PST", "PDT": return "PT"
        case "EST", "EDT": return "ET"
        case "CST", "CDT": return "CT"
        case "MST", "MDT": return "MT"
        default: return abbr.isEmpty ? "GMT" : abbr
        }
    }

    private func compactTimeRange(start: Date, end: Date) -> String {
        let cal = Calendar.current
        let startHour = cal.component(.hour, from: start)
        let endHour = cal.component(.hour, from: end)
        let sameMeridiem = (startHour < 12) == (endHour < 12)
        let s = shortSingleTime(start, includeMeridiem: !sameMeridiem, calendar: cal)
        let e = shortSingleTime(end, includeMeridiem: true, calendar: cal)
        return "\(s) – \(e)"
    }

    private func shortSingleTime(_ date: Date, includeMeridiem: Bool, calendar: Calendar) -> String {
        let h24 = calendar.component(.hour, from: date)
        let m = calendar.component(.minute, from: date)
        let h12 = h24 % 12 == 0 ? 12 : h24 % 12
        let meridiem = includeMeridiem ? (h24 < 12 ? "am" : "pm") : ""
        if m == 0 {
            return "\(h12)\(meridiem)"
        }
        return String(format: "%d:%02d%@", h12, m, meridiem)
    }

    private var hasAllDayOrTaskRow: Bool {
        days.contains { day in
            !allDayOccurrences(for: day).isEmpty || !dayTasks(for: day).isEmpty
        }
    }

    private enum AllDayRowItem: Identifiable {
        case event(CalendarEventOccurrence)
        case task(TaskItem, isDeadline: Bool)

        var id: String {
            switch self {
            case .event(let occ): return "event_\(occ.id)"
            case .task(let task, let isDeadline): return "task_\(task.id.uuidString)_\(isDeadline)"
            }
        }
    }

    private func allDayRowItems(for day: Date) -> [AllDayRowItem] {
        var result: [AllDayRowItem] = allDayOccurrences(for: day).map { .event($0) }
        result.append(contentsOf: dayTasks(for: day).map { .task($0.task, isDeadline: $0.isDeadline) })
        return result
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

private struct CalendarHeaderWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

private struct CalendarScrollColumnsWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}
