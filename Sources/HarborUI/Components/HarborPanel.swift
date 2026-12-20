import SwiftUI

/// Structured rectangular container with a header band, hairline separator,
/// crisp low-contrast border, and comfortable desktop typography.
public struct HarborPanel<Trailing: View, Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    public let title: String
    public var count: Int? = nil
    public var fillsHeight: Bool = false
    public let trailing: Trailing
    public let content: Content

    public init(
        title: String,
        count: Int? = nil,
        fillsHeight: Bool = false,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.count = count
        self.fillsHeight = fillsHeight
        self.trailing = trailing()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                    .tracking(-0.1)

                if let count, count > 0 {
                    Text("\(count)")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            HarborTheme.controlSurface(colorScheme),
                            in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                                .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                        )
                }

                Spacer(minLength: 8)

                trailing
            }
            .padding(.horizontal, 18)
            .frame(height: HarborTheme.panelHeaderHeight)
            .background(HarborTheme.panelHeaderBackground(colorScheme))

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            content
                .frame(
                    maxWidth: .infinity,
                    maxHeight: fillsHeight ? .infinity : nil,
                    alignment: fillsHeight ? .topLeading : .leading
                )
                .background(HarborTheme.panelBackground(colorScheme))
        }
        .clipShape(RoundedRectangle(cornerRadius: HarborTheme.panelRadius))
        .overlay(
            RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
                .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
        )
    }
}

/// Compact single-row rectangular strip for contextual live states (Up Next, Active Time Block).
public struct HarborStripPanel<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    public var accentColor: Color? = nil
    public var tintedBackground: Bool = false
    public let content: Content

    public init(
        accentColor: Color? = nil,
        tintedBackground: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.accentColor = accentColor
        self.tintedBackground = tintedBackground
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
        HStack(spacing: 0) {
            if let accentColor {
                Rectangle()
                    .fill(accentColor)
                    .frame(width: 4)
            }

            content
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(
            Group {
                if tintedBackground, let accentColor {
                    HarborTheme.panelBackground(colorScheme)
                        .overlay(accentColor.opacity(colorScheme == .dark ? 0.10 : 0.055))
                } else {
                    HarborTheme.panelBackground(colorScheme)
                }
            }
        )
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                tintedBackground && accentColor != nil
                    ? accentColor!.opacity(colorScheme == .dark ? 0.34 : 0.28)
                    : HarborTheme.border(colorScheme),
                lineWidth: 1
            )
        )
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Deliberate, restrained empty state for panels without filler text.
public struct HarborEmptyState: View {
    @Environment(\.colorScheme) private var colorScheme

    public let systemImage: String
    public let title: String
    public var actionTitle: String? = nil
    public var action: (() -> Void)? = nil

    public init(
        systemImage: String,
        title: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    .fill(HarborTheme.controlSurface(colorScheme))
                    .frame(width: 42, height: 42)
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                            .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                    )
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(.secondary)
            }

            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(HarborSecondaryButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 24)
    }
}

/// Subtle panel header action link.
public struct HarborPanelAction: View {
    public let title: String
    public var systemImage: String? = nil
    public let action: () -> Void

    public init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 10, weight: .semibold))
                }
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .harborCursor(.pointingHand)
    }
}

// MARK: - Custom Harbor Controls (non-stock macOS appearance)

public struct HarborPrimaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(HarborTheme.inkOnPrimary(colorScheme))
            .padding(.horizontal, 15)
            .frame(height: HarborTheme.controlHeight)
            .background(
                HarborTheme.inkPrimary(colorScheme)
                    .opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1.0) : 0.35),
                in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
            )
            .harborCursor(isEnabled ? .pointingHand : .arrow)
    }
}

public struct HarborSecondaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    public var compact: Bool

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12.5 : 13.5, weight: .medium))
            .foregroundStyle(.primary.opacity(isEnabled ? 0.9 : 0.4))
            .padding(.horizontal, compact ? 10 : 14)
            .frame(height: compact ? 30 : HarborTheme.controlHeight)
            .background(
                configuration.isPressed
                    ? HarborTheme.selectedSurface(colorScheme)
                    : HarborTheme.panelBackground(colorScheme),
                in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
            )
    }
}

/// Custom architectural segmented switcher replacing stock macOS segmented pickers.
public struct HarborSegmentedControl<Option: Identifiable & Hashable>: View {
    @Environment(\.colorScheme) private var colorScheme
    public let options: [Option]
    @Binding public var selection: Option
    public let title: (Option) -> String

    public init(
        options: [Option],
        selection: Binding<Option>,
        title: @escaping (Option) -> String
    ) {
        self.options = options
        self._selection = selection
        self.title = title
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = selection == option
                Button {
                    selection = option
                } label: {
                    Text(title(option))
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                        .padding(.horizontal, 12)
                        .frame(height: HarborTheme.controlHeight - 6)
                        .background(
                            isSelected ? HarborTheme.panelBackground(colorScheme) : Color.clear,
                            in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                                .strokeBorder(isSelected ? HarborTheme.border(colorScheme) : Color.clear, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            HarborTheme.controlSurface(colorScheme),
            in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
        )
        .overlay(
            RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
        )
    }
}

/// Generous recessed text field box used across editors, quick-add, and settings.
public struct HarborInputBox<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    public var height: CGFloat? = HarborTheme.inputHeight
    public let content: Content

    public init(height: CGFloat? = HarborTheme.inputHeight, @ViewBuilder content: () -> Content) {
        self.height = height
        self.content = content()
    }

    public var body: some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, height == nil ? 10 : 0)
            .frame(minHeight: height)
            .background(
                HarborTheme.panelBackground(colorScheme),
                in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
            )
    }
}
