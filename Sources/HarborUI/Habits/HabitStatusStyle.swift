import SwiftUI
import HarborCore

public enum HabitStatusStyle {
    public static let completedGreen = Color(red: 0.133, green: 0.773, blue: 0.369) // #22C55E
    public static let partialYellow = Color(red: 0.918, green: 0.702, blue: 0.031)  // #EAB308
    public static let missedRed = Color(red: 0.937, green: 0.267, blue: 0.267)      // #EF4444

    public static func fillColor(for status: HabitLogStatus, colorScheme: ColorScheme) -> Color {
        switch status {
        case .completed:
            return completedGreen
        case .partial:
            return partialYellow
        case .missed:
            return missedRed.opacity(colorScheme == .dark ? 0.85 : 0.88)
        case .skipped:
            return Color.secondary.opacity(colorScheme == .dark ? 0.28 : 0.22)
        case .pending:
            return HarborTheme.controlSurface(colorScheme)
        case .unscheduled:
            return Color.clear
        }
    }

    public static func strokeColor(for status: HabitLogStatus, isToday: Bool, colorScheme: ColorScheme) -> Color {
        if isToday {
            return HarborTheme.inkPrimary(colorScheme).opacity(status == .completed || status == .partial || status == .missed ? 0.65 : 0.5)
        }
        switch status {
        case .pending:
            return HarborTheme.borderStrong(colorScheme)
        case .unscheduled:
            return HarborTheme.borderSubtle(colorScheme).opacity(0.6)
        default:
            return Color.clear
        }
    }

    public static func streakColor(for streak: Int) -> Color {
        if streak >= 7 { return completedGreen }
        if streak >= 3 { return partialYellow }
        return .secondary
    }
}

/// Interactive square cell representing one day's status for a habit.
public struct HabitDaySquare: View {
    @Environment(\.colorScheme) private var colorScheme
    public let status: HabitLogStatus
    public let size: CGFloat
    public let isToday: Bool
    public let action: () -> Void
    public var onToggleSkip: (() -> Void)? = nil
    public var onClear: (() -> Void)? = nil

    public init(
        status: HabitLogStatus,
        size: CGFloat = 24,
        isToday: Bool = false,
        action: @escaping () -> Void,
        onToggleSkip: (() -> Void)? = nil,
        onClear: (() -> Void)? = nil
    ) {
        self.status = status
        self.size = size
        self.isToday = isToday
        self.action = action
        self.onToggleSkip = onToggleSkip
        self.onClear = onClear
    }

    public var body: some View {
        let radius = max(3, size * 0.22)
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: radius)
                    .fill(HabitStatusStyle.fillColor(for: status, colorScheme: colorScheme))
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(
                        HabitStatusStyle.strokeColor(for: status, isToday: isToday, colorScheme: colorScheme),
                        lineWidth: isToday ? 1.5 : 1
                    )
                if status == .completed {
                    Image(systemName: "checkmark")
                        .font(.system(size: max(8, size * 0.42), weight: .bold))
                        .foregroundStyle(Color.white)
                } else if status == .missed {
                    Image(systemName: "xmark")
                        .font(.system(size: max(8, size * 0.38), weight: .bold))
                        .foregroundStyle(Color.white)
                } else if status == .skipped {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.secondary.opacity(0.8))
                        .frame(width: max(6, size * 0.36), height: 2)
                }
            }
            .frame(width: size, height: size)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if let onToggleSkip {
                Button(status == .skipped ? "Remove Rest Day" : "Mark Rest / Skip") {
                    onToggleSkip()
                }
            }
            if let onClear {
                Button("Clear Entry") {
                    onClear()
                }
            }
        }
    }
}
