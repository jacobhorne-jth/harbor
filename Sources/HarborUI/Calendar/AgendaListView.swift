import SwiftUI
import HarborCore

public struct AgendaListView: View {
    @Environment(\.colorScheme) private var colorScheme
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
                HarborEmptyState(
                    systemImage: "calendar",
                    title: "No upcoming events"
                )
                .padding(.top, 48)
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(sortedDays, id: \.self) { day in
                        HarborPanel(
                            title: HarborTheme.fullDayFormatter.string(from: day),
                            count: (grouped[day] ?? []).count
                        ) {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array((grouped[day] ?? []).enumerated()), id: \.element.id) { idx, occ in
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
