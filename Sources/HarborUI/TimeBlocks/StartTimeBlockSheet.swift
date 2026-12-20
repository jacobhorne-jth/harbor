import SwiftUI
import HarborCore

public struct StartTimeBlockSheet: View {
    @Bindable public var store: HarborStore
    @Environment(\.dismiss) private var dismiss

    @State private var activityName = ""
    @State private var categoryID: UUID? = nil
    @State private var linkedTaskID: UUID? = nil
    @State private var linkedEventID: UUID? = nil

    public init(store: HarborStore, initialCategoryID: UUID? = nil) {
        self.store = store
        self._categoryID = State(initialValue: initialCategoryID ?? store.activeCategories.first?.id)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Start Time Block")
                .font(.headline)

            if !store.activeCategories.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(store.activeCategories) { cat in
                        let selected = categoryID == cat.id
                        Button {
                            categoryID = selected ? nil : cat.id
                        } label: {
                            HStack(spacing: 6) {
                                CategoryDot(colorHex: cat.colorHex, size: 7)
                                Text(cat.name)
                                    .font(.callout)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                selected ? Color(harborHex: cat.colorHex).opacity(0.16) : Color.primary.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 6)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(selected ? Color(harborHex: cat.colorHex).opacity(0.6) : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            TextField("Activity name (optional)", text: $activityName)
                .textFieldStyle(.roundedBorder)

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                if !activeTasks.isEmpty {
                    GridRow {
                        Text("Task")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(width: 56, alignment: .leading)
                        Picker("", selection: $linkedTaskID) {
                            Text("None").tag(Optional<UUID>.none)
                            ForEach(activeTasks.prefix(40)) { task in
                                Text(task.title).tag(Optional(task.id))
                            }
                        }
                        .labelsHidden()
                    }
                }

                if !recentEvents.isEmpty {
                    GridRow {
                        Text("Event")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(width: 56, alignment: .leading)
                        Picker("", selection: $linkedEventID) {
                            Text("None").tag(Optional<UUID>.none)
                            ForEach(recentEvents.prefix(25)) { event in
                                Text(event.title).tag(Optional(event.id))
                            }
                        }
                        .labelsHidden()
                    }
                }
            }

            Divider().opacity(0.6)

            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Start") {
                    store.startTimeBlock(
                        activityName: activityName,
                        categoryID: categoryID,
                        linkedTaskID: linkedTaskID,
                        linkedEventID: linkedEventID
                    )
                    dismiss()
                }
                .buttonStyle(HarborPrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480)
    }

    private var activeTasks: [TaskItem] {
        store.tasks.filter(\.isActive)
    }

    private var recentEvents: [CalendarEvent] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 2, to: today) ?? today
        return store.events.filter { $0.startAt >= today.addingTimeInterval(-86400) && $0.startAt < end }
    }
}
