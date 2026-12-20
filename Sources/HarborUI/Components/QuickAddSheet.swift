import SwiftUI
import HarborCore

public enum QuickAddMode: String, CaseIterable, Identifiable {
    case task = "Task"
    case event = "Event"
    case timeBlock = "Time Block"

    public var id: String { rawValue }
}

public struct QuickAddSheet: View {
    @Environment(\.colorScheme) private var colorScheme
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
        VStack(alignment: .leading, spacing: 18) {
            HarborSegmentedControl(
                options: QuickAddMode.allCases,
                selection: $mode,
                title: { $0.rawValue }
            )

            switch mode {
            case .task:
                taskForm
            case .event:
                eventForm
            case .timeBlock:
                timeBlockForm
            }

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(HarborSecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(primaryActionTitle) {
                    submit()
                }
                .buttonStyle(HarborPrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
                .disabled(!canSubmit)
            }
        }
        .padding(24)
        .frame(width: 520)
        .background(HarborTheme.panelBackground(colorScheme))
        .onAppear {
            titleFocused = true
        }
    }

    private var taskForm: some View {
        VStack(alignment: .leading, spacing: 14) {
            HarborInputBox(height: 46) {
                TextField("Task title (e.g. Review notes tomorrow)", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15.5, weight: .medium))
                    .focused($titleFocused)
            }

            let parsed = NaturalDateParser.parse(title)
            if parsed.scheduledDate != nil || parsed.recurrence != nil {
                HStack(spacing: 12) {
                    if let date = parsed.scheduledDate {
                        Label(HarborTheme.shortDateLabel(date, hasTime: parsed.scheduledHasTime), systemImage: "calendar")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(HarborTheme.subtleAccent)
                    }
                    if let recurrence = parsed.recurrence {
                        Label(recurrence.shortLabel, systemImage: "repeat")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 12) {
                Picker("List", selection: $listType) {
                    ForEach(TaskListType.allCases) { list in
                        Text(list.displayName).tag(list)
                    }
                }
                .labelsHidden()
                .controlSize(.large)

                categoryPicker

                Picker("Priority", selection: $priority) {
                    ForEach(TaskPriority.allCases) { p in
                        Text(p.displayName).tag(p)
                    }
                }
                .labelsHidden()
                .controlSize(.large)
            }
        }
    }

    private var eventForm: some View {
        VStack(alignment: .leading, spacing: 14) {
            HarborInputBox(height: 46) {
                TextField("Event title", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15.5, weight: .medium))
                    .focused($titleFocused)
            }

            Toggle("All day", isOn: $isAllDay)
                .font(.system(size: 14))

            HStack(spacing: 12) {
                DatePicker("Start", selection: $eventStart, displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])
                    .labelsHidden()
                    .controlSize(.large)
                Text("–").foregroundStyle(.secondary)
                DatePicker("End", selection: $eventEnd, displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])
                    .labelsHidden()
                    .controlSize(.large)
            }
            .onChange(of: eventStart) { _, newStart in
                if eventEnd <= newStart {
                    eventEnd = newStart.addingTimeInterval(3600)
                }
            }

            HStack(spacing: 12) {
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
                    .controlSize(.large)
                    .frame(maxWidth: 220)
                }
            }
        }
    }

    private var timeBlockForm: some View {
        VStack(alignment: .leading, spacing: 14) {
            HarborInputBox(height: 46) {
                TextField("Activity name (optional)", text: $activityName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15.5, weight: .medium))
                    .focused($titleFocused)
            }

            HStack(spacing: 12) {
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
                    .controlSize(.large)
                    .frame(maxWidth: 220)
                }
            }
        }
    }

    private var categoryPicker: some View {
        Picker("Category", selection: $selectedCategoryID) {
            Text("No category").tag(Optional<UUID>.none)
            ForEach(store.activeCategories) { category in
                Text(category.name).tag(Optional(category.id))
            }
        }
        .labelsHidden()
        .controlSize(.large)
        .frame(maxWidth: 180)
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
