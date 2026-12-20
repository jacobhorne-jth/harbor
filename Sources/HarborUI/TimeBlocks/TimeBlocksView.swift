import SwiftUI
import Charts
import HarborCore

public struct TimeBlocksView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore

    @State private var preset: TimeRangePreset = .week
    @State private var anchorDate: Date
    @State private var customStart: Date
    @State private var customEnd: Date
    @State private var showingStartSheet = false
    @State private var editingDraft: BlockDraft? = nil
    private let nowReference: Date?

    public init(store: HarborStore, initialDate: Date = Date(), nowReference: Date? = nil) {
        self.store = store
        self._anchorDate = State(initialValue: initialDate)
        self._customStart = State(initialValue: Calendar.current.date(byAdding: .day, value: -6, to: initialDate) ?? initialDate)
        self._customEnd = State(initialValue: initialDate)
        self.nowReference = nowReference
    }

    public var body: some View {
        let now = nowReference ?? Date()
        let cal = Calendar.current
        let range = TimeBlockAnalytics.intervalRange(
            for: preset,
            anchor: anchorDate,
            customStart: customStart,
            customEnd: customEnd,
            weekStartsOn: store.settings.weekStartsOn,
            calendar: cal
        )
        let completedInRange = store.timeBlocks
            .filter { !$0.isActive && range.contains($0.startedAt) }
            .sorted { $0.startedAt > $1.startedAt }
        let summary = TimeBlockAnalytics.summarize(
            blocks: store.timeBlocks,
            categories: store.categories,
            in: range,
            now: now,
            calendar: cal
        )

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                if let activeBlock = store.activeTimeBlock {
                    ActiveTimeBlockBar(
                        block: activeBlock,
                        categoriesByID: store.categoriesByID,
                        nowOverride: nowReference,
                        onStop: {
                            if let stopped = store.stopActiveTimeBlock(at: nowReference ?? Date()) {
                                editingDraft = BlockDraft(block: stopped, isNew: false)
                            }
                        },
                        onEdit: {
                            editingDraft = BlockDraft(block: activeBlock, isNew: false)
                        }
                    )
                }

                rangeBar

                summaryPanel(summary)

                historyPanel(completedInRange, calendar: cal)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .frame(maxWidth: HarborTheme.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(HarborTheme.canvasBackground(colorScheme))
        .sheet(isPresented: $showingStartSheet) {
            StartTimeBlockSheet(store: store)
        }
        .sheet(item: $editingDraft) { draft in
            TimeBlockEditorSheet(store: store, block: draft.block, isNewManualEntry: draft.isNew)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text("Time Blocks")
                .font(.system(size: 27, weight: .bold))
                .tracking(-0.5)

            Spacer()

            Button("Log Block") {
                let end = nowReference ?? Date()
                let start = end.addingTimeInterval(-3600)
                let manual = TimeBlock(startedAt: start, endedAt: end, adjustedDurationSeconds: 3600)
                editingDraft = BlockDraft(block: manual, isNew: true)
            }
            .buttonStyle(HarborSecondaryButtonStyle())

            Button {
                showingStartSheet = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 11))
                    Text("Start")
                }
            }
            .buttonStyle(HarborPrimaryButtonStyle())
        }
    }

    private var rangeBar: some View {
        HStack(spacing: 14) {
            HarborSegmentedControl(
                options: TimeRangePreset.allCases,
                selection: $preset,
                title: { $0.displayName }
            )

            if preset == .custom {
                DatePicker("", selection: $customStart, displayedComponents: .date)
                    .labelsHidden()
                    .controlSize(.large)
                Text("–").foregroundStyle(.secondary)
                DatePicker("", selection: $customEnd, displayedComponents: .date)
                    .labelsHidden()
                    .controlSize(.large)
            } else {
                HStack(spacing: 4) {
                    Button { shift(direction: -1) } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 10)
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))

                    Button("Today") {
                        anchorDate = nowReference ?? Date()
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))

                    Button { shift(direction: 1) } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 10)
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                }

                Text(rangeTitle)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }

    private func summaryPanel(_ summary: TimeBlockSummary) -> some View {
        HarborPanel(title: "Summary", count: summary.blockCount) {
            HStack(alignment: .top, spacing: 32) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(TimeBlockAnalytics.formatCompactDuration(summary.totalSeconds))
                            .font(.system(size: 34, weight: .bold).monospacedDigit())
                            .tracking(-0.6)
                        Text("\(summary.blockCount) \(summary.blockCount == 1 ? "block" : "blocks")")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }

                    if summary.byCategory.isEmpty {
                        Text("No tracked time in this range")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(alignment: .leading, spacing: 11) {
                            ForEach(summary.byCategory) { item in
                                let color = item.category.map { Color(harborHex: $0.colorHex) } ?? HarborTheme.subtleAccent
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        CategoryDotLabel(
                                            category: item.category,
                                            fallbackText: "Uncategorized",
                                            font: .system(size: 13.5, weight: .medium)
                                        )
                                        Spacer()
                                        Text(TimeBlockAnalytics.formatCompactDuration(item.totalSeconds))
                                            .font(.system(size: 13.5, weight: .semibold).monospacedDigit())
                                        Text("\(Int((item.percentage * 100).rounded()))%")
                                            .font(.system(size: 12.5).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .frame(width: 40, alignment: .trailing)
                                    }

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(HarborTheme.controlSurface(colorScheme))
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(color)
                                                .frame(width: max(4, geo.size.width * item.percentage))
                                        }
                                    }
                                    .frame(height: 7)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if summary.dailyTotals.count > 1 && summary.totalSeconds > 0 {
                    Chart(summary.dailyTotals) { entry in
                        BarMark(
                            x: .value("Day", entry.day, unit: .day),
                            y: .value("Hours", Double(entry.totalSeconds) / 3600.0)
                        )
                        .foregroundStyle(HarborTheme.inkPrimary(colorScheme).opacity(colorScheme == .dark ? 0.85 : 0.80))
                        .cornerRadius(3)
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day, count: summary.dailyTotals.count > 10 ? 5 : 1)) { value in
                            if let date = value.as(Date.self) {
                                AxisValueLabel {
                                    Text(summary.dailyTotals.count > 10 ? "\(Calendar.current.component(.day, from: date))" : HarborTheme.weekdayShortFormatter.string(from: date))
                                        .font(.system(size: 11.5))
                                }
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            if let hours = value.as(Double.self) {
                                AxisValueLabel {
                                    Text("\(Int(hours))h")
                                        .font(.system(size: 11.5).monospacedDigit())
                                }
                            }
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                                .foregroundStyle(HarborTheme.borderSubtle(colorScheme))
                        }
                    }
                    .frame(width: 360, height: 170)
                }
            }
            .padding(22)
        }
    }

    private func historyPanel(_ blocks: [TimeBlock], calendar: Calendar) -> some View {
        HarborPanel(title: "History", count: blocks.count) {
            if blocks.isEmpty {
                HarborEmptyState(
                    systemImage: "clock",
                    title: "No completed blocks"
                )
            } else {
                let grouped = Dictionary(grouping: blocks) { calendar.startOfDay(for: $0.startedAt) }
                let days = grouped.keys.sorted(by: >)

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(days.enumerated()), id: \.element) { dayIdx, day in
                        Text(HarborTheme.fullDayFormatter.string(from: day).uppercased())
                            .font(.system(size: 11.5, weight: .semibold))
                            .tracking(0.5)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(HarborTheme.controlSurface(colorScheme).opacity(0.65))

                        Rectangle()
                            .fill(HarborTheme.borderSubtle(colorScheme))
                            .frame(height: 1)

                        let dayBlocks = grouped[day] ?? []
                        ForEach(Array(dayBlocks.enumerated()), id: \.element.id) { idx, block in
                            historyRow(block)
                            if idx < dayBlocks.count - 1 || dayIdx < days.count - 1 {
                                Rectangle()
                                    .fill(HarborTheme.borderSubtle(colorScheme))
                                    .frame(height: 1)
                            }
                        }
                    }
                }
            }
        }
    }

    private func historyRow(_ block: TimeBlock) -> some View {
        let category = block.categoryID.flatMap { store.categoriesByID[$0] }
        let color = category.map { Color(harborHex: $0.colorHex) } ?? Color.secondary
        let startText = HarborTheme.timeFormatter.string(from: block.startedAt)
        let endText = block.endedAt.map { HarborTheme.timeFormatter.string(from: $0) } ?? ""
        let effective = TimeBlockAnalytics.formatCompactDuration(block.effectiveDurationSeconds())
        let isAdjusted = block.adjustedDurationSeconds != nil && block.adjustedDurationSeconds != block.rawElapsedSeconds()

        return HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(color)
                .frame(width: 3, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(block.displayTitle(categoriesByID: store.categoriesByID))
                    .font(.system(size: 14.5, weight: .medium))
                if let category, !block.activityName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(category.name)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text("\(startText) – \(endText)")
                .font(.system(size: 13).monospacedDigit())
                .foregroundStyle(.secondary)

            HStack(spacing: 3) {
                Text(effective)
                    .font(.system(size: 14.5, weight: .semibold).monospacedDigit())
                if isAdjusted {
                    Text("*")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .help("Adjusted from \(TimeBlockAnalytics.formatCompactDuration(block.rawElapsedSeconds()))")
                }
            }
            .frame(minWidth: 68, alignment: .trailing)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 18)
        .contentShape(Rectangle())
        .onTapGesture {
            editingDraft = BlockDraft(block: block, isNew: false)
        }
    }

    private var rangeTitle: String {
        let cal = Calendar.current
        switch preset {
        case .day:
            return HarborTheme.fullDayFormatter.string(from: anchorDate)
        case .week:
            let days = CalendarLayout.weekDays(containing: anchorDate, weekStartsOn: store.settings.weekStartsOn, calendar: cal)
            guard let first = days.first, let last = days.last else { return "" }
            return "\(HarborTheme.monthDayFormatter.string(from: first)) – \(HarborTheme.monthDayFormatter.string(from: last))"
        case .month:
            return HarborTheme.monthYearFormatter.string(from: anchorDate)
        case .custom:
            return ""
        }
    }

    private func shift(direction: Int) {
        let cal = Calendar.current
        switch preset {
        case .day:
            anchorDate = cal.date(byAdding: .day, value: direction, to: anchorDate) ?? anchorDate
        case .week:
            anchorDate = cal.date(byAdding: .day, value: 7 * direction, to: anchorDate) ?? anchorDate
        case .month:
            anchorDate = cal.date(byAdding: .month, value: direction, to: anchorDate) ?? anchorDate
        case .custom:
            break
        }
    }
}

private struct BlockDraft: Identifiable {
    let id = UUID()
    let block: TimeBlock
    let isNew: Bool
}
