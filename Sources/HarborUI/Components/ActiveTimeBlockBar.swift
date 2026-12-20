import SwiftUI
import HarborCore

public struct ActiveTimeBlockBar: View {
    @Environment(\.colorScheme) private var colorScheme
    public let block: TimeBlock
    public let categoriesByID: [UUID: HarborCategory]
    public var compact: Bool = false
    public var nowOverride: Date? = nil
    public let onStop: () -> Void
    public let onEdit: () -> Void

    public init(
        block: TimeBlock,
        categoriesByID: [UUID: HarborCategory],
        compact: Bool = false,
        nowOverride: Date? = nil,
        onStop: @escaping () -> Void,
        onEdit: @escaping () -> Void
    ) {
        self.block = block
        self.categoriesByID = categoriesByID
        self.compact = compact
        self.nowOverride = nowOverride
        self.onStop = onStop
        self.onEdit = onEdit
    }

    public var body: some View {
        if let nowOverride {
            content(now: nowOverride)
        } else {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                content(now: context.date)
            }
        }
    }

    private func content(now: Date) -> some View {
        let category = block.categoryID.flatMap { categoriesByID[$0] }
        let color = category.map { Color(harborHex: $0.colorHex) } ?? HarborTheme.subtleAccent
        let elapsed = TimeBlockAnalytics.formatElapsedTimer(block.rawElapsedSeconds(now: now))
        let title = block.displayTitle(categoriesByID: categoriesByID)

        return HarborStripPanel(accentColor: color, tintedBackground: true) {
            HStack(spacing: compact ? 10 : 14) {
                Circle()
                    .fill(color)
                    .frame(width: 9, height: 9)

                Text(title)
                    .font(.system(size: compact ? 14 : 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let category,
                   !block.activityName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !compact {
                    Text(category.name)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 10)

                Text(elapsed)
                    .font(.system(size: compact ? 14.5 : 16, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.primary)

                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .background(
                            HarborTheme.panelBackground(colorScheme),
                            in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                                .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .help("Edit active block")

                Button(action: onStop) {
                    HStack(spacing: 6) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 10))
                        if !compact {
                            Text("Stop")
                                .font(.system(size: 13, weight: .semibold))
                        }
                    }
                    .padding(.horizontal, compact ? 10 : 13)
                    .frame(height: 30)
                    .background(
                        HarborTheme.inkPrimary(colorScheme),
                        in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    )
                    .foregroundStyle(HarborTheme.inkOnPrimary(colorScheme))
                }
                .buttonStyle(.plain)
                .help("Stop time block")
            }
        }
    }
}
