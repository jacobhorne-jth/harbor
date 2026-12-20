import SwiftUI
import HarborCore

public enum QuickAddMode: String, CaseIterable, Identifiable {
    case task = "Task"
    case event = "Event"
    case timeBlock = "Time Block"

    public var id: String { rawValue }
}

public struct QuickAddSheet: View {
    @Bindable public var store: HarborStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: QuickAddMode
    @State private var title: String = ""
    @State private var listType: TaskListType
    @State private var selectedCategoryID: UUID? = nil
    @State private var priority: TaskPriority = .none

    // Event fields
    @State private var eventStart: Date
    @State private var eventEnd: Date
    @State private var isAllDay: Bool = false

    // Time block fields
    @State private var activityName: String = ""
    @State private var linkedTaskID: UUID? = nil
    @State private var linkedEventID: UUID? = nil

    @FocusState private var titleFocused: Bool

    public init(
        store: HarborStore,
        initialMode: QuickAddMode = .task,
        initialCategoryID: UUID? = nil
    ) {
        self.store = store
        self._mode = State(initialValue: initialMode)
        self._listType = State(initialValue: store.settings.defaultTaskList)
        self._selectedCategoryID = State(initialValue: initialCategoryID)
        let now = Date()
        let nextHour = Calendar.current.date(byAdding: .hour, value: 1, to: now) ?? now
        let rounded = Calendar.current.date(bySettingHour: Calendar.current.component(.hour, from: nextHour), minute: 0, second: 0, of: nextHour) ?? nextHour
        self._eventStart = State(initialValue: rounded)
        self._eventEnd = State(initialValue: rounded.addingTimeInterval(3600))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("", selection: $mode) {
                ForEach(QuickAddMode.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch mode {
            case .task:
                taskForm
            case .event:
                eventForm
            case .timeBlock:
                timeBlockForm
            }

            Divider().opacity(0.6)

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(primaryActionTitle) {
                    submit()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(!canSubmit)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear {
            titleFocused = true
        }
    }

    private var taskForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Task title (e.g. Review notes tomorrow)", text: $title)
                .textFieldStyle(.plain)
                .font(.body)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                .focused($titleFocused)

            let parsed = NaturalDateParser.parse(title)
            if parsed.scheduledDate != nil || parsed.recurrence != nil {
                HStack(spacing: 10) {
                    if let date = parsed.scheduledDate {
                        Label(HarborTheme.shortDateLabel(date, hasTime: parsed.scheduledHasTime), systemImage: "calendar")
                            .font(.caption)
                            .foregroundStyle(Color.accentColor)
                    }
                    if let recurrence = parsed.recurrence {
                        Label(recurrence.shortLabel, systemImage: "repeat")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 10) {
                Picker("List", selection: $listType) {
                    ForEach(TaskListType.allCases) { list in
                        Text(list.displayName).tag(list)
                    }
                }
                .labelsHidden()
                .frame(width: 120)

                categoryPicker

                Picker("Priority", selection: $priority) {
                    ForEach(TaskPriority.allCases) { p in
                        Text(p.displayName).tag(p)
                    }
                }
                .labelsHidden()
                .frame(width: 96)
            }
        }
    }

    private var eventForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Event title", text: $title)
                .textFieldStyle(.plain)
                .font(.body)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                .focused($titleFocused)

            Toggle("All day", isOn: $isAllDay)
                .font(.callout)

            HStack(spacing: 12) {
                DatePicker("Start", selection: $eventStart, displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])
                    .labelsHidden()
                Text("–").foregroundStyle(.secondary)
                DatePicker("End", selection: $eventEnd, displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])
                    .labelsHidden()
            }
            .onChange(of: eventStart) { _, newStart in
                if eventEnd <= newStart {
                    eventEnd = newStart.addingTimeInterval(3600)
                }
            }

            HStack(spacing: 10) {
                categoryPicker
                Spacer()
                if !activeTasks.isEmpty {
                    Picker("Link task", selection: $linkedTaskID) {
                        Text("No task link").tag(Optional<UUID>.none)
                        ForEach(activeTasks.prefix(30)) { task in
                            Text(task.title).tag(Optional(task.id))
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 190)
                }
            }
        }
    }

    private var timeBlockForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Activity name (optional)", text: $activityName)
                .textFieldStyle(.plain)
                .font(.body)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                .focused($titleFocused)

            HStack(spacing: 10) {
                categoryPicker
                Spacer()
                if !activeTasks.isEmpty {
                    Picker("Link task", selection: $linkedTaskID) {
                        Text("No task link").tag(Optional<UUID>.none)
                        ForEach(activeTasks.prefix(30)) { task in
                            Text(task.title).tag(Optional(task.id))
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 190)
                }
            }
        }
    }

    private var categoryPicker: some View {
        Picker("Category", selection: $selectedCategoryID) {
            Text("No category").tag(Optional<UUID>.none)
            ForEach(store.activeCategories) { category in
                HStack {
                    Text(category.name)
                }
                .tag(Optional(category.id))
            }
        }
        .labelsHidden()
        .frame(maxWidth: 160)
    }

    private var activeTasks: [TaskItem] {
        store.tasks.filter(\.isActive)
    }

    private var primaryActionTitle: String {
        switch mode {
        case .task: return "Add Task"
        case .event: return "Add Event"
        case .timeBlock: return "Start"
        }
    }

    private var canSubmit: Bool {
        switch mode {
        case .task, .event:
            return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .timeBlock:
            return true
        }
    }

    private func submit() {
        switch mode {
        case .task:
            if let created = store.createTaskFromInput(
                title,
                listType: listType,
                categoryID: selectedCategoryID
            ) {
                if priority != .none {
                    var updated = created
                    updated.priority = priority
                    store.updateTask(updated)
                }
            }
        case .event:
            store.createEvent(
                title: title,
                startAt: eventStart,
                endAt: eventEnd,
                isAllDay: isAllDay,
                categoryID: selectedCategoryID,
                linkedTaskID: linkedTaskID
            )
        case .timeBlock:
            store.startTimeBlock(
                activityName: activityName,
                categoryID: selectedCategoryID,
                linkedTaskID: linkedTaskID,
                linkedEventID: linkedEventID
            )
        }
        dismiss()
    }
}
