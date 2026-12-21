import SwiftUI
import HarborCore

public struct HabitsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    private let nowReference: Date?

    @State private var weekOffset: Int = 0
    @State private var showingNewHabit = false
    @State private var editingHabit: Habit? = nil
    @State private var editingEntryTarget: HabitDayEditTarget? = nil
    @State private var hoveredHabitID: UUID? = nil

    public init(store: HarborStore, nowReference: Date? = nil) {
        self.store = store
        self.nowReference = nowReference
    }

    public var body: some View {
        let now = nowReference ?? Date()
        let cal = Calendar.current
        let endDay = cal.date(byAdding: .day, value: weekOffset * 7, to: cal.startOfDay(for: now)) ?? now
        let days = HabitAnalytics.recentDays(count: 7, endingAt: endDay, calendar: cal)
        let active = store.activeHabits

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header(days: days, now: now, calendar: cal)

                if active.isEmpty {
                    HarborEmptyState(
                        systemImage: "flame",
                        title: "No habits yet",
                        actionTitle: "New habit",
                        action: { showingNewHabit = true }
                    )
                    .frame(maxWidth: .infinity, minHeight: 280)
                    .background(HarborTheme.panelBackground(colorScheme), in: RoundedRectangle(cornerRadius: HarborTheme.panelRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
                            .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
                    )
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        dayHeaderRow(days: days, now: now, calendar: cal)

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
                    .background(HarborTheme.panelBackground(colorScheme))
                    .clipShape(RoundedRectangle(cornerRadius: HarborTheme.panelRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
                            .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
                    )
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
            .frame(maxWidth: 880, alignment: .leading)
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

    private func header(days: [Date], now: Date, calendar: Calendar) -> some View {
        HStack(spacing: 12) {
            Text("Habits")
                .font(.system(size: 27, weight: .bold))
                .tracking(-0.5)

            HStack(spacing: 2) {
                Button {
                    weekOffset -= 1
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11.5, weight: .semibold))
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
                .help("Previous week")

                Button {
                    weekOffset = min(0, weekOffset + 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(weekOffset < 0 ? Color.primary : Color.secondary.opacity(0.35))
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(weekOffset >= 0)
                .harborCursor(weekOffset < 0 ? .pointingHand : .arrow)
                .help("Next week")
            }

            if weekOffset < 0 {
                Button("Today") {
                    weekOffset = 0
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))
            }

            Spacer()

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

    private func dayHeaderRow(days: [Date], now: Date, calendar: Calendar) -> some View {
        HStack(spacing: 16) {
            Spacer()

            HStack(spacing: 8) {
                ForEach(days, id: \.self) { day in
                    let isToday = calendar.isDate(day, inSameDayAs: now)
                    VStack(spacing: 1) {
                        Text(String(HarborTheme.weekdayShortFormatter.string(from: day).prefix(1)).uppercased())
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(isToday ? Color.primary : Color.secondary)
                        Text("\(calendar.component(.day, from: day))")
                            .font(.system(size: 10.5, weight: isToday ? .bold : .medium).monospacedDigit())
                            .foregroundStyle(isToday ? Color.primary : Color.secondary.opacity(0.8))
                    }
                    .frame(width: 26)
                }
            }

            Color.clear.frame(width: 60, height: 1)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(HarborTheme.panelHeaderBackground(colorScheme))
    }

    private func habitRow(_ habit: Habit, days: [Date], now: Date, calendar: Calendar) -> some View {
        let entries = store.habitEntries(for: habit.id)
        let entryMap = HabitAnalytics.entryMap(for: habit.id, in: entries)
        let todayKey = HabitAnalytics.dayKey(for: now, calendar: calendar)
        let todayValue = entryMap[todayKey]?.value ?? 0
        let todayStatus = HabitAnalytics.status(for: habit, on: now, entriesByDay: entryMap, now: now, calendar: calendar)
        let streak = HabitAnalytics.currentStreak(for: habit, entries: entries, now: now, weekStartsOn: store.settings.weekStartsOn, calendar: calendar)
        let streakColor = HabitStatusStyle.streakColor(for: streak)
        let isHovered = hoveredHabitID == habit.id

        return HStack(spacing: 16) {
            // Today quick-check toggle + habit name
            HStack(spacing: 12) {
                todayCheckButton(
                    habit: habit,
                    status: todayStatus,
                    value: todayValue,
                    now: now,
                    calendar: calendar
                )

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(habit.name)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(todayStatus == .completed ? .secondary : .primary)
                            .lineLimit(1)

                        if let catHex = habit.categoryID.flatMap({ store.categoriesByID[$0]?.colorHex }) {
                            CategoryDot(colorHex: catHex, size: 7)
                        }
                    }

                    if habit.kind == .frequency {
                        let wk = HabitAnalytics.weeklyProgress(for: habit, containing: now, entries: entries, weekStartsOn: store.settings.weekStartsOn, calendar: calendar)
                        Text("\(wk.done)/\(wk.target) wk")
                            .font(.system(size: 11.5).monospacedDigit())
                            .foregroundStyle(wk.done >= wk.target ? HabitStatusStyle.completedGreen : .secondary)
                    } else if habit.kind.usesIncrementalValue && todayStatus == .partial {
                        Text("\(HabitDaySquare.formatNumber(todayValue))/\(HabitDaySquare.formatNumber(habit.targetValue))")
                            .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                            .foregroundStyle(HabitStatusStyle.partialYellow)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    editingHabit = habit
                }
                .harborCursor(.pointingHand)

                Spacer(minLength: 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Compact 7-day history strip
            HStack(spacing: 8) {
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
                        size: 26,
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

            // Streak
            HStack(spacing: 4) {
                Image(systemName: streak > 0 ? "flame.fill" : "flame")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(streakColor)
                Text(habit.kind == .frequency ? "\(streak)w" : "\(streak)d")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(streak > 0 ? Color.primary : Color.secondary)
            }
            .frame(width: 60, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(isHovered ? HarborTheme.hoverSurface(colorScheme).opacity(0.6) : Color.clear)
        .onHover { hovering in
            hoveredHabitID = hovering ? habit.id : (hoveredHabitID == habit.id ? nil : hoveredHabitID)
        }
        .contextMenu {
            Button("Edit habit…") { editingHabit = habit }
            Button("Edit today's entry…") { editingEntryTarget = HabitDayEditTarget(habit: habit, date: now) }
            Divider()
            Button(habit.isArchived ? "Restore" : "Archive") {
                store.archiveHabit(id: habit.id, archived: !habit.isArchived)
            }
            Button("Delete", role: .destructive) {
                store.deleteHabit(id: habit.id)
            }
        }
    }

    private func todayCheckButton(
        habit: Habit,
        status: HabitLogStatus,
        value: Double,
        now: Date,
        calendar: Calendar
    ) -> some View {
        let progress = habit.targetValue > 0 ? min(1, max(0, value / habit.targetValue)) : 0

        return Button {
            store.cycleHabitDay(habitID: habit.id, date: now, now: now, calendar: calendar)
        } label: {
            ZStack {
                switch status {
                case .completed:
                    Circle()
                        .fill(HabitStatusStyle.completedGreen)
                        .frame(width: 24, height: 24)
                    Image(systemName: "checkmark")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(Color.white)
                case .partial:
                    Circle()
                        .strokeBorder(HarborTheme.borderStrong(colorScheme), lineWidth: 2)
                        .frame(width: 24, height: 24)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(HabitStatusStyle.partialYellow, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 22, height: 22)
                case .missed:
                    Circle()
                        .fill(HabitStatusStyle.missedRed)
                        .frame(width: 24, height: 24)
                    Image(systemName: "xmark")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(Color.white)
                case .skipped:
                    Circle()
                        .fill(Color.secondary.opacity(0.28))
                        .frame(width: 24, height: 24)
                    Image(systemName: "minus")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                default:
                    Circle()
                        .strokeBorder(Color.secondary.opacity(0.55), lineWidth: 1.75)
                        .frame(width: 24, height: 24)
                }
            }
            .frame(width: 28, height: 28)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .harborCursor(.pointingHand)
        .help(status == .completed ? "Completed today" : "Log today")
        .contextMenu {
            Button("Mark Done") {
                store.logHabitDay(habitID: habit.id, date: now, value: habit.targetValue, isSkipped: false, isFailed: false, calendar: calendar)
            }
            Button("Edit entry…") {
                editingEntryTarget = HabitDayEditTarget(habit: habit, date: now)
            }
            Button("Rest / Skip") {
                store.toggleSkipHabitDay(habitID: habit.id, date: now, calendar: calendar)
            }
            if habit.kind == .avoidance {
                Button("Mark Missed") {
                    store.logHabitDay(habitID: habit.id, date: now, value: 0, isSkipped: false, isFailed: true, calendar: calendar)
                }
            }
            Divider()
            Button("Clear") {
                store.clearHabitDay(habitID: habit.id, date: now, calendar: calendar)
            }
        }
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
                if habit.kind == .avoidance {
                    let isClean = !isSkipped && !isFailed
                    Button {
                        isSkipped = false
                        isFailed = false
                        valueText = "1"
                    } label: {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(HabitStatusStyle.completedGreen)
                                .frame(width: 8, height: 8)
                            Text("Clean")
                        }
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                            .strokeBorder(isClean ? HabitStatusStyle.completedGreen : Color.clear, lineWidth: 1.5)
                    )

                    Button {
                        isSkipped = false
                        isFailed = true
                        valueText = ""
                    } label: {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(HabitStatusStyle.missedRed)
                                .frame(width: 8, height: 8)
                            Text("Slipped")
                        }
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                            .strokeBorder(isFailed ? HabitStatusStyle.missedRed : Color.clear, lineWidth: 1.5)
                    )

                    Button("Rest / Skip") {
                        isSkipped = true
                        isFailed = false
                        valueText = ""
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                            .strokeBorder(isSkipped ? Color.secondary : Color.clear, lineWidth: 1.5)
                    )
                } else {
                    Button("Done") {
                        isSkipped = false
                        isFailed = false
                        if habit.kind.usesIncrementalValue {
                            valueText = HabitDaySquare.formatNumber(habit.targetValue)
                        } else {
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
