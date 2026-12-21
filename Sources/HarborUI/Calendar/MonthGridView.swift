import SwiftUI
import HarborCore

public struct MonthGridView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public let anchorDate: Date
    public let occurrences: [CalendarEventOccurrence]
    public var specialDays: [CalendarSpecialDay] = []
    public var nowReference: Date = Date()
    public let onSelectDay: (Date) -> Void
    public let onSelectEvent: (CalendarEvent) -> Void
    public var onSelectBirthday: (() -> Void)? = nil

    public init(
        store: HarborStore,
        anchorDate: Date,
        occurrences: [CalendarEventOccurrence],
        specialDays: [CalendarSpecialDay] = [],
        nowReference: Date = Date(),
        onSelectDay: @escaping (Date) -> Void,
        onSelectEvent: @escaping (CalendarEvent) -> Void,
        onSelectBirthday: (() -> Void)? = nil
    ) {
        self.store = store
        self.anchorDate = anchorDate
        self.occurrences = occurrences
        self.specialDays = specialDays
        self.nowReference = nowReference
        self.onSelectDay = onSelectDay
        self.onSelectEvent = onSelectEvent
        self.onSelectBirthday = onSelectBirthday
    }

    public var body: some View {
        let cal = Calendar.current
        let days = CalendarLayout.monthGridDays(for: anchorDate, weekStartsOn: store.settings.weekStartsOn, calendar: cal)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        let anchorMonth = cal.component(.month, from: anchorDate)
        let headerWeekdays = (0..<7).map { offset -> String in
            let weekday = ((store.settings.weekStartsOn - 1 + offset) % 7) + 1
            return RecurrenceRule.shortWeekdayName(weekday).uppercased()
        }
        let panelBg = HarborTheme.panelBackground(colorScheme)
        let headerBg = HarborTheme.panelHeaderBackground(colorScheme)
        let gridBorder = HarborTheme.border(colorScheme)

        let gcalAccent = Color(red: 0.102, green: 0.451, blue: 0.910) // #1A73E8
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(headerWeekdays, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
            }
            .background(panelBg)

            Rectangle()
                .fill(gridBorder)
                .frame(height: 1)

            GeometryReader { geo in
                let rowCount = max(1, days.count / 7)
                let cellHeight = max(84, geo.size.height / CGFloat(rowCount))

                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        let inMonth = cal.component(.month, from: day) == anchorMonth
                        let isToday = cal.isDate(day, inSameDayAs: nowReference)
                        let dayEvents = occurrencesFor(day: day, calendar: cal)
                        let daySpecials = specialDays.filter { cal.isDate($0.date, inSameDayAs: day) }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text("\(cal.component(.day, from: day))")
                                    .font(.system(size: 13, weight: isToday ? .semibold : .medium).monospacedDigit())
                                    .foregroundStyle(isToday ? Color.white : (inMonth ? Color.primary : Color.secondary.opacity(0.45)))
                                    .frame(width: 28, height: 28)
                                    .background(isToday ? gcalAccent : Color.clear, in: Circle())
                                Spacer()
                            }

                            ForEach(daySpecials.prefix(2)) { special in
                                let isBday = special.kind == .birthday
                                let sColor = isBday
                                    ? Color(red: 0.925, green: 0.282, blue: 0.600)
                                    : Color(red: 0.063, green: 0.725, blue: 0.506)
                                let pill = HStack(spacing: 3) {
                                    if isBday {
                                        Image(systemName: "birthday.cake.fill")
                                            .font(.system(size: 8.5))
                                    }
                                    Text(special.title)
                                        .font(.system(size: 10, weight: .semibold))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(colorScheme == .dark ? Color.white : sColor)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(sColor.opacity(colorScheme == .dark ? 0.28 : 0.13), in: RoundedRectangle(cornerRadius: 4))

                                if isBday, let onSelectBirthday {
                                    Button(action: onSelectBirthday) { pill }
                                        .buttonStyle(.plain)
                                        .harborCursor(.pointingHand)
                                } else {
                                    pill
                                }
                            }

                            let eventCap = max(1, 3 - min(2, daySpecials.count))
                            ForEach(dayEvents.prefix(eventCap)) { occ in
                                let fill = HarborTheme.eventFillColor(
                                    for: occ.event.categoryID,
                                    in: store.categoriesByID,
                                    colorScheme: colorScheme,
                                    isPast: occ.endAt <= nowReference
                                )
                                let ink = HarborTheme.contrastingInk(on: fill)
                                Button {
                                    onSelectEvent(occ.event)
                                } label: {
                                    Text(occ.event.title)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(ink)
                                        .lineLimit(1)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2.5)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(fill, in: RoundedRectangle(cornerRadius: 4))
                                }
                                .buttonStyle(.plain)
                                .harborCursor(.pointingHand)
                            }

                            if dayEvents.count > eventCap {
                                Text("+\(dayEvents.count - eventCap) more")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 4)
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(6)
                        .frame(height: cellHeight, alignment: .topLeading)
                        .background(inMonth ? panelBg : headerBg.opacity(0.65))
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onSelectDay(day)
                        }
                        .overlay(
                            Rectangle()
                                .strokeBorder(gridBorder, lineWidth: 0.5)
                        )
                    }
                }
            }
        }
        .background(panelBg)
    }

    private func occurrencesFor(day: Date, calendar: Calendar) -> [CalendarEventOccurrence] {
        let dayStart = calendar.startOfDay(for: day)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        return occurrences.filter { occ in
            if occ.event.isAllDay {
                let s = calendar.startOfDay(for: occ.startAt)
                let e = calendar.startOfDay(for: occ.endAt)
                return dayStart >= s && dayStart <= e
            }
            return occ.startAt < dayEnd && occ.endAt > dayStart
        }
    }
}
