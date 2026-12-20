import SwiftUI
import HarborCore

public struct ActiveTimeBlockBar: View {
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

        return HStack(spacing: compact ? 8 : 12) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)

            Text(title)
                .font(compact ? .subheadline.weight(.medium) : .body.weight(.medium))
                .lineLimit(1)

            if let category, !block.activityName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !compact {
                Text(category.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(elapsed)
                .font((compact ? Font.subheadline : Font.body).monospacedDigit().weight(.medium))
                .foregroundStyle(.primary)

            Button(action: onEdit) {
                Image(systemName: "pencil")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("Edit active block")

            Button(action: onStop) {
                HStack(spacing: 4) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 9))
                    if !compact {
                        Text("Stop")
                            .font(.caption.weight(.medium))
                    }
                }
                .padding(.horizontal, compact ? 7 : 10)
                .padding(.vertical, 5)
                .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                .foregroundStyle(color)
            }
            .buttonStyle(.plain)
            .help("Stop time block")
        }
        .padding(.horizontal, compact ? 10 : 12)
        .padding(.vertical, compact ? 7 : 9)
        .background(color.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(color.opacity(0.22), lineWidth: 1)
        )
    }
}
