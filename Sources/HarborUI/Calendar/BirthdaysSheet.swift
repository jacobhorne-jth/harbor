import SwiftUI
import HarborCore

/// Fast, minimal place to dump birthdays (name + month/day + optional year) that automatically recur on the calendar.
public struct BirthdaysSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Bindable public var store: HarborStore

    @State private var name: String = ""
    @State private var month: Int = Calendar.current.component(.month, from: Date())
    @State private var day: Int = Calendar.current.component(.day, from: Date())
    @State private var yearText: String = ""
    @FocusState private var nameFocused: Bool

    public init(store: HarborStore) {
        self.store = store
    }

    public var body: some View {
        let months = Calendar.current.monthSymbols
        let daysInMonth = maxDays(forMonth: month)

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Birthdays")
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 14)

            // Quick-dump input row
            HStack(spacing: 8) {
                HarborInputBox(height: 36) {
                    TextField("Name", text: $name)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .focused($nameFocused)
                        .onSubmit(addBirthday)
                }

                Picker("Month", selection: $month) {
                    ForEach(1...12, id: \.self) { m in
                        Text(months[m - 1]).tag(m)
                    }
                }
                .labelsHidden()
                .frame(width: 112)
                .onChange(of: month) { _, newMonth in
                    let maxD = maxDays(forMonth: newMonth)
                    if day > maxD { day = maxD }
                }

                Picker("Day", selection: $day) {
                    ForEach(1...daysInMonth, id: \.self) { d in
                        Text("\(d)").tag(d)
                    }
                }
                .labelsHidden()
                .frame(width: 60)

                HarborInputBox(height: 36) {
                    TextField("Year", text: $yearText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5).monospacedDigit())
                        .onSubmit(addBirthday)
                }
                .frame(width: 62)

                Button("Add", action: addBirthday)
                    .buttonStyle(HarborPrimaryButtonStyle())
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 14)

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            if store.birthdays.isEmpty {
                HarborEmptyState(
                    systemImage: "birthday.cake",
                    title: "No birthdays yet"
                )
                .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(store.birthdays.enumerated()), id: \.element.id) { idx, bday in
                            HStack(spacing: 10) {
                                Image(systemName: "birthday.cake.fill")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(Color(red: 0.925, green: 0.282, blue: 0.600))
                                    .frame(width: 18)

                                Text(bday.name)
                                    .font(.system(size: 14, weight: .medium))
                                    .lineLimit(1)

                                Spacer()

                                Text(bday.shortDateLabel)
                                    .font(.system(size: 13).monospacedDigit())
                                    .foregroundStyle(.secondary)

                                Button {
                                    store.deleteBirthday(id: bday.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 26, height: 26)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .harborCursor(.pointingHand)
                                .help("Delete birthday")
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 9)

                            if idx < store.birthdays.count - 1 {
                                Rectangle()
                                    .fill(HarborTheme.borderSubtle(colorScheme))
                                    .frame(height: 1)
                                    .padding(.leading, 48)
                            }
                        }
                    }
                }
            }
        }
        .frame(width: 520, height: 420)
        .background(HarborTheme.panelBackground(colorScheme))
        .onAppear {
            nameFocused = true
        }
    }

    private func maxDays(forMonth month: Int) -> Int {
        switch month {
        case 2: return 29
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    private func addBirthday() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let parsedYear = Int(yearText.trimmingCharacters(in: .whitespacesAndNewlines))
        let validYear = parsedYear.flatMap { (1900...2100).contains($0) ? $0 : nil }
        store.createBirthday(name: trimmed, month: month, day: day, birthYear: validYear)
        name = ""
        yearText = ""
        nameFocused = true
    }
}
