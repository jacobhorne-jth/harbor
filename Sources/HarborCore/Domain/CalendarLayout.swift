import Foundation

public struct PositionedEventOccurrence: Identifiable, Sendable, Equatable {
    public var id: String { occurrence.id }
    public let occurrence: CalendarEventOccurrence
    /// Fractional start hour in [0, 24].
    public let startHour: Double
    /// Fractional end hour in [0, 24].
    public let endHour: Double
    /// Zero-based column index within the overlap cluster.
    public let column: Int
    /// Total number of columns in the overlap cluster.
    public let columnCount: Int

    public init(
        occurrence: CalendarEventOccurrence,
        startHour: Double,
        endHour: Double,
        column: Int,
        columnCount: Int
    ) {
        self.occurrence = occurrence
        self.startHour = startHour
        self.endHour = endHour
        self.column = column
        self.columnCount = max(1, columnCount)
    }
}

public enum CalendarLayout {
    /// Computes non-overlapping horizontal columns for timed events on a single day.
    public static func layoutDayEvents(
        _ occurrences: [CalendarEventOccurrence],
        day: Date,
        calendar: Calendar = .current
    ) -> [PositionedEventOccurrence] {
        let dayStart = calendar.startOfDay(for: day)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86400)

        struct RawItem {
            let occurrence: CalendarEventOccurrence
            let startHour: Double
            let endHour: Double
        }

        let timed: [RawItem] = occurrences
            .filter { !$0.event.isAllDay && $0.startAt < dayEnd && $0.endAt > dayStart }
            .map { occ in
                let clampedStart = max(occ.startAt, dayStart)
                let clampedEnd = min(occ.endAt, dayEnd)
                let startSec = clampedStart.timeIntervalSince(dayStart)
                let endSec = max(startSec + 900, clampedEnd.timeIntervalSince(dayStart))
                return RawItem(
                    occurrence: occ,
                    startHour: startSec / 3600.0,
                    endHour: min(24.0, endSec / 3600.0)
                )
            }
            .sorted {
                if $0.startHour != $1.startHour { return $0.startHour < $1.startHour }
                return $0.endHour > $1.endHour
            }

        guard !timed.isEmpty else { return [] }

        // Partition into overlap clusters
        var clusters: [[RawItem]] = []
        var currentCluster: [RawItem] = []
        var clusterEnd: Double = -1

        for item in timed {
            if currentCluster.isEmpty || item.startHour < clusterEnd {
                currentCluster.append(item)
                clusterEnd = max(clusterEnd, item.endHour)
            } else {
                clusters.append(currentCluster)
                currentCluster = [item]
                clusterEnd = item.endHour
            }
        }
        if !currentCluster.isEmpty {
            clusters.append(currentCluster)
        }

        var output: [PositionedEventOccurrence] = []

        for cluster in clusters {
            var columnEndTimes: [Double] = []
            var assigned: [(RawItem, Int)] = []

            for item in cluster {
                if let reusable = columnEndTimes.firstIndex(where: { $0 <= item.startHour }) {
                    columnEndTimes[reusable] = item.endHour
                    assigned.append((item, reusable))
                } else {
                    let index = columnEndTimes.count
                    columnEndTimes.append(item.endHour)
                    assigned.append((item, index))
                }
            }

            let totalColumns = max(1, columnEndTimes.count)
            for (item, col) in assigned {
                output.append(
                    PositionedEventOccurrence(
                        occurrence: item.occurrence,
                        startHour: item.startHour,
                        endHour: item.endHour,
                        column: col,
                        columnCount: totalColumns
                    )
                )
            }
        }

        return output
    }

    public static func weekDays(
        containing date: Date,
        weekStartsOn: Int,
        calendar: Calendar = .current
    ) -> [Date] {
        var cal = calendar
        cal.firstWeekday = weekStartsOn == 2 ? 2 : 1
        let startOfDay = cal.startOfDay(for: date)
        let weekday = cal.component(.weekday, from: startOfDay)
        let offset = (weekday - cal.firstWeekday + 7) % 7
        guard let weekStart = cal.date(byAdding: .day, value: -offset, to: startOfDay) else {
            return [startOfDay]
        }
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: weekStart) }
    }

    public static func monthGridDays(
        for monthDate: Date,
        weekStartsOn: Int,
        calendar: Calendar = .current
    ) -> [Date] {
        var cal = calendar
        cal.firstWeekday = weekStartsOn == 2 ? 2 : 1
        guard let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: monthDate)),
              let monthRange = cal.range(of: .day, in: .month, for: monthStart) else {
            return []
        }

        let firstWeekday = cal.component(.weekday, from: monthStart)
        let leadingOffset = (firstWeekday - cal.firstWeekday + 7) % 7
        guard let gridStart = cal.date(byAdding: .day, value: -leadingOffset, to: monthStart) else {
            return []
        }

        let totalNeeded = leadingOffset + monthRange.count
        let rows = Int(ceil(Double(totalNeeded) / 7.0))
        let cellCount = max(35, rows * 7)

        return (0..<cellCount).compactMap { cal.date(byAdding: .day, value: $0, to: gridStart) }
    }
}
