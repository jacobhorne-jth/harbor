import SwiftUI
import HarborCore

public enum HabitsRange: String, CaseIterable, Identifiable {
    case week = "7 Days"
    case twoWeeks = "14 Days"
    case month = "30 Days"

    public var id: String { rawValue }
    public var dayCount: Int {
        switch self {
        case .week: return 7
        case .twoWeeks: return 14
        case .month: return 30
        }
    }
}

public struct HabitsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    private let nowReference: Date?

    @State private var range: HabitsRange = .twoWeeks
    @State private var periodOffset: Int = 0
    @State private var showingNewHabit = false
    @State private var editingHabit: Habit? = nil
    @State private var editingEntryTarget: HabitDayEditTarget? = nil

    public init(store: HarborStore, nowReference: Date? = nil) {
        self.store = store
        self.nowReference = nowReference
    }

    public var body: some View {
        let now = nowReference ?? Date()
        let cal = Calendar.current
        let endDay = cal.date(byAdding: .day, value: periodOffset * range.dayCount, to: cal.startOfDay(for: now)) ?? now
        let days = HabitAnalytics.recentDays(count: range.dayCount, endingAt: endDay, calendar: cal)
        let active = store.activeHabits

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                HarborPanel(
                    title: "Habits",
                    count: active.count,
                    trailing: {
                        legendStrip
                    }
                ) {
                    if active.isEmpty {
                        HarborEmptyState(
                            systemImage: "flame",
                            title: "No habits yet",
                            actionTitle: "New habit",
                            action: { showingNewHabit = true }
                        )
                        .frame(minHeight: 240)
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            columnHeaderRow(days: days, now: now, calendar: cal)

                            Rectangle()
                                .fill(HarborTheme.borderSubtle(colorScheme))
                                .frame(height: 1)

                            ForEach(Array(active.enumerated()), id: \.element.id) { idx, habit in
                                habitRow(habit, days: days, now: now, calendar: cal)

                                if idx < active.count - 1 {
                                    Rectangle()
                                        .fill(HarborTheme.borderSubtle(colorScheme))
                                        .frame(height: 1)
                                }
                            }
                        }
                    }
                }

                if !store.archivedHabits.isEmpty {
                    HarborPanel(title: "Archived", count: store.archivedHabits.count) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(store.archivedHabits.enumerated()), id: \.element.id) { idx, habit in
                                HStack(spacing: 12) {
                                    CategoryDot(colorHex: habit.categoryID.flatMap { store.categoriesByID[$0]?.colorHex }, size: 8)
                                    Text(habit.name)
                                        .font(.system(size: 14))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Button("Restore") {
                                        store.archiveHabit(id: habit.id, archived: false)
                                    }
                                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                                }
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                if idx < store.archivedHabits.count - 1 {
                                    Rectangle()
                                        .fill(HarborTheme.borderSubtle(colorScheme))
                                        .frame(height: 1)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .frame(maxWidth: HarborTheme.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(HarborTheme.canvasBackground(colorScheme))
        .sheet(isPresented: $showingNewHabit) {
            HabitEditorSheet(store: store, habit: nil)
        }
        .sheet(item: $editingHabit) { habit in
            HabitEditorSheet(store: store, habit: habit)
        }
        .sheet(item: $editingEntryTarget) { target in
            HabitDayEditorSheet(store: store, habit: target.habit, date: target.date)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text("Habits")
                .font(.system(size: 27, weight: .bold))
                .tracking(-0.5)

            if periodOffset < 0 {
                Button("Today") {
                    periodOffset = 0
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))
            }

            HStack(spacing: 2) {
                Button {
                    periodOffset -= 1
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11.5, weight: .semibold))
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
                .help("Previous period")

                Button {
                    periodOffset = min(0, periodOffset + 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(periodOffset < 0 ? Color.primary : Color.secondary.opacity(0.35))
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(periodOffset >= 0)
                .harborCursor(periodOffset < 0 ? .pointingHand : .arrow)
                .help("Next period")
            }

            Spacer()

            HarborSegmentedControl(
                options: HabitsRange.allCases,
                selection: $range,
                title: { $0.rawValue }
            )
            .onChange(of: range) { _, _ in
                periodOffset = 0
            }

            Button {
                showingNewHabit = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("Habit")
                }
            }
            .buttonStyle(HarborPrimaryButtonStyle())
        }
    }

    private var legendStrip: some View {
        HStack(spacing: 12) {
            legendItem(color: HabitStatusStyle.completedGreen, label: "Done")
            legendItem(color: HabitStatusStyle.partialYellow, label: "Partial")
            legendItem(color: HabitStatusStyle.missedRed, label: "Missed")
            legendItem(color: Color.secondary.opacity(0.45), label: "Rest")
        }
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2.5)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }

    private func columnHeaderRow(days: [Date], now: Date, calendar: Calendar) -> some View {
        let cellSize: CGFloat = range == .month ? 14 : (range == .twoWeeks ? 22 : 28)
        let spacing: CGFloat = range == .month ? 3 : 6

        return HStack(spacing: 14) {
            Text("HABIT")
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: spacing) {
                ForEach(days, id: \.self) { day in
                    let isToday = calendar.isDate(day, inSameDayAs: now)
                    VStack(spacing: 2) {
                        if range != .month {
                            Text(String(HarborTheme.weekdayShortFormatter.string(from: day).prefix(1)).uppercased())
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(isToday ? Color.primary : Color.secondary)
                        }
                        if range != .month || calendar.component(.day, from: day) % 5 == 0 || isToday {
                            Text("\(calendar.component(.day, from: day))")
                                .font(.system(size: range == .month ? 8.5 : 10, weight: isToday ? .bold : .medium).monospacedDigit())
                                .foregroundStyle(isToday ? Color.primary : Color.secondary.opacity(0.85))
                        } else {
                            Text(" ")
                                .font(.system(size: 8.5))
                        }
                    }
                    .frame(width: cellSize)
                }
            }

            Text("STREAK")
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(.secondary)
                .frame(width: 62, alignment: .trailing)

            Text("30D")
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(.secondary.opacity(0.55))
                .frame(width: 44, alignment: .trailing)

            Color.clear.frame(width: 28, height: 1)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(HarborTheme.controlSurface(colorScheme).opacity(0.45))
    }

    private func habitRow(_ habit: Habit, days: [Date], now: Date, calendar: Calendar) -> some View {
        let entries = store.habitEntries(for: habit.id)
        let entryMap = HabitAnalytics.entryMap(for: habit.id, in: entries)
        let todayKey = HabitAnalytics.dayKey(for: now, calendar: calendar)
        let todayValue = entryMap[todayKey]?.value ?? 0
        let todayStatus = HabitAnalytics.status(for: habit, on: now, entriesByDay: entryMap, now: now, calendar: calendar)
        let streak = HabitAnalytics.currentStreak(for: habit, entries: entries, now: now, weekStartsOn: store.settings.weekStartsOn, calendar: calendar)
        let rate = HabitAnalytics.completionRate(for: habit, dayCount: 30, entries: entries, now: now, calendar: calendar)
        let cellSize: CGFloat = range == .month ? 14 : (range == .twoWeeks ? 22 : 28)
        let spacing: CGFloat = range == .month ? 3 : 6
        let catColorHex = habit.categoryID.flatMap { store.categoriesByID[$0]?.colorHex }
        let streakColor = HabitStatusStyle.streakColor(for: streak)

        return HStack(spacing: 14) {
            HStack(spacing: 10) {
                CategoryDot(colorHex: catColorHex, size: 9)

                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.name)
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if habit.kind == .frequency {
                        let wk = HabitAnalytics.weeklyProgress(for: habit, containing: now, entries: entries, weekStartsOn: store.settings.weekStartsOn, calendar: calendar)
                        Text("\(wk.done)/\(wk.target) this week")
                            .font(.system(size: 11.5).monospacedDigit())
                            .foregroundStyle(wk.done >= wk.target ? HabitStatusStyle.completedGreen : Color.secondary)
                    } else if habit.kind.usesIncrementalValue {
                        let unitText = habit.unit.trimmingCharacters(in: .whitespacesAndNewlines)
                        let ratioText = "\(HabitDaySquare.formatNumber(todayValue))/\(HabitDaySquare.formatNumber(habit.targetValue))"
                        let fullText = unitText.isEmpty ? ratioText : "\(ratioText) \(unitText)"
                        Text(fullText)
                            .font(.system(size: 11.5, weight: todayStatus == .partial ? .semibold : .regular).monospacedDigit())
                            .foregroundStyle(
                                todayStatus == .completed
                                    ? HabitStatusStyle.completedGreen
                                    : (todayStatus == .partial ? HabitStatusStyle.partialYellow : Color.secondary)
                            )
                    } else if !habit.targetSummary.isEmpty {
                        Text(habit.targetSummary)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                editingHabit = habit
            }

            HStack(spacing: spacing) {
                ForEach(days, id: \.self) { day in
                    let dayKey = HabitAnalytics.dayKey(for: day, calendar: calendar)
                    let val = entryMap[dayKey]?.value ?? 0
                    let st = HabitAnalytics.status(for: habit, on: day, entriesByDay: entryMap, now: now, calendar: calendar)
                    let isToday = calendar.isDate(day, inSameDayAs: now)
                    HabitDaySquare(
                        status: st,
                        value: val,
                        targetValue: habit.targetValue,
                        unit: habit.unit,
                        size: cellSize,
                        isToday: isToday,
                        action: {
                            store.cycleHabitDay(habitID: habit.id, date: day, now: now, calendar: calendar)
                        },
                        onMarkDone: {
                            store.logHabitDay(habitID: habit.id, date: day, value: habit.targetValue, isSkipped: false, isFailed: false, calendar: calendar)
                        },
                        onMarkMissed: habit.kind == .avoidance ? {
                            store.logHabitDay(habitID: habit.id, date: day, value: 0, isSkipped: false, isFailed: true, calendar: calendar)
                        } : nil,
                        onEditEntry: {
                            editingEntryTarget = HabitDayEditTarget(habit: habit, date: day)
                        },
                        onToggleSkip: {
                            store.toggleSkipHabitDay(habitID: habit.id, date: day, calendar: calendar)
                        },
                        onClear: {
                            store.clearHabitDay(habitID: habit.id, date: day, calendar: calendar)
                        }
                    )
                }
            }

            HStack(spacing: 3) {
                Image(systemName: streak > 0 ? "flame.fill" : "flame")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(streakColor)
                Text(habit.kind == .frequency ? "\(streak)w" : "\(streak)d")
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(streak > 0 ? Color.primary : Color.secondary)
            }
            .frame(width: 62, alignment: .trailing)

            Text("\(Int((rate * 100).rounded()))%")
                .font(.system(size: 12, weight: .regular).monospacedDigit())
                .foregroundStyle(.secondary.opacity(0.42))
                .frame(width: 44, alignment: .trailing)

            Button {
                editingHabit = habit
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}

private struct HabitDayEditTarget: Identifiable {
    var id: String { "\(habit.id.uuidString)_\(HabitAnalytics.dayKey(for: date))" }
    let habit: Habit
    let date: Date
}

private struct HabitDayEditorSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: HarborStore
    let habit: Habit
    let date: Date

    @State private var valueText: String
    @State private var isSkipped: Bool
    @State private var isFailed: Bool
    @State private var notes: String

    init(store: HarborStore, habit: Habit, date: Date) {
        self.store = store
        self.habit = habit
        self.date = date
        let key = HabitAnalytics.dayKey(for: date)
        let existing = store.habitEntries.first { $0.habitID == habit.id && $0.dayKey == key }
        let val = existing?.value ?? 0
        self._valueText = State(initialValue: val == 0 ? "" : HabitDaySquare.formatNumber(val))
        self._isSkipped = State(initialValue: existing?.isSkipped ?? false)
        self._isFailed = State(initialValue: existing?.isFailed ?? false)
        self._notes = State(initialValue: existing?.notes ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.system(size: 16.5, weight: .semibold))
                Text(HarborTheme.fullDayFormatter.string(from: date))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }

            if habit.kind.usesIncrementalValue {
                VStack(alignment: .leading, spacing: 6) {
                    let targetStr = HabitDaySquare.formatNumber(habit.targetValue)
                    let label = habit.unit.isEmpty ? "Value (target \(targetStr))" : "Value (target \(targetStr) \(habit.unit))"
                    Text(label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    HarborInputBox(height: 38) {
                        TextField("0", text: $valueText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 14).monospacedDigit())
                    }
                }
            }

            HStack(spacing: 8) {
                Button("Done") {
                    isSkipped = false
                    isFailed = false
                    if habit.kind.usesIncrementalValue {
                        valueText = HabitDaySquare.formatNumber(habit.targetValue)
                    } else if habit.kind != .avoidance {
                        valueText = "1"
                    }
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))

                Button("Rest / Skip") {
                    isSkipped = true
                    isFailed = false
                    valueText = ""
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))

                if habit.kind == .avoidance {
                    Button("Slipped") {
                        isSkipped = false
                        isFailed = true
                        valueText = ""
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Notes")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                HarborInputBox(height: nil) {
                    TextField("Optional", text: $notes, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                        .lineLimit(2...4)
                }
            }

            HStack {
                Button("Clear") {
                    store.clearHabitDay(habitID: habit.id, date: date)
                    dismiss()
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))

                Spacer()

                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())

                Button("Save") {
                    let parsed = Double(valueText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
                    let key = HabitAnalytics.dayKey(for: date)
                    let existing = store.habitEntries.first { $0.habitID == habit.id && $0.dayKey == key }
                    let entry = HabitEntry(
                        id: existing?.id ?? UUID(),
                        habitID: habit.id,
                        dayKey: key,
                        value: isSkipped || isFailed ? 0 : max(0, parsed),
                        isSkipped: isSkipped,
                        isFailed: isFailed,
                        notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                        updatedAt: Date()
                    )
                    store.saveHabitEntry(entry)
                    dismiss()
                }
                .buttonStyle(HarborPrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 390)
        .background(HarborTheme.panelBackground(colorScheme))
    }
}
