import SwiftUI
import HarborCore

public struct HabitEditorSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Bindable public var store: HarborStore

    @State private var name: String
    @State private var kind: HabitKind
    @State private var targetText: String
    @State private var unit: String
    @State private var categoryID: UUID?
    @State private var weekdays: Set<Int>
    @State private var startDate: Date

    private let original: Habit?

    public init(store: HarborStore, habit: Habit?) {
        self.store = store
        self.original = habit
        self._name = State(initialValue: habit?.name ?? "")
        let initialKind = habit?.kind ?? .boolean
        self._kind = State(initialValue: initialKind)
        let targetVal = habit?.targetValue ?? initialKind.defaultTarget
        self._targetText = State(initialValue: targetVal == targetVal.rounded() ? "\(Int(targetVal))" : String(format: "%.1f", targetVal))
        self._unit = State(initialValue: habit?.unit ?? initialKind.defaultUnit)
        self._categoryID = State(initialValue: habit?.categoryID)
        let days = habit?.scheduledWeekdays ?? []
        self._weekdays = State(initialValue: days.isEmpty ? Set(1...7) : Set(days))
        self._startDate = State(initialValue: habit?.createdAt ?? Date())
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(original == nil ? "New Habit" : "Edit Habit")
                .font(.system(size: 17, weight: .semibold))

            HarborInputBox(height: 40) {
                TextField("Habit name", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Type")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                HarborSegmentedControl(
                    options: HabitKind.allCases,
                    selection: $kind,
                    title: { $0.displayName }
                )
                .onChange(of: kind) { _, newKind in
                    if original == nil {
                        let def = newKind.defaultTarget
                        targetText = def == def.rounded() ? "\(Int(def))" : "\(def)"
                        unit = newKind.defaultUnit
                    }
                }
            }

            if kind.usesIncrementalValue || kind == .frequency {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(kind == .frequency ? "Times per week" : "Daily target")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        HarborInputBox(height: 36) {
                            TextField("1", text: $targetText)
                                .textFieldStyle(.plain)
                                .font(.system(size: 14).monospacedDigit())
                        }
                        .frame(width: 110)
                    }

                    if kind != .frequency {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Unit")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                            HarborInputBox(height: 36) {
                                TextField(kind.defaultUnit, text: $unit)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 14))
                            }
                            .frame(width: 140)
                        }
                    }
                }
            }

            if kind != .frequency {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Days")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        ForEach(1...7, id: \.self) { day in
                            let selected = weekdays.contains(day)
                            Button {
                                if selected && weekdays.count > 1 {
                                    weekdays.remove(day)
                                } else {
                                    weekdays.insert(day)
                                }
                            } label: {
                                Text(String(RecurrenceRule.shortWeekdayName(day).prefix(1)))
                                    .font(.system(size: 12, weight: .semibold))
                                    .frame(width: 30, height: 30)
                                    .background(
                                        selected ? HarborTheme.inkPrimary(colorScheme) : HarborTheme.controlSurface(colorScheme),
                                        in: RoundedRectangle(cornerRadius: 6)
                                    )
                                    .foregroundStyle(selected ? HarborTheme.inkOnPrimary(colorScheme) : Color.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Category")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    CategoryPicker(
                        store: store,
                        selection: $categoryID,
                        noneTitle: "None",
                        style: .field
                    )
                    .frame(width: 210, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Start date")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    DatePicker(
                        "",
                        selection: $startDate,
                        in: ...Date(),
                        displayedComponents: [.date]
                    )
                    .labelsHidden()
                }
            }

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            HStack(spacing: 10) {
                if let original {
                    Button(role: .destructive) {
                        store.deleteHabit(id: original.id)
                        dismiss()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    .help("Delete habit")

                    Button(original.isArchived ? "Restore" : "Archive") {
                        store.archiveHabit(id: original.id, archived: !original.isArchived)
                        dismiss()
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                }

                Spacer()

                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)

                Button(original == nil ? "Add Habit" : "Save") {
                    save()
                    dismiss()
                }
                .buttonStyle(HarborPrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 470)
        .background(HarborTheme.panelBackground(colorScheme))
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let parsedTarget = Double(targetText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? kind.defaultTarget
        let target = max(1, parsedTarget)
        let schedule = (kind == .frequency || weekdays.count == 7) ? [] : weekdays.sorted()

        let normalizedStart = Calendar.current.startOfDay(for: startDate)

        if var existing = original {
            existing.name = trimmed
            existing.kind = kind
            existing.targetValue = target
            existing.unit = unit.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.categoryID = categoryID
            existing.scheduledWeekdays = schedule
            existing.createdAt = normalizedStart
            store.updateHabit(existing)
        } else {
            store.createHabit(
                name: trimmed,
                kind: kind,
                targetValue: target,
                unit: unit.trimmingCharacters(in: .whitespacesAndNewlines),
                categoryID: categoryID,
                scheduledWeekdays: schedule,
                createdAt: normalizedStart
            )
        }
    }
}
