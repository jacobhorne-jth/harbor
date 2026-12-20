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
    public var value: Double = 0
    public var targetValue: Double = 1
    public var unit: String = ""
    public let size: CGFloat
    public let isToday: Bool
    public let action: () -> Void
    public var onMarkDone: (() -> Void)? = nil
    public var onMarkMissed: (() -> Void)? = nil
    public var onEditEntry: (() -> Void)? = nil
    public var onToggleSkip: (() -> Void)? = nil
    public var onClear: (() -> Void)? = nil

    public init(
        status: HabitLogStatus,
        value: Double = 0,
        targetValue: Double = 1,
        unit: String = "",
        size: CGFloat = 24,
        isToday: Bool = false,
        action: @escaping () -> Void,
        onMarkDone: (() -> Void)? = nil,
        onMarkMissed: (() -> Void)? = nil,
        onEditEntry: (() -> Void)? = nil,
        onToggleSkip: (() -> Void)? = nil,
        onClear: (() -> Void)? = nil
    ) {
        self.status = status
        self.value = value
        self.targetValue = max(1, targetValue)
        self.unit = unit
        self.size = size
        self.isToday = isToday
        self.action = action
        self.onMarkDone = onMarkDone
        self.onMarkMissed = onMarkMissed
        self.onEditEntry = onEditEntry
        self.onToggleSkip = onToggleSkip
        self.onClear = onClear
    }

    public var body: some View {
        let radius = max(3, size * 0.22)
        let ratio = min(1.0, max(0.0, value / targetValue))

        Button(action: action) {
            ZStack {
                if status == .partial {
                    // Subtle amber track with proportional bottom-up fill so 1/10 clearly differs from 8/10
                    RoundedRectangle(cornerRadius: radius)
                        .fill(HabitStatusStyle.partialYellow.opacity(colorScheme == .dark ? 0.18 : 0.16))

                    GeometryReader { geo in
                        let fillH = max(3, geo.size.height * max(0.12, ratio))
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            Rectangle()
                                .fill(HabitStatusStyle.partialYellow.opacity(0.92))
                                .frame(height: fillH)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: radius))
                } else {
                    RoundedRectangle(cornerRadius: radius)
                        .fill(HabitStatusStyle.fillColor(for: status, colorScheme: colorScheme))
                }

                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(
                        status == .partial
                            ? HabitStatusStyle.partialYellow.opacity(isToday ? 0.95 : 0.55)
                            : HabitStatusStyle.strokeColor(for: status, isToday: isToday, colorScheme: colorScheme),
                        lineWidth: isToday ? 1.5 : 1
                    )

                if status == .completed {
                    Image(systemName: "checkmark")
                        .font(.system(size: max(8, size * 0.42), weight: .bold))
                        .foregroundStyle(Color.white)
                } else if status == .partial && size >= 20 {
                    Text(shortProgressText)
                        .font(.system(size: size >= 26 ? 8.5 : 7.5, weight: .bold).monospacedDigit())
                        .foregroundStyle(colorScheme == .dark ? Color.white : Color(red: 0.18, green: 0.14, blue: 0.02))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 1.5)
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
        .harborCursor(.pointingHand)
        .help(tooltipText)
        .contextMenu {
            if let onEditEntry {
                Button("Edit entry…") {
                    onEditEntry()
                }
            }
            if let onMarkDone, status != .completed {
                Button("Mark Done") {
                    onMarkDone()
                }
            }
            if let onMarkMissed, status != .missed {
                Button("Mark Missed") {
                    onMarkMissed()
                }
            }
            if let onToggleSkip {
                Button(status == .skipped ? "Remove Rest Day" : "Mark Rest / Skip") {
                    onToggleSkip()
                }
            }
            if let onClear {
                Divider()
                Button("Clear Entry") {
                    onClear()
                }
            }
        }
    }

    private var shortProgressText: String {
        let v = Self.formatNumber(value)
        let t = Self.formatNumber(targetValue)
        let full = "\(v)/\(t)"
        if size >= 26 || full.count <= 3 {
            return full
        }
        return v
    }

    private var tooltipText: String {
        let v = Self.formatNumber(value)
        let t = Self.formatNumber(targetValue)
        let u = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        switch status {
        case .partial:
            return u.isEmpty ? "\(v)/\(t)" : "\(v)/\(t) \(u)"
        case .completed:
            return targetValue > 1 ? (u.isEmpty ? "\(v)/\(t)" : "\(v)/\(t) \(u)") : "Done"
        case .missed:
            return "Missed"
        case .skipped:
            return "Rest day"
        case .pending:
            return targetValue > 1 ? (u.isEmpty ? "0/\(t)" : "0/\(t) \(u)") : "Pending"
        case .unscheduled:
            return "Not scheduled"
        }
    }

    public static func formatNumber(_ num: Double) -> String {
        if num == num.rounded() {
            return "\(Int(num))"
        }
        return String(format: "%.1f", num)
    }
}
