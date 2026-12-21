import SwiftUI
import HarborCore

public struct TaskEditorView: View {
    @Bindable public var store: HarborStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft: TaskItem
    @State private var hasScheduled: Bool
    @State private var scheduledDate: Date
    @State private var hasDue: Bool
    @State private var dueDate: Date
    @State private var newSubtaskTitle: String = ""
    @FocusState private var titleFocused: Bool

    public init(store: HarborStore, task: TaskItem) {
        self.store = store
        self._draft = State(initialValue: task)
        self._hasScheduled = State(initialValue: task.scheduledDate != nil)
        self._scheduledDate = State(initialValue: task.scheduledDate ?? Date())
        self._hasDue = State(initialValue: task.dueDate != nil)
        self._dueDate = State(initialValue: task.dueDate ?? Date())
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TextField("Task title", text: $draft.title)
                        .textFieldStyle(.plain)
                        .font(.system(size: 17, weight: .semibold))
                        .focused($titleFocused)
                        .onSubmit(handleTitleSubmit)
                        .onKeyPress(.tab) {
                            guard let query = CategoryMention.activeQuery(in: draft.title),
                                  let first = CategoryMention.matches(for: query, in: store.activeCategories).first else {
                                return .ignored
                            }
                            applyMentionCategory(first)
                            return .handled
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                                .strokeBorder(HarborTheme.hairline, lineWidth: 1)
                        )

                    if let query = CategoryMention.activeQuery(in: draft.title) {
                        let matches = CategoryMention.matches(for: query, in: store.activeCategories)
                        if !matches.isEmpty {
                            CategoryMentionStrip(categories: matches) { cat in
                                applyMentionCategory(cat)
                            }
                        }
                    }

                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.callout)
                        .lineLimit(2...6)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))

                    // List and Category
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            fieldLabel("List")
                            Picker("", selection: $draft.listType) {
                                ForEach(TaskListType.allCases) { list in
                                    Text(list.displayName).tag(list)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                        }

                        GridRow {
                            fieldLabel("Category")
                            CategoryPicker(
                                store: store,
                                selection: $draft.categoryID,
                                noneTitle: "None",
                                style: .field
                            )
                            .frame(maxWidth: 220, alignment: .leading)
                        }

                        GridRow {
                            fieldLabel("Scheduled")
                            HStack(spacing: 8) {
                                Toggle("", isOn: $hasScheduled)
                                    .labelsHidden()
                                if hasScheduled {
                                    DatePicker(
                                        "",
                                        selection: $scheduledDate,
                                        displayedComponents: draft.scheduledHasTime ? [.date, .hourAndMinute] : [.date]
                                    )
                                    .labelsHidden()
                                    Toggle("Time", isOn: $draft.scheduledHasTime)
                                        .font(.caption)
                                }
                            }
                        }

                        GridRow {
                            fieldLabel("Deadline")
                            HStack(spacing: 8) {
                                Toggle("", isOn: $hasDue)
                                    .labelsHidden()
                                if hasDue {
                                    DatePicker(
                                        "",
                                        selection: $dueDate,
                                        displayedComponents: draft.dueHasTime ? [.date, .hourAndMinute] : [.date]
                                    )
                                    .labelsHidden()
                                    Toggle("Time", isOn: $draft.dueHasTime)
                                        .font(.caption)
                                }
                            }
                        }
                    }

                    // Labels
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
                                            Text(label.name)
                                                .font(.caption)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            selected ? Color(harborHex: label.colorHex).opacity(0.18) : Color.primary.opacity(0.05),
                                            in: RoundedRectangle(cornerRadius: 5)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 5)
                                                .strokeBorder(selected ? Color(harborHex: label.colorHex).opacity(0.55) : Color.clear, lineWidth: 1)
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

                    // Subtasks
                    VStack(alignment: .leading, spacing: 8) {
                        fieldLabel("Subtasks")

                        ForEach(Array(draft.subtasks.enumerated()), id: \.element.id) { index, subtask in
                            HStack(spacing: 8) {
                                Button {
                                    draft.subtasks[index].isCompleted.toggle()
                                } label: {
                                    Image(systemName: subtask.isCompleted ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(subtask.isCompleted ? Color.accentColor : Color.secondary)
                                }
                                .buttonStyle(.plain)

                                TextField("Subtask", text: $draft.subtasks[index].title)
                                    .textFieldStyle(.plain)
                                    .strikethrough(subtask.isCompleted)

                                Button {
                                    draft.subtasks.remove(at: index)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        HStack(spacing: 6) {
                            TextField("Add subtask", text: $newSubtaskTitle)
                                .textFieldStyle(.roundedBorder)
                                .onSubmit(addSubtask)
                            Button("Add", action: addSubtask)
                                .disabled(newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }
                .padding(20)
            }

            Divider().opacity(0.6)

            HStack(spacing: 10) {
                Button(role: .destructive) {
                    if draft.isTrashed {
                        store.deleteTaskPermanently(id: draft.id)
                    } else {
                        store.moveTaskToTrash(id: draft.id)
                    }
                    dismiss()
                } label: {
                    Image(systemName: "trash")
                }
                .help(draft.isTrashed ? "Delete permanently" : "Move to Trash")

                if draft.isActive {
                    Button {
                        save()
                        store.startTimeBlock(
                            activityName: draft.title,
                            categoryID: draft.categoryID,
                            labelIDs: draft.labelIDs,
                            linkedTaskID: draft.id
                        )
                        dismiss()
                    } label: {
                        Label("Track", systemImage: "play.fill")
                            .font(.caption)
                    }

                    Button {
                        save()
                        let slot = nextAvailableSlot()
                        store.scheduleTaskOnCalendar(taskID: draft.id, startAt: slot, durationMinutes: 60)
                        dismiss()
                    } label: {
                        Label("Schedule", systemImage: "calendar.badge.plus")
                            .font(.caption)
                    }
                }

                Spacer()

                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)

                Button("Save") {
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
        .frame(width: 540, height: 600)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(width: 72, alignment: .leading)
    }

    private func applyMentionCategory(_ category: HarborCategory) {
        draft.categoryID = category.id
        draft.title = CategoryMention.strippingActiveMention(from: draft.title)
        titleFocused = true
    }

    private func handleTitleSubmit() {
        if let query = CategoryMention.activeQuery(in: draft.title),
           !query.isEmpty,
           let first = CategoryMention.matches(for: query, in: store.activeCategories).first {
            applyMentionCategory(first)
            return
        }
        guard !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        save()
        dismiss()
    }

    private func addSubtask() {
        let trimmed = newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        draft.subtasks.append(TaskSubtask(title: trimmed))
        newSubtaskTitle = ""
    }

    private func save() {
        draft.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.scheduledDate = hasScheduled ? scheduledDate : nil
        draft.dueDate = hasDue ? dueDate : nil
        store.updateTask(draft)
    }

    private func nextAvailableSlot() -> Date {
        let cal = Calendar.current
        let nextHour = cal.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        return cal.date(bySettingHour: cal.component(.hour, from: nextHour), minute: 0, second: 0, of: nextHour) ?? nextHour
    }
}
