import SwiftUI
import HarborCore

public struct TimeBlockEditorSheet: View {
    @Bindable public var store: HarborStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft: TimeBlock
    @State private var endedAt: Date
    @State private var useAdjustedDuration: Bool
    @State private var adjustedMinutes: Int
    let isNewManualEntry: Bool

    public init(store: HarborStore, block: TimeBlock, isNewManualEntry: Bool) {
        self.store = store
        self._draft = State(initialValue: block)
        let fallbackEnd = block.endedAt ?? max(block.startedAt, Date())
        self._endedAt = State(initialValue: fallbackEnd)
        let hasAdjusted = block.adjustedDurationSeconds != nil
        self._useAdjustedDuration = State(initialValue: hasAdjusted)
        let baseSeconds = block.adjustedDurationSeconds ?? TimeBlockAnalytics.roundToQuarterHour(block.rawElapsedSeconds(now: fallbackEnd))
        self._adjustedMinutes = State(initialValue: max(15, baseSeconds / 60))
        self.isNewManualEntry = isNewManualEntry
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(isNewManualEntry ? "Log Time Block" : (draft.isActive ? "Edit Active Block" : "Edit Time Block"))
                .font(.headline)

            TextField("Activity name (optional)", text: $draft.activityName)
                .textFieldStyle(.roundedBorder)

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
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
                    fieldLabel("Started")
                    DatePicker("", selection: $draft.startedAt, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                }

                if !draft.isActive || isNewManualEntry {
                    GridRow {
                        fieldLabel("Ended")
                        DatePicker("", selection: $endedAt, in: draft.startedAt..., displayedComponents: [.date, .hourAndMinute])
                            .labelsHidden()
                    }

                    GridRow {
                        fieldLabel("Elapsed")
                        Text(TimeBlockAnalytics.formatCompactDuration(rawElapsed))
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    GridRow {
                        fieldLabel("Adjusted")
                        HStack(spacing: 8) {
                            Toggle("", isOn: $useAdjustedDuration)
                                .labelsHidden()

                            if useAdjustedDuration {
                                Button {
                                    adjustedMinutes = max(15, adjustedMinutes - 15)
                                } label: {
                                    Image(systemName: "minus")
                                        .frame(width: 24, height: 22)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Text(TimeBlockAnalytics.formatCompactDuration(adjustedMinutes * 60))
                                    .font(.body.monospacedDigit().weight(.medium))
                                    .frame(minWidth: 56, alignment: .center)

                                Button {
                                    adjustedMinutes += 15
                                } label: {
                                    Image(systemName: "plus")
                                        .frame(width: 24, height: 22)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                let roundedMinutes = max(15, TimeBlockAnalytics.roundToQuarterHour(rawElapsed) / 60)
                                if adjustedMinutes != roundedMinutes {
                                    Button("Reset") {
                                        adjustedMinutes = roundedMinutes
                                    }
                                    .buttonStyle(.plain)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            } else {
                                Text("Uses elapsed")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                GridRow {
                    fieldLabel("Task")
                    Picker("", selection: $draft.linkedTaskID) {
                        Text("None").tag(Optional<UUID>.none)
                        ForEach(store.tasks.filter { !$0.isTrashed }) { task in
                            Text(task.title).tag(Optional(task.id))
                        }
                    }
                    .labelsHidden()
                }

                GridRow {
                    fieldLabel("Event")
                    Picker("", selection: $draft.linkedEventID) {
                        Text("None").tag(Optional<UUID>.none)
                        ForEach(store.events.prefix(40)) { event in
                            Text(event.title).tag(Optional(event.id))
                        }
                    }
                    .labelsHidden()
                }
            }

            TextField("Notes", text: $draft.notes, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.callout)
                .lineLimit(2...4)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))

            Divider().opacity(0.6)

            HStack {
                if !isNewManualEntry {
                    Button(role: .destructive) {
                        store.deleteTimeBlock(id: draft.id)
                        dismiss()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .help("Delete time block")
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
            }
        }
        .padding(24)
        .frame(width: 500)
    }

    private var rawElapsed: Int {
        max(0, Int(endedAt.timeIntervalSince(draft.startedAt).rounded()))
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(width: 64, alignment: .leading)
    }

    private func save() {
        let trimmedName = draft.activityName.trimmingCharacters(in: .whitespacesAndNewlines)
        if isNewManualEntry {
            let safeEnd = max(draft.startedAt, endedAt)
            store.createManualTimeBlock(
                activityName: trimmedName,
                notes: draft.notes,
                categoryID: draft.categoryID,
                labelIDs: draft.labelIDs,
                startedAt: draft.startedAt,
                endedAt: safeEnd,
                adjustedDurationSeconds: useAdjustedDuration ? adjustedMinutes * 60 : nil,
                linkedTaskID: draft.linkedTaskID,
                linkedEventID: draft.linkedEventID
            )
        } else {
            draft.activityName = trimmedName
            if !draft.isActive {
                draft.endedAt = max(draft.startedAt, endedAt)
                draft.adjustedDurationSeconds = useAdjustedDuration ? adjustedMinutes * 60 : nil
            }
            store.updateTimeBlock(draft)
        }
    }
}
