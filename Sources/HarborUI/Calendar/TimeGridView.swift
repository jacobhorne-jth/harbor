import SwiftUI
import HarborCore

public struct TimeGridView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public let days: [Date]
    public let occurrences: [CalendarEventOccurrence]
    public var specialDays: [CalendarSpecialDay] = []
    public var nowReference: Date = Date()
    @Binding public var pendingCreation: PendingSlotCreation?
    public let onCreateSlot: (Date, Date, Int) -> Void
    public let onSelectEvent: (CalendarEvent) -> Void
    public let onSelectTask: (TaskItem) -> Void
    public var onSelectBirthday: (() -> Void)? = nil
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
    @State private var lastCreateSnapMinute: Int? = nil

    @State private var hoveredEventID: UUID? = nil
    @State private var selectedEventID: UUID? = nil
    @State private var hoveredResizeEventID: UUID? = nil

    @State private var movingEventID: UUID? = nil
    @State private var moveOffset: CGSize = .zero
    @State private var lastDragSnapKey: String? = nil

    @State private var resizingEventID: UUID? = nil
    @State private var resizingEdge: ResizeEdge = .bottom
    @State private var resizeDeltaY: CGFloat = 0
    @State private var lastResizeSnapMinute: Int? = nil

    @State private var draggingPendingOffset: CGSize = .zero
    @State private var isDraggingPending: Bool = false
    @State private var pendingResizeEdge: ResizeEdge? = nil
    @State private var pendingResizeDeltaY: CGFloat = 0
    @State private var hoveredPendingResize: ResizeEdge? = nil

    @State private var expandedAllDay: Bool = false
    @State private var measuredHeaderWidth: CGFloat = 0
    @State private var measuredScrollColumnsWidth: CGFloat = 0

    private enum ResizeEdge {
        case top
        case bottom
    }

    public init(
        store: HarborStore,
        days: [Date],
        occurrences: [CalendarEventOccurrence],
        specialDays: [CalendarSpecialDay] = [],
        nowReference: Date = Date(),
        pendingCreation: Binding<PendingSlotCreation?> = .constant(nil),
        onCreateSlot: @escaping (Date, Date, Int) -> Void,
        onSelectEvent: @escaping (CalendarEvent) -> Void,
        onSelectTask: @escaping (TaskItem) -> Void,
        onSelectBirthday: (() -> Void)? = nil,
        onSavePending: @escaping () -> Void = {},
        onMoreOptionsPending: @escaping () -> Void = {}
    ) {
        self.store = store
        self.days = days
        self.occurrences = occurrences
        self.specialDays = specialDays
        self.nowReference = nowReference
        self._pendingCreation = pendingCreation
        self.onCreateSlot = onCreateSlot
        self.onSelectEvent = onSelectEvent
        self.onSelectTask = onSelectTask
        self.onSelectBirthday = onSelectBirthday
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
                    Color.clear
                        .frame(width: gutterWidth, height: 1)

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
                        }
                    }
                    .overlay {
                        GeometryReader { hdrGeo in
                            let colWidth = hdrGeo.size.width / CGFloat(max(1, days.count))
                            let tickH: CGFloat = hasAllDayOrTaskRow ? 18 : 16
                            ForEach(0..<days.count, id: \.self) { idx in
                                Rectangle()
                                    .fill(gridLine)
                                    .frame(width: 1, height: tickH)
                                    .offset(x: CGFloat(idx) * colWidth, y: hdrGeo.size.height - tickH)
                            }
                        }
                        .allowsHitTesting(false)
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
                                        case .special(let special):
                                            specialDayPill(special)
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
                                            y: CGFloat(hour) * hourHeight + 0.5
                                        )
                                }
                            }
                            .frame(width: gutterWidth, height: hourHeight * 24)

                            // Day columns (exact equal width via GeometryReader, reported to header)
                            GeometryReader { geo in
                                let colWidth = geo.size.width / CGFloat(max(1, days.count))
                                ZStack(alignment: .topLeading) {
                                    Color.clear

                                    ForEach(Array(days.enumerated()), id: \.offset) { idx, day in
                                        let colHasMovingEvent = movingEventID.flatMap { mid in
                                            occurrences.first(where: { $0.event.id == mid })?.event
                                        }.map { cal.isDate($0.startAt, inSameDayAs: day) } ?? false
                                        let colHasResizingEvent = resizingEventID.flatMap { rid in
                                            occurrences.first(where: { $0.event.id == rid })?.event
                                        }.map { cal.isDate($0.startAt, inSameDayAs: day) } ?? false
                                        let colHasActivePending = pendingCreation.map { cal.isDate($0.startAt, inSameDayAs: day) } ?? false
                                        let elevateColumn = colHasMovingEvent || colHasResizingEvent || colHasActivePending

                                        ZStack(alignment: .topLeading) {
                                            // Full-height left border at exact x = 0 inside column
                                            Rectangle()
                                                .fill(gridLine)
                                                .frame(width: 1, height: hourHeight * 24)

                                            // Click/drag empty slot to open live preview + floating popover
                                            Color.clear
                                                .contentShape(Rectangle())
                                                .onTapGesture { location in
                                                    let minM = snappedMinutes(y: location.y)
                                                    let endM = min(24 * 60, minM + 60)
                                                    if let s = cal.date(byAdding: .minute, value: minM, to: cal.startOfDay(for: day)),
                                                       let e = cal.date(byAdding: .minute, value: endM, to: cal.startOfDay(for: day)) {
                                                        selectedEventID = nil
                                                        onCreateSlot(s, e, idx)
                                                    }
                                                }
                                                .gesture(
                                                    DragGesture(minimumDistance: 4, coordinateSpace: .named("calendarGrid"))
                                                        .onChanged { value in
                                                            let startMin = snappedMinutes(y: value.startLocation.y)
                                                            let curMin = snappedMinutes(y: value.location.y)
                                                            if dragCreateDayIndex != idx || lastCreateSnapMinute != curMin {
                                                                if lastCreateSnapMinute != nil {
                                                                    HarborTheme.performSnapHaptic()
                                                                }
                                                                lastCreateSnapMinute = curMin
                                                            }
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
                                                                selectedEventID = nil
                                                                onCreateSlot(s, e, idx)
                                                            }
                                                            withAnimation(.easeOut(duration: 0.14)) {
                                                                dragCreateDayIndex = nil
                                                                lastCreateSnapMinute = nil
                                                            }
                                                        }
                                                )

                                            // Active drag-to-select draft event (styled like a real calendar event)
                                            if dragCreateDayIndex == idx {
                                                let topMin = min(dragCreateStartMinute, dragCreateCurrentMinute)
                                                let bottomMin = max(topMin + 15, max(dragCreateStartMinute, dragCreateCurrentMinute))
                                                let draftCategoryID = store.activeCategories.first?.id
                                                let draftFill = HarborTheme.eventFillColor(for: draftCategoryID, in: store.categoriesByID, colorScheme: colorScheme)
                                                let draftInk = HarborTheme.contrastingInk(on: draftFill)
                                                let startD = cal.date(byAdding: .minute, value: topMin, to: cal.startOfDay(for: day)) ?? day
                                                let endD = cal.date(byAdding: .minute, value: bottomMin, to: cal.startOfDay(for: day)) ?? day
                                                let draftHeight = max(24, CGFloat(bottomMin - topMin) / 60.0 * hourHeight - 2)

                                                VStack(alignment: .leading, spacing: 1.5) {
                                                    Text("(No title)")
                                                        .font(.system(size: 11.5, weight: .semibold))
                                                        .foregroundStyle(draftInk)
                                                        .lineLimit(1)
                                                    if draftHeight >= 32 {
                                                        Text(compactTimeRange(start: startD, end: endD))
                                                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                                                            .foregroundStyle(draftInk.opacity(0.88))
                                                            .lineLimit(1)
                                                    }
                                                    Spacer(minLength: 0)
                                                }
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 4)
                                                .frame(width: max(20, colWidth - 4), height: draftHeight, alignment: .topLeading)
                                                .background(draftFill, in: RoundedRectangle(cornerRadius: 5))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 5)
                                                        .strokeBorder(Color.white.opacity(0.85), lineWidth: 1.5)
                                                )
                                                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.36 : 0.16), radius: 8, y: 3)
                                                .offset(x: 2, y: CGFloat(topMin) / 60.0 * hourHeight + 1)
                                                .zIndex(14)
                                            }

                                            // Snapped target ghost when dragging an existing event across slots
                                            if let movingID = movingEventID,
                                               let movingEvent = occurrences.first(where: { $0.event.id == movingID })?.event,
                                               !movingEvent.isAllDay {
                                                let dayShift = days.count > 1 ? Int((moveOffset.width / max(1, colWidth)).rounded()) : 0
                                                let minuteShift = Int(((Double(moveOffset.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
                                                if let shiftedStart = cal.date(byAdding: .day, value: dayShift, to: movingEvent.startAt),
                                                   let snappedStart = cal.date(byAdding: .minute, value: minuteShift, to: shiftedStart),
                                                   cal.isDate(snappedStart, inSameDayAs: day) {
                                                    let duration = max(900, movingEvent.endAt.timeIntervalSince(movingEvent.startAt))
                                                    let dayStart = cal.startOfDay(for: day)
                                                    let startFrac = max(0, snappedStart.timeIntervalSince(dayStart) / 3600.0)
                                                    let ghostHeight = max(22, CGFloat(duration / 3600.0) * hourHeight - 2)
                                                    let ghostColor = HarborTheme.eventCategoryColor(for: movingEvent.categoryID, in: store.categoriesByID)

                                                    RoundedRectangle(cornerRadius: 5)
                                                        .fill(ghostColor.opacity(colorScheme == .dark ? 0.16 : 0.12))
                                                        .overlay(
                                                            RoundedRectangle(cornerRadius: 5)
                                                                .strokeBorder(ghostColor.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                                                        )
                                                        .frame(width: max(20, colWidth - 4), height: ghostHeight)
                                                        .offset(x: 2, y: CGFloat(startFrac) * hourHeight + 1)
                                                        .zIndex(10)
                                                        .allowsHitTesting(false)
                                                }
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
                                        .zIndex(elevateColumn ? 30 : Double(idx))
                                    }
                                }
                                .preference(key: CalendarScrollColumnsWidthKey.self, value: geo.size.width)
                            }
                            .coordinateSpace(name: "calendarGrid")
                            .frame(height: hourHeight * 24)
                        }
                        .background(alignment: .topLeading) {
                            GeometryReader { rowGeo in
                                let tickStart = gutterWidth - tickWidth
                                ForEach(0..<24, id: \.self) { hour in
                                    let startX = hour == 0 ? gutterWidth : tickStart
                                    Rectangle()
                                        .fill(gridLine)
                                        .frame(width: max(0, rowGeo.size.width - startX), height: 1)
                                        .offset(x: startX, y: CGFloat(hour) * hourHeight)
                                }
                            }
                            .allowsHitTesting(false)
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
                            withAnimation(.easeOut(duration: 0.14)) {
                                pendingCreation = nil
                            }
                        }

                    QuickEventPopover(
                        store: store,
                        pending: safeBinding,
                        onSave: onSavePending,
                        onMoreOptions: onMoreOptionsPending,
                        onCancel: {
                            withAnimation(.easeOut(duration: 0.14)) {
                                pendingCreation = nil
                            }
                        }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .position(
                        x: xAnchor,
                        y: min(max(240, overlayGeo.size.height * 0.46), max(240, overlayGeo.size.height - 230))
                    )
                }
                .transition(.opacity)
                .zIndex(20)
            }
        }
        .animation(.easeOut(duration: 0.15), value: pendingCreation != nil)
        .background(panelBg)
    }

    // MARK: - Event Tiles (Vibrant solid category fills, auto-contrasting ink, tactile direct manipulation)

    private func eventBlock(
        _ item: PositionedEventOccurrence,
        day: Date,
        colWidth: CGFloat,
        panelBg: Color
    ) -> some View {
        let cal = Calendar.current
        let event = item.occurrence.event
        let isPast = item.occurrence.endAt <= nowReference
        let isMoving = movingEventID == event.id
        let isResizing = resizingEventID == event.id
        let isResizingTop = isResizing && resizingEdge == .top
        let isResizingBottom = isResizing && resizingEdge == .bottom
        let isHovered = hoveredEventID == event.id
        let isSelected = selectedEventID == event.id

        let baseFill = HarborTheme.eventFillColor(
            for: event.categoryID,
            in: store.categoriesByID,
            colorScheme: colorScheme,
            isPast: isPast && !isMoving && !isResizing
        )
        let inkColor = HarborTheme.contrastingInk(on: baseFill)

        let usableWidth = colWidth - 4
        let cascade = cascadingFrame(column: item.column, columnCount: item.columnCount, usableWidth: usableWidth)
        let baseY = CGFloat(item.startHour) * hourHeight + 1
        let baseHeight = max(22, CGFloat(item.endHour - item.startHour) * hourHeight - 2)

        // Compute snapped live display range & frame during drag / top-resize / bottom-resize
        let snappedResizeMinutes = isResizing
            ? Int(((Double(resizeDeltaY) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
            : 0
        let clampedTopDelta = isResizingTop ? min(baseHeight - 22, resizeDeltaY) : 0
        let displayedY = baseY + (isMoving ? moveOffset.height : clampedTopDelta)
        let displayedHeight = isResizingTop
            ? max(22, baseHeight - clampedTopDelta)
            : (isResizingBottom ? max(22, baseHeight + resizeDeltaY) : baseHeight)

        let displayedStart: Date
        let displayedEnd: Date
        if isMoving {
            let dayShift = days.count > 1 ? Int((moveOffset.width / max(1, colWidth)).rounded()) : 0
            let minuteShift = Int(((Double(moveOffset.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
            let duration = max(900, item.occurrence.endAt.timeIntervalSince(item.occurrence.startAt))
            let shifted = cal.date(byAdding: .day, value: dayShift, to: item.occurrence.startAt) ?? item.occurrence.startAt
            displayedStart = cal.date(byAdding: .minute, value: minuteShift, to: shifted) ?? item.occurrence.startAt
            displayedEnd = displayedStart.addingTimeInterval(duration)
        } else if isResizingTop {
            displayedEnd = item.occurrence.endAt
            displayedStart = min(displayedEnd.addingTimeInterval(-900), item.occurrence.startAt.addingTimeInterval(TimeInterval(snappedResizeMinutes * 60)))
        } else if isResizingBottom {
            displayedStart = item.occurrence.startAt
            displayedEnd = max(displayedStart.addingTimeInterval(900), item.occurrence.endAt.addingTimeInterval(TimeInterval(snappedResizeMinutes * 60)))
        } else {
            displayedStart = item.occurrence.startAt
            displayedEnd = item.occurrence.endAt
        }

        let linkedTask = event.linkedTaskID.flatMap { store.tasksByID[$0] }
        let trimmedLocation = event.location.trimmingCharacters(in: .whitespacesAndNewlines)
        let borderColor: Color = (isMoving || isResizing)
            ? Color.white.opacity(0.92)
            : (isSelected ? inkColor.opacity(0.85) : (isHovered ? inkColor.opacity(0.35) : panelBg))
        let borderWidth: CGFloat = (isMoving || isResizing || isSelected) ? 1.5 : 1

        return ZStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 4) {
                    if let linkedTask {
                        Button {
                            store.toggleTaskCompletion(id: linkedTask.id)
                        } label: {
                            Image(systemName: linkedTask.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(inkColor.opacity(0.9))
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)
                    }

                    Text(event.title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(inkColor)
                        .strikethrough(linkedTask?.isCompleted == true)
                        .lineLimit(1)
                }

                if displayedHeight >= 32 {
                    Text(compactTimeRange(start: displayedStart, end: displayedEnd))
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
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(baseFill)
                    .brightness(isHovered && !isMoving && !isResizing ? (colorScheme == .dark ? 0.05 : -0.04) : 0)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(borderColor, lineWidth: borderWidth)
            )
            .shadow(
                color: Color.black.opacity(
                    isMoving || isResizing ? (colorScheme == .dark ? 0.45 : 0.22)
                        : (isSelected ? 0.16 : (isHovered ? 0.12 : 0.0))
                ),
                radius: isMoving || isResizing ? 10 : (isSelected ? 5 : 3),
                y: isMoving || isResizing ? 4 : 1.5
            )
            .contentShape(Rectangle())
            .modifier(EventBodyCursorModifier(isDragging: isMoving))
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.12)) {
                    hoveredEventID = hovering ? event.id : (hoveredEventID == event.id ? nil : hoveredEventID)
                }
            }
            .onTapGesture {
                withAnimation(.easeOut(duration: 0.14)) {
                    selectedEventID = event.id
                }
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
            .highPriorityGesture(
                DragGesture(minimumDistance: 3, coordinateSpace: .named("calendarGrid"))
                    .onChanged { value in
                        if movingEventID != event.id {
                            movingEventID = event.id
                            selectedEventID = event.id
                        }
                        moveOffset = value.translation
                        let dayShift = days.count > 1 ? Int((value.translation.width / max(1, colWidth)).rounded()) : 0
                        let minuteShift = Int(((Double(value.translation.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
                        let snapKey = "\(dayShift):\(minuteShift)"
                        if lastDragSnapKey != snapKey {
                            if lastDragSnapKey != nil {
                                HarborTheme.performSnapHaptic()
                            }
                            lastDragSnapKey = snapKey
                        }
                    }
                    .onEnded { value in
                        withAnimation(.spring(duration: 0.18, bounce: 0.12)) {
                            rescheduleEvent(event, byTranslation: value.translation, colWidth: colWidth)
                            movingEventID = nil
                            moveOffset = .zero
                            lastDragSnapKey = nil
                        }
                    }
            )

            // Invisible top resize hit zone (keeps native resize cursor and drag gesture)
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: 8)
                    .contentShape(Rectangle())
                    .harborResizeCursor(top: true)
                    .onHover { hovering in
                        hoveredResizeEventID = hovering ? event.id : (hoveredResizeEventID == event.id ? nil : hoveredResizeEventID)
                    }
                .highPriorityGesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .named("calendarGrid"))
                        .onChanged { value in
                            if resizingEventID != event.id || resizingEdge != .top {
                                resizingEventID = event.id
                                resizingEdge = .top
                                selectedEventID = event.id
                            }
                            resizeDeltaY = value.translation.height
                            let deltaMinutes = Int(((Double(value.translation.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
                            if lastResizeSnapMinute != deltaMinutes {
                                if lastResizeSnapMinute != nil {
                                    HarborTheme.performSnapHaptic()
                                }
                                lastResizeSnapMinute = deltaMinutes
                            }
                        }
                        .onEnded { value in
                            withAnimation(.spring(duration: 0.18, bounce: 0.1)) {
                                resizeEventTop(event, deltaY: value.translation.height)
                                resizingEventID = nil
                                resizeDeltaY = 0
                                lastResizeSnapMinute = nil
                            }
                        }
                )

                Spacer(minLength: 0)

                // Invisible bottom resize hit zone
                Color.clear
                    .frame(height: 8)
                    .contentShape(Rectangle())
                    .harborResizeCursor(top: false)
                    .onHover { hovering in
                        hoveredResizeEventID = hovering ? event.id : (hoveredResizeEventID == event.id ? nil : hoveredResizeEventID)
                    }
                .highPriorityGesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .named("calendarGrid"))
                        .onChanged { value in
                            if resizingEventID != event.id || resizingEdge != .bottom {
                                resizingEventID = event.id
                                resizingEdge = .bottom
                                selectedEventID = event.id
                            }
                            resizeDeltaY = value.translation.height
                            let deltaMinutes = Int(((Double(value.translation.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
                            if lastResizeSnapMinute != deltaMinutes {
                                if lastResizeSnapMinute != nil {
                                    HarborTheme.performSnapHaptic()
                                }
                                lastResizeSnapMinute = deltaMinutes
                            }
                        }
                        .onEnded { value in
                            withAnimation(.spring(duration: 0.18, bounce: 0.1)) {
                                resizeEvent(event, deltaY: value.translation.height)
                                resizingEventID = nil
                                resizeDeltaY = 0
                                lastResizeSnapMinute = nil
                            }
                        }
                )
            }
        }
        .scaleEffect(isMoving ? 1.015 : 1.0)
        .frame(width: max(30, cascade.width), height: displayedHeight)
        .offset(
            x: 2 + cascade.x + (isMoving ? moveOffset.width : 0),
            y: displayedY
        )
        .zIndex(isMoving || isResizing ? 16 : (isSelected ? 11 : (isHovered ? 10 : Double(2 + item.column))))
        .animation(.easeOut(duration: 0.12), value: isHovered)
    }

    private func previewTile(
        _ pending: PendingSlotCreation,
        day: Date,
        colWidth: CGFloat,
        panelBg: Color,
        calendar: Calendar
    ) -> some View {
        let dayStart = calendar.startOfDay(for: day)
        let baseStartHours = max(0, pending.startAt.timeIntervalSince(dayStart) / 3600.0)
        let baseEndHours = min(24, max(baseStartHours + 0.5, pending.endAt.timeIntervalSince(dayStart) / 3600.0))
        let baseY = CGFloat(baseStartHours) * hourHeight + 1
        let baseHeight = max(26, CGFloat(baseEndHours - baseStartHours) * hourHeight - 2)

        let snappedPendingMinutes = Int(((Double(pendingResizeDeltaY) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
        let isResizingTop = pendingResizeEdge == .top
        let isResizingBottom = pendingResizeEdge == .bottom
        let isResizing = isResizingTop || isResizingBottom

        let displayedY: CGFloat = {
            if isResizingTop {
                let raw = baseY + pendingResizeDeltaY
                let maxY = baseY + baseHeight - 24
                return max(0, min(maxY, raw))
            }
            return baseY + draggingPendingOffset.height
        }()

        let displayedHeight: CGFloat = {
            if isResizingTop {
                return max(24, (baseY + baseHeight) - displayedY)
            }
            if isResizingBottom {
                return max(24, baseHeight + pendingResizeDeltaY)
            }
            return baseHeight
        }()

        let displayedStart: Date = {
            if isResizingTop {
                return min(pending.endAt.addingTimeInterval(-900), pending.startAt.addingTimeInterval(TimeInterval(snappedPendingMinutes * 60)))
            }
            if isDraggingPending {
                let dayShift = days.count > 1 ? Int((draggingPendingOffset.width / max(1, colWidth)).rounded()) : 0
                let minuteShift = Int(((Double(draggingPendingOffset.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
                let shifted = calendar.date(byAdding: .day, value: dayShift, to: pending.startAt) ?? pending.startAt
                return calendar.date(byAdding: .minute, value: minuteShift, to: shifted) ?? pending.startAt
            }
            return pending.startAt
        }()

        let displayedEnd: Date = {
            if isResizingBottom {
                return max(pending.startAt.addingTimeInterval(900), pending.endAt.addingTimeInterval(TimeInterval(snappedPendingMinutes * 60)))
            }
            if isDraggingPending {
                return displayedStart.addingTimeInterval(max(900, pending.endAt.timeIntervalSince(pending.startAt)))
            }
            return pending.endAt
        }()

        let fill = HarborTheme.eventFillColor(for: pending.categoryID, in: store.categoriesByID, colorScheme: colorScheme)
        let inkColor = HarborTheme.contrastingInk(on: fill)
        let titleText = pending.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "(No title)" : pending.title

        return ZStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 1.5) {
                Text(titleText)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(inkColor)
                    .lineLimit(1)
                if pending.kind == .event {
                    Text(compactTimeRange(start: displayedStart, end: displayedEnd))
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(inkColor.opacity(0.84))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(fill, in: RoundedRectangle(cornerRadius: 5))
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(inkColor.opacity(isDraggingPending || isResizing ? 0.78 : 0.45), lineWidth: 1.25)
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.18), radius: 10, y: 4)
            .contentShape(Rectangle())
            .modifier(EventBodyCursorModifier(isDragging: isDraggingPending))
            .highPriorityGesture(
                DragGesture(minimumDistance: 3, coordinateSpace: .named("calendarGrid"))
                    .onChanged { value in
                        isDraggingPending = true
                        draggingPendingOffset = value.translation
                    }
                    .onEnded { value in
                        if var current = pendingCreation {
                            let dayShift = days.count > 1 ? Int((value.translation.width / max(1, colWidth)).rounded()) : 0
                            let minuteShift = Int(((Double(value.translation.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
                            if let shiftedStart = calendar.date(byAdding: .day, value: dayShift, to: current.startAt),
                               let finalStart = calendar.date(byAdding: .minute, value: minuteShift, to: shiftedStart) {
                                let duration = max(900, current.endAt.timeIntervalSince(current.startAt))
                                current.startAt = finalStart
                                current.endAt = finalStart.addingTimeInterval(duration)
                                current.dayIndex = max(0, min(days.count - 1, current.dayIndex + dayShift))
                                pendingCreation = current
                                HarborTheme.performSnapHaptic()
                            }
                        }
                        withAnimation(.spring(duration: 0.16, bounce: 0.1)) {
                            isDraggingPending = false
                            draggingPendingOffset = .zero
                        }
                    }
            )

            // Invisible draft top + bottom resize hit zones (keeps native resize cursors)
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: 8)
                    .contentShape(Rectangle())
                    .harborResizeCursor(top: true)
                    .onHover { hovering in
                        hoveredPendingResize = hovering ? .top : (hoveredPendingResize == .top ? nil : hoveredPendingResize)
                    }
                .highPriorityGesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .named("calendarGrid"))
                        .onChanged { value in
                            pendingResizeEdge = .top
                            pendingResizeDeltaY = value.translation.height
                        }
                        .onEnded { value in
                            if var current = pendingCreation {
                                let deltaMin = Int(((Double(value.translation.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
                                let newStart = min(current.endAt.addingTimeInterval(-900), current.startAt.addingTimeInterval(TimeInterval(deltaMin * 60)))
                                current.startAt = newStart
                                pendingCreation = current
                                HarborTheme.performSnapHaptic()
                            }
                            withAnimation(.spring(duration: 0.16, bounce: 0.1)) {
                                pendingResizeEdge = nil
                                pendingResizeDeltaY = 0
                            }
                        }
                )

                Spacer(minLength: 0)

                Color.clear
                    .frame(height: 8)
                    .contentShape(Rectangle())
                    .harborResizeCursor(top: false)
                    .onHover { hovering in
                        hoveredPendingResize = hovering ? .bottom : (hoveredPendingResize == .bottom ? nil : hoveredPendingResize)
                    }
                .highPriorityGesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .named("calendarGrid"))
                        .onChanged { value in
                            pendingResizeEdge = .bottom
                            pendingResizeDeltaY = value.translation.height
                        }
                        .onEnded { value in
                            if var current = pendingCreation {
                                let deltaMin = Int(((Double(value.translation.height) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
                                let newEnd = max(current.startAt.addingTimeInterval(900), current.endAt.addingTimeInterval(TimeInterval(deltaMin * 60)))
                                current.endAt = newEnd
                                pendingCreation = current
                                HarborTheme.performSnapHaptic()
                            }
                            withAnimation(.spring(duration: 0.16, bounce: 0.1)) {
                                pendingResizeEdge = nil
                                pendingResizeDeltaY = 0
                            }
                        }
                )
            }
        }
        .scaleEffect(isDraggingPending ? 1.015 : 1.0)
        .frame(width: max(30, colWidth - 4), height: displayedHeight)
        .offset(x: 2 + draggingPendingOffset.width, y: displayedY)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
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
        let width = max(usableWidth * 0.46, usableWidth / CGFloat(columnCount) + 6)
        let step = (usableWidth - width) / CGFloat(max(1, columnCount - 1))
        return (CGFloat(column) * step, width)
    }

    private func allDayPill(_ occ: CalendarEventOccurrence) -> some View {
        let fill = HarborTheme.eventFillColor(for: occ.event.categoryID, in: store.categoriesByID, colorScheme: colorScheme)
        let inkColor = HarborTheme.contrastingInk(on: fill)
        return Button {
            onSelectEvent(occ.event)
        } label: {
            Text(occ.event.title)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill, in: RoundedRectangle(cornerRadius: 4))
                .foregroundStyle(inkColor)
        }
        .buttonStyle(.plain)
        .harborCursor(.pointingHand)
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
        .harborCursor(.pointingHand)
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
            !specialDaysFor(day).isEmpty || !allDayOccurrences(for: day).isEmpty || !dayTasks(for: day).isEmpty
        }
    }

    private enum AllDayRowItem: Identifiable {
        case special(CalendarSpecialDay)
        case event(CalendarEventOccurrence)
        case task(TaskItem, isDeadline: Bool)

        var id: String {
            switch self {
            case .special(let s): return "special_\(s.id)"
            case .event(let occ): return "event_\(occ.id)"
            case .task(let task, let isDeadline): return "task_\(task.id.uuidString)_\(isDeadline)"
            }
        }
    }

    private func allDayRowItems(for day: Date) -> [AllDayRowItem] {
        var result: [AllDayRowItem] = specialDaysFor(day).map { .special($0) }
        result.append(contentsOf: allDayOccurrences(for: day).map { .event($0) })
        result.append(contentsOf: dayTasks(for: day).map { .task($0.task, isDeadline: $0.isDeadline) })
        return result
    }

    private func specialDaysFor(_ day: Date) -> [CalendarSpecialDay] {
        let cal = Calendar.current
        return specialDays.filter { cal.isDate($0.date, inSameDayAs: day) }
    }

    @ViewBuilder
    private func specialDayPill(_ special: CalendarSpecialDay) -> some View {
        let isBirthday = special.kind == .birthday
        let color = isBirthday
            ? Color(red: 0.925, green: 0.282, blue: 0.600)
            : Color(red: 0.063, green: 0.725, blue: 0.506)
        let content = HStack(spacing: 4) {
            if isBirthday {
                Image(systemName: "birthday.cake.fill")
                    .font(.system(size: 9.5, weight: .semibold))
            }
            Text(special.title)
                .font(.system(size: 10.5, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(colorScheme == .dark ? Color.white : color)
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(colorScheme == .dark ? 0.30 : 0.14), in: RoundedRectangle(cornerRadius: 4))
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(color.opacity(colorScheme == .dark ? 0.55 : 0.35), lineWidth: 1)
        )

        if isBirthday, let onSelectBirthday {
            Button(action: onSelectBirthday) { content }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
        } else {
            content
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

    private func resizeEventTop(_ event: CalendarEvent, deltaY: CGFloat) {
        let deltaMinutes = Int(((Double(deltaY) / Double(hourHeight)) * 60.0 / 15.0).rounded()) * 15
        guard deltaMinutes != 0 else { return }
        var updated = event
        let proposedStart = event.startAt.addingTimeInterval(TimeInterval(deltaMinutes * 60))
        updated.startAt = min(event.endAt.addingTimeInterval(-900), proposedStart)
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
