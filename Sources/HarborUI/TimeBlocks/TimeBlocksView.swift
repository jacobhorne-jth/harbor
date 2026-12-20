import SwiftUI
import Charts
import HarborCore

public struct TimeBlocksView: View {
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
            VStack(alignment: .leading, spacing: 20) {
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

                summarySection(summary)

                Divider().opacity(0.6)

                historySection(completedInRange, calendar: cal)
            }
            .frame(maxWidth: 880, alignment: .leading)
            .padding(28)
        }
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
                .font(.system(size: 22, weight: .semibold))

            Spacer()

            Button("Log Block") {
                let end = nowReference ?? Date()
                let start = end.addingTimeInterval(-3600)
                let manual = TimeBlock(startedAt: start, endedAt: end, adjustedDurationSeconds: 3600)
                editingDraft = BlockDraft(block: manual, isNew: true)
            }

            Button {
                showingStartSheet = true
            } label: {
                Label("Start", systemImage: "play.fill")
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var rangeBar: some View {
        HStack(spacing: 12) {
            Picker("", selection: $preset) {
                ForEach(TimeRangePreset.allCases) { item in
                    Text(item.displayName).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 240)

            if preset == .custom {
                DatePicker("", selection: $customStart, displayedComponents: .date)
                    .labelsHidden()
                Text("–").foregroundStyle(.secondary)
                DatePicker("", selection: $customEnd, displayedComponents: .date)
                    .labelsHidden()
            } else {
                HStack(spacing: 2) {
                    Button { shift(direction: -1) } label: {
                        Image(systemName: "chevron.left")
                            .font(.caption.weight(.semibold))
                            .frame(width: 24, height: 22)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button("Today") {
                        anchorDate = nowReference ?? Date()
                    }
                    .controlSize(.small)

                    Button { shift(direction: 1) } label: {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .frame(width: 24, height: 22)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Text(rangeTitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }

    private func summarySection(_ summary: TimeBlockSummary) -> some View {
        HStack(alignment: .top, spacing: 28) {
            // Total + Category Breakdown
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(TimeBlockAnalytics.formatCompactDuration(summary.totalSeconds))
                        .font(.system(size: 28, weight: .semibold).monospacedDigit())
                    Text("\(summary.blockCount) \(summary.blockCount == 1 ? "block" : "blocks")")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                if summary.byCategory.isEmpty {
                    Text("No tracked time")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(summary.byCategory) { item in
                            let color = item.category.map { Color(harborHex: $0.colorHex) } ?? Color.secondary
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    CategoryDotLabel(
                                        category: item.category,
                                        fallbackText: "Uncategorized",
                                        font: .callout
                                    )
                                    Spacer()
                                    Text(TimeBlockAnalytics.formatCompactDuration(item.totalSeconds))
                                        .font(.callout.monospacedDigit())
                                    Text("\(Int((item.percentage * 100).rounded()))%")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .frame(width: 34, alignment: .trailing)
                                }

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 2.5)
                                            .fill(Color.primary.opacity(0.06))
                                        RoundedRectangle(cornerRadius: 2.5)
                                            .fill(color.opacity(0.8))
                                            .frame(width: max(3, geo.size.width * item.percentage))
                                    }
                                }
                                .frame(height: 5)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Daily distribution chart when range > 1 day
            if summary.dailyTotals.count > 1 && summary.totalSeconds > 0 {
                Chart(summary.dailyTotals) { entry in
                    BarMark(
                        x: .value("Day", entry.day, unit: .day),
                        y: .value("Hours", Double(entry.totalSeconds) / 3600.0)
                    )
                    .foregroundStyle(Color.accentColor.opacity(0.75))
                    .cornerRadius(3)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: summary.dailyTotals.count > 10 ? 5 : 1)) { value in
                        if let date = value.as(Date.self) {
                            AxisValueLabel {
                                Text(summary.dailyTotals.count > 10 ? "\(Calendar.current.component(.day, from: date))" : HarborTheme.weekdayShortFormatter.string(from: date))
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        if let hours = value.as(Double.self) {
                            AxisValueLabel {
                                Text("\(Int(hours))h")
                                    .font(.caption2.monospacedDigit())
                            }
                        }
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(HarborTheme.hairline)
                    }
                }
                .frame(width: 320, height: 150)
            }
        }
    }

    private func historySection(_ blocks: [TimeBlock], calendar: Calendar) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if blocks.isEmpty {
                Text("No completed blocks in range")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 20)
            } else {
                let grouped = Dictionary(grouping: blocks) { calendar.startOfDay(for: $0.startedAt) }
                let days = grouped.keys.sorted(by: >)

                ForEach(days, id: \.self) { day in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(HarborTheme.fullDayFormatter.string(from: day))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.bottom, 4)

                        ForEach(grouped[day] ?? []) { block in
                            historyRow(block)
                            Divider().opacity(0.4)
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

        return HStack(spacing: 12) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)

            VStack(alignment: .leading, spacing: 2) {
                Text(block.displayTitle(categoriesByID: store.categoriesByID))
                    .font(.body)
                if let category, !block.activityName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(category.name)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text("\(startText) – \(endText)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)

            HStack(spacing: 3) {
                Text(effective)
                    .font(.callout.monospacedDigit().weight(.medium))
                if isAdjusted {
                    Text("*")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .help("Adjusted from \(TimeBlockAnalytics.formatCompactDuration(block.rawElapsedSeconds()))")
                }
            }
            .frame(minWidth: 58, alignment: .trailing)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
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
