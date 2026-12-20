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
        let color = category.map { Color(harborHex: $0.colorHex) } ?? Color.accentColor
        let elapsed = TimeBlockAnalytics.formatElapsedTimer(block.rawElapsedSeconds(now: now))
        let title = block.displayTitle(categoriesByID: categoriesByID)

        return HarborStripPanel(accentColor: color, tintedBackground: true) {
            HStack(spacing: compact ? 8 : 12) {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)

                Text(title)
                    .font(.system(size: compact ? 12.5 : 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let category,
                   !block.activityName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !compact {
                    Text(category.name)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(elapsed)
                    .font(.system(size: compact ? 12.5 : 13.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.primary)

                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .background(
                            HarborTheme.controlSurface(colorScheme),
                            in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                                .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .help("Edit active block")

                Button(action: onStop) {
                    HStack(spacing: 5) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 8.5))
                        if !compact {
                            Text("Stop")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                    }
                    .padding(.horizontal, compact ? 8 : 10)
                    .frame(height: 24)
                    .background(
                        color.opacity(colorScheme == .dark ? 0.22 : 0.14),
                        in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                            .strokeBorder(color.opacity(0.32), lineWidth: 1)
                    )
                    .foregroundStyle(color)
                }
                .buttonStyle(.plain)
                .help("Stop time block")
            }
        }
    }
}
