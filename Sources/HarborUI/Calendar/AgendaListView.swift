import SwiftUI
import HarborCore

public struct AgendaListView: View {
    @Bindable public var store: HarborStore
    public let startDate: Date
    public let occurrences: [CalendarEventOccurrence]
    public var nowReference: Date = Date()
    public let onSelectEvent: (CalendarEvent) -> Void

    public init(
        store: HarborStore,
        startDate: Date,
        occurrences: [CalendarEventOccurrence],
        nowReference: Date = Date(),
        onSelectEvent: @escaping (CalendarEvent) -> Void
    ) {
        self.store = store
        self.startDate = startDate
        self.occurrences = occurrences
        self.nowReference = nowReference
        self.onSelectEvent = onSelectEvent
    }

    public var body: some View {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: occurrences) { occ in
            cal.startOfDay(for: occ.startAt)
        }
        let sortedDays = grouped.keys.sorted()

        ScrollView {
            if sortedDays.isEmpty {
                Text("No upcoming events")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 56)
            } else {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(sortedDays, id: \.self) { day in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(HarborTheme.fullDayFormatter.string(from: day))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(cal.isDate(day, inSameDayAs: nowReference) ? Color.accentColor : Color.primary)
                                if cal.isDate(day, inSameDayAs: nowReference) {
                                    Text("Today")
                                        .font(.caption2)
                                        .foregroundStyle(Color.accentColor)
                                }
                            }

                            Divider().opacity(0.55)

                            ForEach(grouped[day] ?? []) { occ in
                                let event = occ.event
                                let color = HarborTheme.categoryColor(for: event.categoryID, in: store.categoriesByID)
                                let isPast = !event.isAllDay && occ.endAt < nowReference
                                let isCurrent = !event.isAllDay && occ.startAt <= nowReference && occ.endAt > nowReference
                                let linkedTask = event.linkedTaskID.flatMap { store.tasksByID[$0] }

                                HStack(spacing: 12) {
                                    Text(event.isAllDay ? "All day" : "\(HarborTheme.timeFormatter.string(from: occ.startAt)) – \(HarborTheme.timeFormatter.string(from: occ.endAt))")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)
                                        .frame(width: 126, alignment: .leading)

                                    RoundedRectangle(cornerRadius: 1.5)
                                        .fill(isPast ? color.opacity(0.35) : color)
                                        .frame(width: 2.5, height: 18)

                                    Text(event.title)
                                        .font(.body)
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
                                .padding(.vertical, 6)
                                .padding(.horizontal, 6)
                                .background(
                                    isCurrent ? color.opacity(0.08) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 5)
                                )
                                .contentShape(Rectangle())
                                .onTapGesture { onSelectEvent(event) }
                            }
                        }
                    }
                }
                .frame(maxWidth: 780, alignment: .leading)
                .padding(24)
            }
        }
    }
}
