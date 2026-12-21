import SwiftUI
import HarborCore

public enum QuickCreateKind: String, CaseIterable, Identifiable {
    case event = "Event"
    case task = "Task"

    public var id: String { rawValue }
}

public struct PendingSlotCreation: Identifiable, Equatable {
    public let id = UUID()
    public var kind: QuickCreateKind = .event
    public var title: String = ""
    public var startAt: Date
    public var endAt: Date
    public var location: String = ""
    public var notes: String = ""
    public var categoryID: UUID?
    public var recurrence: RecurrenceRule? = nil
    public var reminderMinutes: Int? = 30
    /// Horizontal column index in the visible grid (used to anchor the floating popover).
    public var dayIndex: Int
    public var totalDays: Int

    public init(
        startAt: Date,
        endAt: Date,
        categoryID: UUID?,
        dayIndex: Int,
        totalDays: Int
    ) {
        self.startAt = startAt
        self.endAt = endAt
        self.categoryID = categoryID
        self.dayIndex = dayIndex
        self.totalDays = max(1, totalDays)
    }
}

/// Compact floating popover modeled after Google Calendar's inline quick-create card,
/// keeping only the fields Harbor needs (Event / Task, time, repeat, location, notes, category, reminder).
public struct QuickEventPopover: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    @Binding public var pending: PendingSlotCreation
    public let onSave: () -> Void
    public let onMoreOptions: () -> Void
    public let onCancel: () -> Void

    @State private var editingTime = false
    @State private var editingLocation = false
    @State private var editingNotes = false
    @State private var cardOffset: CGSize = .zero
    @State private var cardDragStartOffset: CGSize = .zero
    @State private var isDraggingCard = false
    @FocusState private var titleFocused: Bool

    private let reminderOptions: [(String, Int?)] = [
        ("No reminder", nil),
        ("At time", 0),
        ("10 min before", 10),
        ("30 min before", 30),
        ("1 hour before", 60)
    ]

    public init(
        store: HarborStore,
        pending: Binding<PendingSlotCreation>,
        onSave: @escaping () -> Void,
        onMoreOptions: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.store = store
        self._pending = pending
        self.onSave = onSave
        self.onMoreOptions = onMoreOptions
        self.onCancel = onCancel
    }

    public var body: some View {
        let gcalAccent = Color(red: 0.102, green: 0.451, blue: 0.910)
        let cardBg = colorScheme == .dark ? Color(red: 0.149, green: 0.153, blue: 0.165) : Color.white
        let headerBarBg = colorScheme == .dark ? Color(red: 0.184, green: 0.188, blue: 0.200) : Color(red: 0.953, green: 0.957, blue: 0.969)

        VStack(alignment: .leading, spacing: 0) {
            // Subtle top strip with close button
            HStack {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.secondary.opacity(0.4))
                    .frame(width: 24, height: 3)
                Spacer()
                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(headerBarBg)
            .contentShape(Rectangle())
            .harborMoveCursor()
            .gesture(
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
            )

            VStack(alignment: .leading, spacing: 14) {
                // Underline title field
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Add title", text: $pending.title)
                        .textFieldStyle(.plain)
                        .font(.system(size: 20, weight: .regular))
                        .focused($titleFocused)
                        .onSubmit(onSave)

                    Rectangle()
                        .fill(titleFocused ? gcalAccent : HarborTheme.border(colorScheme))
                        .frame(height: titleFocused ? 2 : 1)
                }
                .padding(.leading, 32)

                // Event / Task pill switcher (no Appointment schedule)
                HStack(spacing: 8) {
                    ForEach(QuickCreateKind.allCases) { kind in
                        let selected = pending.kind == kind
                        Button {
                            pending.kind = kind
                        } label: {
                            Text(kind.rawValue)
                                .font(.system(size: 13, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? (colorScheme == .dark ? Color.white : gcalAccent) : Color.primary.opacity(0.8))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    selected ? gcalAccent.opacity(colorScheme == .dark ? 0.35 : 0.14) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 6)
                                )
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)
                    }
                }
                .padding(.leading, 32)

                // Date, time, repeat row
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.14)) {
                            editingTime.toggle()
                        }
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "clock")
                                .font(.system(size: 15))
                                .foregroundStyle(.secondary)
                                .frame(width: 20)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(summaryDateTimeLine)
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(.primary)
                                Text(pending.recurrence?.shortLabel ?? "Does not repeat")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .harborCursor(.pointingHand)

                    if editingTime {
                        VStack(alignment: .leading, spacing: 8) {
                            DatePicker("Start", selection: $pending.startAt, displayedComponents: pending.kind == .task ? [.date] : [.date, .hourAndMinute])
                                .controlSize(.small)
                            if pending.kind == .event {
                                DatePicker("End", selection: $pending.endAt, in: pending.startAt..., displayedComponents: [.hourAndMinute])
                                    .controlSize(.small)
                            }
                            Picker("Repeat", selection: Binding(
                                get: { pending.recurrence?.frequency },
                                set: { freq in
                                    pending.recurrence = freq.map { RecurrenceRule(frequency: $0, interval: 1) }
                                }
                            )) {
                                Text("Does not repeat").tag(Optional<RecurrenceFrequency>.none)
                                ForEach(RecurrenceFrequency.allCases) { f in
                                    Text(f.displayName).tag(Optional(f))
                                }
                            }
                            .controlSize(.small)
                        }
                        .padding(.leading, 32)
                        .padding(.top, 2)
                    }
                }

                // Location row (events only)
                if pending.kind == .event {
                    HStack(spacing: 12) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)
                            .frame(width: 20)
                        if editingLocation || !pending.location.isEmpty {
                            TextField("Add location", text: $pending.location)
                                .textFieldStyle(.plain)
                                .font(.system(size: 13.5))
                                .padding(.vertical, 4)
                        } else {
                            Button("Add location") {
                                editingLocation = true
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                            .harborCursor(.pointingHand)
                            Spacer()
                        }
                    }
                }

                // Notes row
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "text.alignleft")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                        .frame(width: 20)
                    if editingNotes || !pending.notes.isEmpty {
                        TextField("Add notes", text: $pending.notes, axis: .vertical)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                            .lineLimit(1...4)
                    } else {
                        Button("Add notes") {
                            editingNotes = true
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                        .harborCursor(.pointingHand)
                        Spacer()
                    }
                }

                // Category & reminder row
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "calendar")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                        .frame(width: 20)

                    VStack(alignment: .leading, spacing: 3) {
                        CategoryPicker(
                            store: store,
                            selection: $pending.categoryID,
                            style: .borderless
                        )
                        .padding(.leading, -6)

                        if pending.kind == .event {
                            Menu {
                                ForEach(reminderOptions, id: \.0) { label, mins in
                                    Button(label) { pending.reminderMinutes = mins }
                                }
                            } label: {
                                Text(reminderLabel)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                        }
                    }
                    Spacer()
                }

                // Footer buttons
                HStack(spacing: 12) {
                    Spacer()
                    Button("More options", action: onMoreOptions)
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(gcalAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .harborCursor(.pointingHand)

                    Button("Save", action: onSave)
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colorScheme == .dark ? Color(red: 0.05, green: 0.14, blue: 0.25) : Color.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(colorScheme == .dark ? Color(red: 0.66, green: 0.78, blue: 0.98) : gcalAccent, in: Capsule())
                        .harborCursor(.pointingHand)
                }
                .padding(.top, 4)
            }
            .padding(18)
        }
        .frame(width: 390)
        .background(cardBg, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(HarborTheme.borderStrong(colorScheme), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.55 : 0.18), radius: 18, y: 8)
        .offset(cardOffset)
        .onAppear {
            titleFocused = true
        }
    }

    private var summaryDateTimeLine: String {
        let dayText = HarborTheme.fullDayFormatter.string(from: pending.startAt)
        if pending.kind == .task {
            return dayText
        }
        let s = compactTime(pending.startAt)
        let e = compactTime(pending.endAt)
        return "\(dayText)    \(s) – \(e)"
    }

    private var reminderLabel: String {
        guard let mins = pending.reminderMinutes else { return "No reminder" }
        if mins == 0 { return "Notify at time of event" }
        if mins == 60 { return "Notify 1 hour before" }
        return "Notify \(mins) minutes before"
    }

    private func compactTime(_ date: Date) -> String {
        HarborTheme.timeFormatter.string(from: date)
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
    }
}
