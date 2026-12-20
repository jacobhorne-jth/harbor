import SwiftUI
import HarborCore

/// Todoist-style quick date popover with 1-click shortcuts, inline mini calendar, and optional time toggle.
public struct TaskDatePopover: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding public var date: Date?
    @Binding public var hasTime: Bool
    public var referenceDate: Date
    public var showsTimeOption: Bool
    public var onSelect: (() -> Void)?

    @State private var displayedMonth: Date
    @State private var editingTime: Bool
    @State private var hoveredPreset: String? = nil

    public init(
        date: Binding<Date?>,
        hasTime: Binding<Bool> = .constant(false),
        referenceDate: Date = Date(),
        showsTimeOption: Bool = true,
        onSelect: (() -> Void)? = nil
    ) {
        self._date = date
        self._hasTime = hasTime
        self.referenceDate = referenceDate
        self.showsTimeOption = showsTimeOption
        self.onSelect = onSelect
        let cal = Calendar.current
        let anchor = date.wrappedValue ?? referenceDate
        self._displayedMonth = State(initialValue: cal.date(from: cal.dateComponents([.year, .month], from: anchor)) ?? anchor)
        self._editingTime = State(initialValue: hasTime.wrappedValue)
    }

    public var body: some View {
        let cal = Calendar.current
        let presets = Self.quickPresets(from: referenceDate, calendar: cal)

        VStack(alignment: .leading, spacing: 0) {
            // Quick 1-click shortcuts
            VStack(alignment: .leading, spacing: 1) {
                ForEach(presets, id: \.id) { preset in
                    let isSelected = date.map { cal.isDate($0, inSameDayAs: preset.date) } ?? false
                    Button {
                        pickDate(preset.date, calendar: cal, closeOnPick: true)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: preset.icon)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(preset.color)
                                .frame(width: 18)
                            Text(preset.title)
                                .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(.primary)
                            Spacer(minLength: 8)
                            Text(preset.hint)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            hoveredPreset == preset.id || isSelected
                                ? HarborTheme.hoverSurface(colorScheme)
                                : Color.clear,
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .harborCursor(.pointingHand)
                    .onHover { hovering in
                        hoveredPreset = hovering ? preset.id : (hoveredPreset == preset.id ? nil : hoveredPreset)
                    }
                }

                if date != nil {
                    Button {
                        date = nil
                        hasTime = false
                        editingTime = false
                        onSelect?()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "nosign")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 18)
                            Text("No date")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            hoveredPreset == "none" ? HarborTheme.hoverSurface(colorScheme) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .harborCursor(.pointingHand)
                    .onHover { hoveredPreset = $0 ? "none" : (hoveredPreset == "none" ? nil : hoveredPreset) }
                }
            }
            .padding(6)

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            // Inline mini month grid
            miniCalendar(calendar: cal)
                .padding(.horizontal, 10)
                .padding(.vertical, 10)

            if showsTimeOption {
                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                HStack(spacing: 8) {
                    if editingTime {
                        DatePicker(
                            "",
                            selection: Binding(
                                get: { date ?? referenceDate },
                                set: { newVal in
                                    date = newVal
                                    hasTime = true
                                }
                            ),
                            displayedComponents: [.hourAndMinute]
                        )
                        .labelsHidden()
                        .controlSize(.small)

                        Spacer()

                        Button {
                            hasTime = false
                            editingTime = false
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)
                    } else {
                        Button {
                            if date == nil {
                                date = cal.date(bySettingHour: 9, minute: 0, second: 0, of: referenceDate) ?? referenceDate
                            }
                            hasTime = true
                            editingTime = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "clock")
                                    .font(.system(size: 12))
                                Text("Time")
                                    .font(.system(size: 12.5, weight: .medium))
                            }
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: 5))
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)

                        Spacer()
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            }
        }
        .frame(width: 248)
    }

    private func miniCalendar(calendar: Calendar) -> some View {
        let monthTitle = monthFormatter.string(from: displayedMonth)
        let days = CalendarLayout.monthGridDays(for: displayedMonth, weekStartsOn: 1, calendar: calendar)
        let currentMonth = calendar.component(.month, from: displayedMonth)
        let symbols = ["S", "M", "T", "W", "T", "F", "S"]
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

        return VStack(spacing: 8) {
            HStack {
                Text(monthTitle)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Button {
                    if let prev = calendar.date(byAdding: .month, value: -1, to: displayedMonth) {
                        displayedMonth = prev
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)

                Button {
                    if let next = calendar.date(byAdding: .month, value: 1, to: displayedMonth) {
                        displayedMonth = next
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
            }
            .padding(.horizontal, 2)

            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(symbols.enumerated()), id: \.offset) { _, sym in
                    Text(sym)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .frame(height: 18)
                }

                ForEach(days, id: \.self) { day in
                    let inMonth = calendar.component(.month, from: day) == currentMonth
                    let isToday = calendar.isDate(day, inSameDayAs: referenceDate)
                    let isSelected = date.map { calendar.isDate($0, inSameDayAs: day) } ?? false

                    Button {
                        pickDate(day, calendar: calendar, closeOnPick: !editingTime)
                    } label: {
                        Text("\(calendar.component(.day, from: day))")
                            .font(.system(size: 11.5, weight: isSelected || isToday ? .bold : .regular).monospacedDigit())
                            .foregroundStyle(
                                isSelected
                                    ? HarborTheme.inkOnPrimary(colorScheme)
                                    : (inMonth ? (isToday ? Color(red: 0.13, green: 0.77, blue: 0.37) : .primary) : .secondary.opacity(0.35))
                            )
                            .frame(width: 28, height: 26)
                            .background {
                                if isSelected {
                                    Circle().fill(HarborTheme.inkPrimary(colorScheme))
                                } else if isToday {
                                    Circle().strokeBorder(Color(red: 0.13, green: 0.77, blue: 0.37).opacity(0.65), lineWidth: 1.2)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .harborCursor(.pointingHand)
                }
            }
        }
    }

    private func pickDate(_ chosen: Date, calendar: Calendar, closeOnPick: Bool) {
        if hasTime, let existing = date {
            let comps = calendar.dateComponents([.hour, .minute], from: existing)
            date = calendar.date(bySettingHour: comps.hour ?? 9, minute: comps.minute ?? 0, second: 0, of: chosen) ?? chosen
        } else {
            date = calendar.startOfDay(for: chosen)
        }
        if closeOnPick {
            onSelect?()
        }
    }

    private var monthFormatter: DateFormatter {
        let df = DateFormatter()
        df.dateFormat = "MMMM yyyy"
        return df
    }

    public struct QuickPreset {
        public let id: String
        public let title: String
        public let icon: String
        public let color: Color
        public let date: Date
        public let hint: String
    }

    public static func quickPresets(from reference: Date, calendar: Calendar = .current) -> [QuickPreset] {
        let today = calendar.startOfDay(for: reference)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today

        let weekday = calendar.component(.weekday, from: today) // 1=Sun .. 7=Sat
        let daysToSaturday = (7 - weekday + 7) % 7
        let weekendOffset = daysToSaturday == 0 ? 7 : daysToSaturday
        let weekend = calendar.date(byAdding: .day, value: weekendOffset, to: today) ?? tomorrow

        let daysToMonday = (2 - weekday + 7) % 7
        let nextWeekOffset = daysToMonday == 0 ? 7 : daysToMonday
        let nextWeek = calendar.date(byAdding: .day, value: nextWeekOffset, to: today) ?? tomorrow

        let df = DateFormatter()
        df.dateFormat = "EEE"
        let shortMonth = DateFormatter()
        shortMonth.dateFormat = "EEE d"

        return [
            QuickPreset(
                id: "today",
                title: "Today",
                icon: "sun.max.fill",
                color: Color(red: 0.13, green: 0.77, blue: 0.37),
                date: today,
                hint: df.string(from: today)
            ),
            QuickPreset(
                id: "tomorrow",
                title: "Tomorrow",
                icon: "sunrise.fill",
                color: Color(red: 0.96, green: 0.62, blue: 0.04),
                date: tomorrow,
                hint: df.string(from: tomorrow)
            ),
            QuickPreset(
                id: "weekend",
                title: "This weekend",
                icon: "sofa.fill",
                color: Color(red: 0.23, green: 0.51, blue: 0.96),
                date: weekend,
                hint: df.string(from: weekend)
            ),
            QuickPreset(
                id: "nextweek",
                title: "Next week",
                icon: "calendar.badge.clock",
                color: Color(red: 0.55, green: 0.36, blue: 0.96),
                date: nextWeek,
                hint: shortMonth.string(from: nextWeek)
            )
        ]
    }
}
