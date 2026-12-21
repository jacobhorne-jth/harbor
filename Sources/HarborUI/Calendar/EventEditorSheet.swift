import SwiftUI
import HarborCore

/// Google-Calendar-inspired full event editor with clear icon-led rows,
/// live category color swatches, colored CategoryPicker, and inline label creation.
public struct EventEditorSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft: CalendarEvent
    @State private var showingNewLabel = false
    @FocusState private var titleFocused: Bool
    let isNew: Bool
    let onSaved: ((CalendarEvent) -> Void)?

    private let reminderOptions: [(String, Int?)] = [
        ("No reminder", nil),
        ("At time of event", 0),
        ("5 minutes before", 5),
        ("15 minutes before", 15),
        ("30 minutes before", 30),
        ("1 hour before", 60),
        ("1 day before", 1440)
    ]

    public init(store: HarborStore, event: CalendarEvent, isNew: Bool, onSaved: ((CalendarEvent) -> Void)? = nil) {
        self.store = store
        self._draft = State(initialValue: event)
        self.isNew = isNew
        self.onSaved = onSaved
    }

    public var body: some View {
        let gcalAccent = Color(red: 0.102, green: 0.451, blue: 0.910)
        let swatchFill = HarborTheme.eventFillColor(for: draft.categoryID, in: store.categoriesByID, colorScheme: colorScheme)
        let panelBg = HarborTheme.panelBackground(colorScheme)

        VStack(alignment: .leading, spacing: 0) {
            // Top bar with category swatch, large underline title, and Save/Cancel
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(swatchFill)
                        .frame(width: 14, height: 14)

                    VStack(alignment: .leading, spacing: 5) {
                        TextField("Add title", text: $draft.title)
                            .textFieldStyle(.plain)
                            .font(.system(size: 21, weight: .semibold))
                            .focused($titleFocused)

                        Rectangle()
                            .fill(titleFocused ? gcalAccent : HarborTheme.border(colorScheme))
                            .frame(height: titleFocused ? 2 : 1)
                    }

                    Spacer(minLength: 8)

                    Button("Cancel") { dismiss() }
                        .buttonStyle(HarborSecondaryButtonStyle())
                        .keyboardShortcut(.cancelAction)

                    Button(isNew ? "Add Event" : "Save") {
                        save()
                        dismiss()
                    }
                    .buttonStyle(HarborPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                // Inline date/time controls right under the title
                HStack(spacing: 10) {
                    rowIcon("clock")
                    DatePicker(
                        "",
                        selection: $draft.startAt,
                        displayedComponents: draft.isAllDay ? [.date] : [.date, .hourAndMinute]
                    )
                    .labelsHidden()
                    .onChange(of: draft.startAt) { _, newStart in
                        if draft.endAt < newStart {
                            draft.endAt = draft.isAllDay ? newStart : newStart.addingTimeInterval(3600)
                        }
                    }

                    Text("to")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)

                    DatePicker(
                        "",
                        selection: $draft.endAt,
                        in: draft.startAt...,
                        displayedComponents: draft.isAllDay ? [.date] : [.date, .hourAndMinute]
                    )
                    .labelsHidden()

                    Spacer(minLength: 4)

                    Toggle("All day", isOn: $draft.isAllDay)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 16)

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Category selector with colored dots + quick color chips
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(spacing: 12) {
                            rowIcon("folder")
                            CategoryPicker(
                                store: store,
                                selection: $draft.categoryID,
                                style: .field
                            )
                            .frame(width: 210)
                            Spacer(minLength: 0)
                        }

                        if !store.activeCategories.isEmpty {
                            FlowLayout(spacing: 7) {
                                ForEach(store.activeCategories) { cat in
                                    let isSelected = draft.categoryID == cat.id
                                    let tileColor = HarborTheme.eventFillColor(for: cat.id, in: store.categoriesByID, colorScheme: colorScheme)
                                    Button {
                                        draft.categoryID = isSelected ? nil : cat.id
                                    } label: {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(tileColor)
                                                .frame(width: 9, height: 9)
                                            Text(cat.name)
                                                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                                                .foregroundStyle(isSelected ? .primary : .secondary)
                                        }
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(
                                            isSelected ? tileColor.opacity(colorScheme == .dark ? 0.28 : 0.35) : HarborTheme.controlSurface(colorScheme),
                                            in: RoundedRectangle(cornerRadius: 6)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .strokeBorder(isSelected ? tileColor : HarborTheme.borderSubtle(colorScheme), lineWidth: isSelected ? 1.5 : 1)
                                        )
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .harborCursor(.pointingHand)
                                }
                            }
                            .padding(.leading, 30)
                        }
                    }

                    // Labels with colored toggle chips + inline add
                    HStack(alignment: .top, spacing: 12) {
                        rowIcon("tag")
                            .padding(.top, 5)

                        FlowLayout(spacing: 6) {
                            ForEach(store.labels) { label in
                                let selected = draft.labelIDs.contains(label.id)
                                Button {
                                    if selected {
                                        draft.labelIDs.removeAll { $0 == label.id }
                                    } else {
                                        draft.labelIDs.append(label.id)
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(Color(harborHex: label.colorHex))
                                            .frame(width: 7, height: 7)
                                        Text(label.name)
                                            .font(.system(size: 12, weight: selected ? .semibold : .medium))
                                            .foregroundStyle(selected ? .primary : .secondary)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(
                                        selected ? Color(harborHex: label.colorHex).opacity(0.20) : HarborTheme.controlSurface(colorScheme),
                                        in: RoundedRectangle(cornerRadius: 6)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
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
                                        .font(.system(size: 12, weight: .medium))
                                }
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(HarborTheme.borderSubtle(colorScheme), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                                )
                            }
                            .buttonStyle(.plain)
                            .harborCursor(.pointingHand)
                            .popover(isPresented: $showingNewLabel, arrowEdge: .bottom) {
                                NewLabelPopover(store: store) { created in
                                    if !draft.labelIDs.contains(created.id) {
                                        draft.labelIDs.append(created.id)
                                    }
                                    showingNewLabel = false
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }

                    // Location
                    HStack(spacing: 12) {
                        rowIcon("mappin.and.ellipse")
                        HarborInputBox(height: 36) {
                            TextField("Add location", text: $draft.location)
                                .textFieldStyle(.plain)
                                .font(.system(size: 13.5))
                        }
                    }

                    // Reminder
                    HStack(spacing: 12) {
                        rowIcon("bell")
                        Picker("", selection: $draft.reminderMinutes) {
                            ForEach(reminderOptions, id: \.0) { option in
                                Text(option.0).tag(option.1)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 210, alignment: .leading)
                        Spacer(minLength: 0)
                    }

                    // Linked task
                    HStack(spacing: 12) {
                        rowIcon("checkmark.circle")
                        Picker("", selection: $draft.linkedTaskID) {
                            Text("No linked task").tag(Optional<UUID>.none)
                            ForEach(store.tasks.filter { !$0.isTrashed }) { task in
                                Text(task.title).tag(Optional(task.id))
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 280, alignment: .leading)

                        if let linkedID = draft.linkedTaskID, let linkedTask = store.tasksByID[linkedID] {
                            Button {
                                store.toggleTaskCompletion(id: linkedID)
                            } label: {
                                Image(systemName: linkedTask.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 15))
                                    .foregroundStyle(linkedTask.isCompleted ? Color.accentColor : Color.secondary)
                            }
                            .buttonStyle(.plain)
                            .harborCursor(.pointingHand)
                            .help(linkedTask.isCompleted ? "Mark incomplete" : "Complete linked task")
                        }
                        Spacer(minLength: 0)
                    }

                    Rectangle()
                        .fill(HarborTheme.borderSubtle(colorScheme))
                        .frame(height: 1)

                    RecurrencePickerView(rule: $draft.recurrence)

                    Rectangle()
                        .fill(HarborTheme.borderSubtle(colorScheme))
                        .frame(height: 1)

                    // Notes
                    HStack(alignment: .top, spacing: 12) {
                        rowIcon("text.alignleft")
                            .padding(.top, 9)
                        TextField("Add notes", text: $draft.notes, axis: .vertical)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                            .lineLimit(3...6)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 9)
                            .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                            )
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 18)
            }

            if !isNew {
                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                HStack(spacing: 10) {
                    Button(role: .destructive) {
                        store.deleteEvent(id: draft.id)
                        dismiss()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "trash")
                            Text("Delete")
                        }
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    .help("Delete event")

                    Button {
                        store.startTimeBlock(
                            activityName: draft.title,
                            categoryID: draft.categoryID,
                            labelIDs: draft.labelIDs,
                            linkedTaskID: draft.linkedTaskID,
                            linkedEventID: draft.id
                        )
                        dismiss()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 10))
                            Text("Track")
                        }
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))

                    Spacer()
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
            }
        }
        .frame(width: 580, height: 610)
        .background(panelBg)
        .onAppear {
            titleFocused = isNew
        }
    }

    private func rowIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 14))
            .foregroundStyle(.secondary)
            .frame(width: 18)
    }

    private func save() {
        let trimmed = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        draft.title = trimmed
        if isNew {
            if let created = store.createEvent(
                title: draft.title,
                notes: draft.notes,
                location: draft.location,
                startAt: draft.startAt,
                endAt: draft.endAt,
                isAllDay: draft.isAllDay,
                categoryID: draft.categoryID,
                labelIDs: draft.labelIDs,
                recurrence: draft.recurrence,
                reminderMinutes: draft.reminderMinutes,
                linkedTaskID: draft.linkedTaskID
            ) {
                onSaved?(created)
            }
        } else {
            store.updateEvent(draft)
            onSaved?(draft)
        }
    }
}
