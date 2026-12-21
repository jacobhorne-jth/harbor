import SwiftUI
import HarborCore

public struct AgendaListView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public let startDate: Date
    public let occurrences: [CalendarEventOccurrence]
    public var specialDays: [CalendarSpecialDay] = []
    public var nowReference: Date = Date()
    public let onSelectEvent: (CalendarEvent) -> Void
    public var onSelectBirthday: (() -> Void)? = nil

    public init(
        store: HarborStore,
        startDate: Date,
        occurrences: [CalendarEventOccurrence],
        specialDays: [CalendarSpecialDay] = [],
        nowReference: Date = Date(),
        onSelectEvent: @escaping (CalendarEvent) -> Void,
        onSelectBirthday: (() -> Void)? = nil
    ) {
        self.store = store
        self.startDate = startDate
        self.occurrences = occurrences
        self.specialDays = specialDays
        self.nowReference = nowReference
        self.onSelectEvent = onSelectEvent
        self.onSelectBirthday = onSelectBirthday
    }

    public var body: some View {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: occurrences) { occ in
            cal.startOfDay(for: occ.startAt)
        }
        let specialsByDay = Dictionary(grouping: specialDays) { item in
            cal.startOfDay(for: item.date)
        }
        let sortedDays = Array(Set(grouped.keys).union(specialsByDay.keys)).sorted()

        ScrollView {
            if sortedDays.isEmpty {
                HarborEmptyState(
                    systemImage: "calendar",
                    title: "No upcoming events"
                )
                .padding(.top, 48)
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(sortedDays, id: \.self) { day in
                        let daySpecials = specialsByDay[day] ?? []
                        let dayOccs = grouped[day] ?? []
                        HarborPanel(
                            title: HarborTheme.fullDayFormatter.string(from: day),
                            count: dayOccs.count + daySpecials.count
                        ) {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(daySpecials.enumerated()), id: \.element.id) { idx, special in
                                    let isBday = special.kind == .birthday
                                    let sColor = isBday
                                        ? Color(red: 0.925, green: 0.282, blue: 0.600)
                                        : Color(red: 0.063, green: 0.725, blue: 0.506)
                                    HStack(spacing: 12) {
                                        Text(isBday ? "Birthday" : "Holiday")
                                            .font(.system(size: 11.5, weight: .medium))
                                            .foregroundStyle(sColor)
                                            .frame(width: 128, alignment: .leading)
                                        RoundedRectangle(cornerRadius: 1.5)
                                            .fill(sColor)
                                            .frame(width: 3, height: 18)
                                        if isBday {
                                            Image(systemName: "birthday.cake.fill")
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(sColor)
                                        }
                                        Text(special.title)
                                            .font(.system(size: 13, weight: .medium))
                                        Spacer()
                                    }
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 9)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        if isBday { onSelectBirthday?() }
                                    }
                                    if idx < daySpecials.count - 1 || !dayOccs.isEmpty {
                                        Rectangle()
                                            .fill(HarborTheme.borderSubtle(colorScheme))
                                            .frame(height: 1)
                                    }
                                }

                                ForEach(Array(dayOccs.enumerated()), id: \.element.id) { idx, occ in
                                    let event = occ.event
                                    let color = HarborTheme.eventCategoryColor(for: event.categoryID, in: store.categoriesByID)
                                    let isPast = !event.isAllDay && occ.endAt < nowReference
                                    let isCurrent = !event.isAllDay && occ.startAt <= nowReference && occ.endAt > nowReference
                                    let linkedTask = event.linkedTaskID.flatMap { store.tasksByID[$0] }

                                    HStack(spacing: 12) {
                                        Text(event.isAllDay ? "All day" : "\(HarborTheme.timeFormatter.string(from: occ.startAt)) – \(HarborTheme.timeFormatter.string(from: occ.endAt))")
                                            .font(.system(size: 11.5, weight: isCurrent ? .semibold : .medium).monospacedDigit())
                                            .foregroundStyle(isCurrent ? color : Color.secondary)
                                            .frame(width: 128, alignment: .leading)

                                        RoundedRectangle(cornerRadius: 1.5)
                                            .fill(isPast ? color.opacity(0.35) : color)
                                            .frame(width: 3, height: 18)

                                        Text(event.title)
                                            .font(.system(size: 13, weight: isCurrent ? .semibold : .regular))
                                            .foregroundStyle(isPast ? .secondary : .primary)
                                            .strikethrough(linkedTask?.isCompleted == true)

                                        Spacer()

                                        if let catID = event.categoryID, let cat = store.categoriesByID[catID] {
                                            CategoryDotLabel(category: cat, font: .caption2)
                                        }

                                        if let linkedTask {
                                            Button {
                                                store.toggleTaskCompletion(id: linkedTask.id)
                                            } label: {
                                                Image(systemName: linkedTask.isCompleted ? "checkmark.circle.fill" : "circle")
                                                    .foregroundStyle(linkedTask.isCompleted ? Color.accentColor : Color.secondary)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.vertical, 9)
                                    .padding(.horizontal, 14)
                                    .background(isCurrent ? color.opacity(colorScheme == .dark ? 0.12 : 0.06) : Color.clear)
                                    .contentShape(Rectangle())
                                    .onTapGesture { onSelectEvent(event) }

                                    if idx < (grouped[day] ?? []).count - 1 {
                                        Rectangle()
                                            .fill(HarborTheme.borderSubtle(colorScheme))
                                            .frame(height: 1)
                                    }
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: 820, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .background(HarborTheme.canvasBackground(colorScheme))
    }
}
