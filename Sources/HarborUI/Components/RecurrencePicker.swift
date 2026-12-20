import SwiftUI
import HarborCore

public struct RecurrencePickerView: View {
    @Binding public var rule: RecurrenceRule?

    @State private var enabled: Bool = false
    @State private var frequency: RecurrenceFrequency = .weekly
    @State private var interval: Int = 1
    @State private var weekdays: Set<Int> = []
    @State private var hasEndDate: Bool = false
    @State private var endDate: Date = Calendar.current.date(byAdding: .month, value: 1, to: Date()) ?? Date()

    public init(rule: Binding<RecurrenceRule?>) {
        self._rule = rule
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Repeat", isOn: $enabled)
                .onChange(of: enabled) { _, newValue in
                    syncOut(isEnabled: newValue)
                }

            if enabled {
                HStack(spacing: 8) {
                    Picker("", selection: $frequency) {
                        ForEach(RecurrenceFrequency.allCases) { freq in
                            Text(freq.displayName).tag(freq)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 110)

                    Stepper(value: $interval, in: 1...52) {
                        Text("Every \(interval)")
                            .monospacedDigit()
                            .font(.callout)
                    }
                }
                .onChange(of: frequency) { _, _ in syncOut(isEnabled: enabled) }
                .onChange(of: interval) { _, _ in syncOut(isEnabled: enabled) }

                if frequency == .weekly {
                    HStack(spacing: 4) {
                        ForEach(1...7, id: \.self) { day in
                            let selected = weekdays.contains(day)
                            Button {
                                if selected {
                                    weekdays.remove(day)
                                } else {
                                    weekdays.insert(day)
                                }
                                syncOut(isEnabled: enabled)
                            } label: {
                                Text(RecurrenceRule.shortWeekdayName(day).prefix(2))
                                    .font(.caption.weight(selected ? .semibold : .regular))
                                    .frame(width: 28, height: 24)
                                    .background(
                                        selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05),
                                        in: RoundedRectangle(cornerRadius: 4)
                                    )
                                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: 8) {
                    Toggle("Ends", isOn: $hasEndDate)
                        .font(.callout)
                    if hasEndDate {
                        DatePicker("", selection: $endDate, displayedComponents: .date)
                            .labelsHidden()
                    }
                }
                .onChange(of: hasEndDate) { _, _ in syncOut(isEnabled: enabled) }
                .onChange(of: endDate) { _, _ in syncOut(isEnabled: enabled) }
            }
        }
        .onAppear {
            load(from: rule)
        }
    }

    private func load(from existing: RecurrenceRule?) {
        if let existing {
            enabled = true
            frequency = existing.frequency
            interval = existing.interval
            weekdays = Set(existing.weekdays)
            if let end = existing.endDate {
                hasEndDate = true
                endDate = end
            } else {
                hasEndDate = false
            }
        } else {
            enabled = false
        }
    }

    private func syncOut(isEnabled: Bool) {
        if !isEnabled {
            rule = nil
            return
        }
        rule = RecurrenceRule(
            frequency: frequency,
            interval: interval,
            weekdays: frequency == .weekly ? Array(weekdays).sorted() : [],
            endDate: hasEndDate ? endDate : nil
        )
    }
}
