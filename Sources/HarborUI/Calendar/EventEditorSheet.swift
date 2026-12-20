import SwiftUI
import HarborCore

public struct EventEditorSheet: View {
    @Bindable public var store: HarborStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft: CalendarEvent
    let isNew: Bool

    private let reminderOptions: [(String, Int?)] = [
        ("None", nil),
        ("At time", 0),
        ("5 min before", 5),
        ("15 min before", 15),
        ("30 min before", 30),
        ("1 hour before", 60),
        ("1 day before", 1440)
    ]

    public init(store: HarborStore, event: CalendarEvent, isNew: Bool) {
        self.store = store
        self._draft = State(initialValue: event)
        self.isNew = isNew
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TextField("Event title", text: $draft.title)
                        .textFieldStyle(.plain)
                        .font(.system(size: 17, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                                .strokeBorder(HarborTheme.hairline, lineWidth: 1)
                        )

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            fieldLabel("All day")
                            Toggle("", isOn: $draft.isAllDay)
                                .labelsHidden()
                        }

                        GridRow {
                            fieldLabel("Starts")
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
                        }

                        GridRow {
                            fieldLabel("Ends")
                            DatePicker(
                                "",
                                selection: $draft.endAt,
                                in: draft.startAt...,
                                displayedComponents: draft.isAllDay ? [.date] : [.date, .hourAndMinute]
                            )
                            .labelsHidden()
                        }

                        GridRow {
                            fieldLabel("Category")
                            Picker("", selection: $draft.categoryID) {
                                Text("None").tag(Optional<UUID>.none)
                                ForEach(store.activeCategories) { cat in
                                    Text(cat.name).tag(Optional(cat.id))
                                }
                            }
                            .labelsHidden()
                        }

                        GridRow {
                            fieldLabel("Location")
                            TextField("Optional", text: $draft.location)
                                .textFieldStyle(.roundedBorder)
                        }

                        GridRow {
                            fieldLabel("Reminder")
                            Picker("", selection: $draft.reminderMinutes) {
                                ForEach(reminderOptions, id: \.0) { option in
                                    Text(option.0).tag(option.1)
                                }
                            }
                            .labelsHidden()
                        }

                        GridRow {
                            fieldLabel("Linked task")
                            HStack(spacing: 8) {
                                Picker("", selection: $draft.linkedTaskID) {
                                    Text("None").tag(Optional<UUID>.none)
                                    ForEach(store.tasks.filter { !$0.isTrashed }) { task in
                                        Text(task.title).tag(Optional(task.id))
                                    }
                                }
                                .labelsHidden()

                                if let linkedID = draft.linkedTaskID, let linkedTask = store.tasksByID[linkedID] {
                                    Button {
                                        store.toggleTaskCompletion(id: linkedID)
                                    } label: {
                                        Image(systemName: linkedTask.isCompleted ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(linkedTask.isCompleted ? Color.accentColor : Color.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .help(linkedTask.isCompleted ? "Mark incomplete" : "Complete linked task")
                                }
                            }
                        }
                    }

                    if !store.labels.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            fieldLabel("Labels")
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
                                        HStack(spacing: 4) {
                                            CategoryDot(colorHex: label.colorHex, size: 6)
                                            Text(label.name).font(.caption)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            selected ? Color(harborHex: label.colorHex).opacity(0.18) : Color.primary.opacity(0.05),
                                            in: RoundedRectangle(cornerRadius: 5)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    Divider().opacity(0.5)

                    RecurrencePickerView(rule: $draft.recurrence)

                    Divider().opacity(0.5)

                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.callout)
                        .lineLimit(2...5)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                }
                .padding(20)
            }

            Divider().opacity(0.6)

            HStack(spacing: 10) {
                if !isNew {
                    Button(role: .destructive) {
                        store.deleteEvent(id: draft.id)
                        dismiss()
                    } label: {
                        Image(systemName: "trash")
                    }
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
                        Label("Track", systemImage: "play.fill")
                            .font(.caption)
                    }
                }

                Spacer()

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
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .frame(width: 520, height: 580)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(width: 72, alignment: .leading)
    }

    private func save() {
        let trimmed = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        draft.title = trimmed
        if isNew {
            store.createEvent(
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
            )
        } else {
            store.updateEvent(draft)
        }
    }
}
