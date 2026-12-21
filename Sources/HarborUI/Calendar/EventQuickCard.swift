import SwiftUI
import HarborCore

/// Google-Calendar-style compact card shown when clicking an event.
/// Provides an explicit Edit event button, Track, Delete, and instant colored Category/Label switching.
public struct EventQuickCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public let eventID: UUID
    public let onEdit: (CalendarEvent) -> Void
    public let onClose: () -> Void

    @State private var showingNewLabel = false
    @State private var cardOffset: CGSize = .zero
    @State private var cardDragStartOffset: CGSize = .zero
    @State private var isDraggingCard = false

    public init(
        store: HarborStore,
        eventID: UUID,
        onEdit: @escaping (CalendarEvent) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.store = store
        self.eventID = eventID
        self.onEdit = onEdit
        self.onClose = onClose
    }

    public var body: some View {
        if let event = liveEvent {
            cardBody(event)
        } else {
            EmptyView()
        }
    }

    private var liveEvent: CalendarEvent? {
        store.events.first { $0.id == eventID }
    }

    private func cardBody(_ event: CalendarEvent) -> some View {
        let swatchFill = HarborTheme.eventFillColor(for: event.categoryID, in: store.categoriesByID, colorScheme: colorScheme)
        let cardBg = colorScheme == .dark ? Color(red: 0.149, green: 0.153, blue: 0.165) : Color.white
        let barBg = colorScheme == .dark ? Color(red: 0.184, green: 0.188, blue: 0.200) : Color(red: 0.953, green: 0.957, blue: 0.969)
        let linkedTask = event.linkedTaskID.flatMap { store.tasksByID[$0] }
        let trimmedLocation = event.location.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = event.notes.trimmingCharacters(in: .whitespacesAndNewlines)

        return VStack(alignment: .leading, spacing: 0) {
            // Top action toolbar — modeled after Google Calendar's event popup
            HStack(spacing: 4) {
                Button {
                    onEdit(event)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "pencil")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text("Edit event")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
                .help("Edit event")

                Spacer()

                toolbarIconButton(systemName: "play.fill", help: "Start time block") {
                    store.startTimeBlock(
                        activityName: event.title,
                        categoryID: event.categoryID,
                        labelIDs: event.labelIDs,
                        linkedTaskID: event.linkedTaskID,
                        linkedEventID: event.id
                    )
                    onClose()
                }

                toolbarIconButton(systemName: "trash", help: "Delete event") {
                    store.deleteEvent(id: event.id)
                    onClose()
                }

                toolbarIconButton(systemName: "xmark", help: "Close") {
                    onClose()
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(barBg)
            .contentShape(Rectangle())
            .harborMoveCursor()
            .gesture(popupDragGesture)

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            VStack(alignment: .leading, spacing: 14) {
                // Event color square + title + schedule summary
                HStack(alignment: .top, spacing: 12) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(swatchFill)
                        .frame(width: 14, height: 14)
                        .padding(.top, 5)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(event.title)
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(dateSummary(for: event))
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)

                        if let recurrence = event.recurrence {
                            Text(recurrence.shortLabel)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }

                // Location
                if !trimmedLocation.isEmpty {
                    HStack(spacing: 12) {
                        rowIcon("mappin.and.ellipse")
                        Text(trimmedLocation)
                            .font(.system(size: 13.5))
                            .foregroundStyle(.primary.opacity(0.9))
                        Spacer(minLength: 0)
                    }
                }

                // Linked task
                if let linkedTask {
                    HStack(spacing: 12) {
                        Button {
                            store.toggleTaskCompletion(id: linkedTask.id)
                        } label: {
                            Image(systemName: linkedTask.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 15))
                                .foregroundStyle(linkedTask.isCompleted ? Color.accentColor : Color.secondary)
                                .frame(width: 16)
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)

                        Text(linkedTask.title)
                            .font(.system(size: 13.5))
                            .strikethrough(linkedTask.isCompleted)
                            .foregroundStyle(linkedTask.isCompleted ? .secondary : .primary)
                        Spacer(minLength: 0)
                    }
                }

                // Notes
                if !trimmedNotes.isEmpty {
                    HStack(alignment: .top, spacing: 12) {
                        rowIcon("text.alignleft")
                            .padding(.top, 2)
                        Text(trimmedNotes)
                            .font(.system(size: 13.5))
                            .foregroundStyle(.primary.opacity(0.88))
                            .lineLimit(5)
                        Spacer(minLength: 0)
                    }
                }

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                // Instant color-coded Category switcher
                HStack(spacing: 12) {
                    rowIcon("folder")
                    CategoryPicker(
                        store: store,
                        selection: Binding(
                            get: { liveEvent?.categoryID },
                            set: { newCatID in
                                guard var updated = liveEvent else { return }
                                updated.categoryID = newCatID
                                store.updateEvent(updated)
                            }
                        ),
                        style: .borderless
                    )
                    Spacer(minLength: 0)
                }

                // Instant quick-swatch chips matching calendar colors
                if !store.activeCategories.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(store.activeCategories) { cat in
                            let isSelected = event.categoryID == cat.id
                            let tileColor = HarborTheme.eventFillColor(for: cat.id, in: store.categoriesByID, colorScheme: colorScheme)
                            Button {
                                var updated = event
                                updated.categoryID = isSelected ? nil : cat.id
                                store.updateEvent(updated)
                            } label: {
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(tileColor)
                                        .frame(width: 9, height: 9)
                                    Text(cat.name)
                                        .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                                        .foregroundStyle(isSelected ? .primary : .secondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    isSelected ? tileColor.opacity(colorScheme == .dark ? 0.28 : 0.35) : HarborTheme.controlSurface(colorScheme),
                                    in: RoundedRectangle(cornerRadius: 5)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .strokeBorder(isSelected ? tileColor : HarborTheme.borderSubtle(colorScheme), lineWidth: isSelected ? 1.5 : 1)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .harborCursor(.pointingHand)
                        }
                    }
                    .padding(.leading, 28)
                }

                // Instant Labels toggle row
                HStack(alignment: .top, spacing: 12) {
                    rowIcon("tag")
                        .padding(.top, 4)

                    FlowLayout(spacing: 6) {
                        ForEach(store.labels) { label in
                            let selected = event.labelIDs.contains(label.id)
                            Button {
                                var updated = event
                                if selected {
                                    updated.labelIDs.removeAll { $0 == label.id }
                                } else {
                                    updated.labelIDs.append(label.id)
                                }
                                store.updateEvent(updated)
                            } label: {
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(Color(harborHex: label.colorHex))
                                        .frame(width: 7, height: 7)
                                    Text(label.name)
                                        .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                        .foregroundStyle(selected ? .primary : .secondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    selected ? Color(harborHex: label.colorHex).opacity(0.20) : HarborTheme.controlSurface(colorScheme),
                                    in: RoundedRectangle(cornerRadius: 5)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .strokeBorder(selected ? Color(harborHex: label.colorHex).opacity(0.75) : HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .harborCursor(.pointingHand)
                        }

                        Button {
                            showingNewLabel = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text("Label")
                                    .font(.system(size: 11.5, weight: .medium))
                            }
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.clear, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(HarborTheme.borderSubtle(colorScheme), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                            )
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)
                        .popover(isPresented: $showingNewLabel, arrowEdge: .bottom) {
                            NewLabelPopover(store: store) { created in
                                var updated = event
                                if !updated.labelIDs.contains(created.id) {
                                    updated.labelIDs.append(created.id)
                                    store.updateEvent(updated)
                                }
                                showingNewLabel = false
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }

                // Reminder note
                if let mins = event.reminderMinutes {
                    HStack(spacing: 12) {
                        rowIcon("bell")
                        Text(reminderLabel(mins))
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(18)
        }
        .frame(width: 410)
        .background(cardBg, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(HarborTheme.borderStrong(colorScheme), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.55 : 0.18), radius: 20, y: 10)
        .contentShape(Rectangle())
        .modifier(OptionalMoveCursorModifier(active: isDraggingCard))
        .gesture(popupDragGesture)
        .offset(cardOffset)
    }

    private var popupDragGesture: some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { value in
                if !isDraggingCard {
                    isDraggingCard = true
                    cardDragStartOffset = cardOffset
                }
                cardOffset = CGSize(
                    width: cardDragStartOffset.width + value.translation.width,
                    height: cardDragStartOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                isDraggingCard = false
                cardDragStartOffset = cardOffset
            }
    }

    private func rowIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 13.5))
            .foregroundStyle(.secondary)
            .frame(width: 16)
    }

    private func toolbarIconButton(systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .harborCursor(.pointingHand)
        .help(help)
    }

    private func dateSummary(for event: CalendarEvent) -> String {
        let dayText = HarborTheme.fullDayFormatter.string(from: event.startAt)
        if event.isAllDay {
            let cal = Calendar.current
            if !cal.isDate(event.startAt, inSameDayAs: event.endAt) {
                return "\(dayText) – \(HarborTheme.fullDayFormatter.string(from: event.endAt))"
            }
            return "\(dayText) · All day"
        }
        let s = compactTime(event.startAt)
        let e = compactTime(event.endAt)
        return "\(dayText) · \(s) – \(e)"
    }

    private func compactTime(_ date: Date) -> String {
        HarborTheme.timeFormatter.string(from: date)
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
    }

    private func reminderLabel(_ mins: Int) -> String {
        if mins == 0 { return "Notify at time of event" }
        if mins == 60 { return "Notify 1 hour before" }
        if mins == 1440 { return "Notify 1 day before" }
        return "Notify \(mins) minutes before"
    }
}
