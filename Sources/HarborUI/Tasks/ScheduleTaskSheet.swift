import SwiftUI
import HarborCore

public struct ScheduleTaskSheet: View {
    @Bindable public var store: HarborStore
    @Environment(\.dismiss) private var dismiss

    public let task: TaskItem
    @State private var startAt: Date
    @State private var durationMinutes: Int = 60

    private let durationOptions = [15, 30, 45, 60, 90, 120]

    public init(store: HarborStore, task: TaskItem, initialDate: Date = Date()) {
        self.store = store
        self.task = task
        let cal = Calendar.current
        if let scheduled = task.scheduledDate, task.scheduledHasTime {
            self._startAt = State(initialValue: scheduled)
        } else {
            let base = task.scheduledDate ?? initialDate
            let nextHour = cal.date(byAdding: .hour, value: 1, to: initialDate) ?? initialDate
            let hour = max(8, min(20, cal.component(.hour, from: nextHour)))
            let candidate = cal.date(bySettingHour: hour, minute: 0, second: 0, of: base) ?? base
            self._startAt = State(initialValue: candidate)
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Schedule Task")
                .font(.headline)

            Text(task.title)
                .font(.body.weight(.medium))
                .lineLimit(2)

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    Text("Start")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)
                    DatePicker("", selection: $startAt, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                }

                GridRow {
                    Text("Duration")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)
                    Picker("", selection: $durationMinutes) {
                        ForEach(durationOptions, id: \.self) { mins in
                            Text(TimeBlockAnalytics.formatCompactDuration(mins * 60)).tag(mins)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 110)
                }
            }

            Divider().opacity(0.6)

            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Schedule") {
                    store.scheduleTaskOnCalendar(
                        taskID: task.id,
                        startAt: startAt,
                        durationMinutes: durationMinutes
                    )
                    dismiss()
                }
                .buttonStyle(HarborPrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}
