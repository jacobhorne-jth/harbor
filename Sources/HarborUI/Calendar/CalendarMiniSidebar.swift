import SwiftUI
import HarborCore

public struct CalendarMiniSidebar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    @Binding public var anchorDate: Date
    public var nowReference: Date = Date()

    @State private var displayedMonth: Date
    @State private var colorPopoverCategoryID: UUID? = nil
    @State private var showingNewCategory: Bool = false
    @State private var showingBirthdaysSheet: Bool = false

    public init(
        store: HarborStore,
        anchorDate: Binding<Date>,
        nowReference: Date = Date()
    ) {
        self.store = store
        self._anchorDate = anchorDate
        self.nowReference = nowReference
        self._displayedMonth = State(initialValue: anchorDate.wrappedValue)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                miniMonthGrid

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                categoriesChecklist
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 14)
        }
        .frame(width: 202)
        .background(HarborTheme.panelBackground(colorScheme))
        .onChange(of: anchorDate) { _, newDate in
            let cal = Calendar.current
            if cal.component(.month, from: newDate) != cal.component(.month, from: displayedMonth)
                || cal.component(.year, from: newDate) != cal.component(.year, from: displayedMonth) {
                displayedMonth = newDate
            }
        }
        .sheet(isPresented: $showingNewCategory) {
            NewCategorySheet(store: store)
        }
    }

    // MARK: - Mini Month

    private var miniMonthGrid: some View {
        let cal = Calendar.current
        let days = CalendarLayout.monthGridDays(
            for: displayedMonth,
            weekStartsOn: store.settings.weekStartsOn,
            calendar: cal
        )
        let displayedMonthNum = cal.component(.month, from: displayedMonth)
        let weekHeaders = (0..<7).map { offset -> String in
            let weekday = ((store.settings.weekStartsOn - 1 + offset) % 7) + 1
            return String(RecurrenceRule.shortWeekdayName(weekday).prefix(1))
        }
        let gcalAccent = Color(red: 0.102, green: 0.451, blue: 0.910)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 2) {
                Text(HarborTheme.monthYearFormatter.string(from: displayedMonth))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)

                Spacer(minLength: 2)

                Button {
                    displayedMonth = cal.date(byAdding: .month, value: -1, to: displayedMonth) ?? displayedMonth
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 22)
                }
                .buttonStyle(.plain)

                Button {
                    displayedMonth = cal.date(byAdding: .month, value: 1, to: displayedMonth) ?? displayedMonth
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 22)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 3)

            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(weekHeaders.enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(height: 20)
                }

                ForEach(days, id: \.self) { day in
                    let inMonth = cal.component(.month, from: day) == displayedMonthNum
                    let isToday = cal.isDate(day, inSameDayAs: nowReference)
                    let isSelected = cal.isDate(day, inSameDayAs: anchorDate)

                    Button {
                        anchorDate = day
                    } label: {
                        Text("\(cal.component(.day, from: day))")
                            .font(.system(size: 11.5, weight: isToday || isSelected ? .semibold : .regular).monospacedDigit())
                            .foregroundStyle(
                                isToday ? Color.white : (inMonth ? Color.primary : Color.secondary.opacity(0.45))
                            )
                            .frame(width: 26, height: 26)
                            .background(
                                Group {
                                    if isToday {
                                        Circle().fill(gcalAccent)
                                    } else if isSelected {
                                        Circle().fill(HarborTheme.selectedSurface(colorScheme))
                                    }
                                }
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Categories & Tasks Toggles

    private var categoriesChecklist: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Categories")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.88))
                Spacer()
                Button {
                    showingNewCategory = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
                .help("New category")
            }
            .padding(.horizontal, 4)

            if store.activeCategories.isEmpty {
                Text("None yet")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 4)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(store.activeCategories) { cat in
                        let visible = !store.hiddenCategoryIDSet.contains(cat.id)
                        let color = Color(harborHex: cat.colorHex)
                        Button {
                            store.toggleCategoryVisibility(cat.id)
                        } label: {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 3.5)
                                        .fill(visible ? color : Color.clear)
                                        .frame(width: 15, height: 15)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 3.5)
                                                .strokeBorder(color, lineWidth: 1.6)
                                        )
                                    if visible {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                                Text(cat.name)
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(visible ? .primary : .secondary)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)
                        .contextMenu {
                            Button("Change color…") {
                                colorPopoverCategoryID = cat.id
                            }
                        }
                        .popover(
                            isPresented: Binding(
                                get: { colorPopoverCategoryID == cat.id },
                                set: { if !$0 && colorPopoverCategoryID == cat.id { colorPopoverCategoryID = nil } }
                            ),
                            arrowEdge: .trailing
                        ) {
                            CategoryColorPopover(
                                colorHex: Binding(
                                    get: { store.categoriesByID[cat.id]?.colorHex ?? cat.colorHex },
                                    set: { newHex in
                                        var updated = store.categoriesByID[cat.id] ?? cat
                                        updated.colorHex = newHex
                                        store.updateCategory(updated)
                                    }
                                )
                            )
                        }
                    }
                }
            }

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)
                .padding(.vertical, 6)

            // Tasks overlay toggle
            Button {
                store.updateSettings { $0.showTasksOnCalendar.toggle() }
            } label: {
                let on = store.settings.showTasksOnCalendar
                let color = HarborTheme.subtleAccent
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 3.5)
                            .fill(on ? color : Color.clear)
                            .frame(width: 15, height: 15)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3.5)
                                    .strokeBorder(color, lineWidth: 1.6)
                            )
                        if on {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                    Text("Tasks")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(on ? .primary : .secondary)
                    Spacer()
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .harborCursor(.pointingHand)

            // Holidays overlay toggle
            overlayToggleRow(
                title: "Holidays",
                isOn: store.settings.showHolidaysOnCalendar,
                color: Color(red: 0.063, green: 0.725, blue: 0.506)
            ) {
                store.updateSettings { $0.showHolidaysOnCalendar.toggle() }
            }

            // Birthdays overlay toggle + quick "+" button to dump birthdays
            HStack(spacing: 4) {
                overlayToggleRow(
                    title: "Birthdays",
                    isOn: store.settings.showBirthdaysOnCalendar,
                    color: Color(red: 0.925, green: 0.282, blue: 0.600)
                ) {
                    store.updateSettings { $0.showBirthdaysOnCalendar.toggle() }
                }

                Button {
                    showingBirthdaysSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
                .help("Manage birthdays")
            }
        }
        .sheet(isPresented: $showingBirthdaysSheet) {
            BirthdaysSheet(store: store)
        }
    }

    private func overlayToggleRow(
        title: String,
        isOn: Bool,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 3.5)
                        .fill(isOn ? color : Color.clear)
                        .frame(width: 15, height: 15)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3.5)
                                .strokeBorder(color, lineWidth: 1.6)
                        )
                    if isOn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(isOn ? .primary : .secondary)
                Spacer()
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .harborCursor(.pointingHand)
    }
}
