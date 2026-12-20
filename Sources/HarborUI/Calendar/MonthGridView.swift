import SwiftUI
import HarborCore

public struct MonthGridView: View {
    @Bindable public var store: HarborStore
    public let anchorDate: Date
    public let occurrences: [CalendarEventOccurrence]
    public var nowReference: Date = Date()
    public let onSelectDay: (Date) -> Void
    public let onSelectEvent: (CalendarEvent) -> Void

    public init(
        store: HarborStore,
        anchorDate: Date,
        occurrences: [CalendarEventOccurrence],
        nowReference: Date = Date(),
        onSelectDay: @escaping (Date) -> Void,
        onSelectEvent: @escaping (CalendarEvent) -> Void
    ) {
        self.store = store
        self.anchorDate = anchorDate
        self.occurrences = occurrences
        self.nowReference = nowReference
        self.onSelectDay = onSelectDay
        self.onSelectEvent = onSelectEvent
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

        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(headerWeekdays, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
            }

            Divider().opacity(0.6)

            GeometryReader { geo in
                let rowCount = max(1, days.count / 7)
                let cellHeight = max(84, geo.size.height / CGFloat(rowCount))

                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        let inMonth = cal.component(.month, from: day) == anchorMonth
                        let isToday = cal.isDate(day, inSameDayAs: nowReference)
                        let dayEvents = occurrencesFor(day: day, calendar: cal)

                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text("\(cal.component(.day, from: day))")
                                    .font(.system(size: 11.5, weight: isToday ? .semibold : .regular).monospacedDigit())
                                    .foregroundStyle(isToday ? Color.white : (inMonth ? Color.primary : Color.secondary.opacity(0.5)))
                                    .frame(width: 22, height: 22)
                                    .background(isToday ? Color.accentColor : Color.clear, in: Circle())
                                Spacer()
                            }

                            ForEach(dayEvents.prefix(3)) { occ in
                                let color = HarborTheme.categoryColor(for: occ.event.categoryID, in: store.categoriesByID)
                                Button {
                                    onSelectEvent(occ.event)
                                } label: {
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(color)
                                            .frame(width: 5, height: 5)
                                        Text(occ.event.title)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1.5)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(color.opacity(0.11), in: RoundedRectangle(cornerRadius: 3))
                                }
                                .buttonStyle(.plain)
                            }

                            if dayEvents.count > 3 {
                                Text("+\(dayEvents.count - 3) more")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 4)
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(6)
                        .frame(height: cellHeight, alignment: .topLeading)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onSelectDay(day)
                        }
                        .overlay(
                            Rectangle()
                                .strokeBorder(HarborTheme.hairline, lineWidth: 0.5)
                        )
                    }
                }
            }
        }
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
