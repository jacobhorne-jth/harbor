import SwiftUI

/// Structured rectangular container with a subtle header band, hairline separator,
/// crisp low-contrast border, and modest architectural corner radius.
public struct HarborPanel<Trailing: View, Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    public let title: String
    public var count: Int? = nil
    public let trailing: Trailing
    public let content: Content

    public init(
        title: String,
        count: Int? = nil,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.count = count
        self.trailing = trailing()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.88))
                    .tracking(0.1)

                if let count, count > 0 {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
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
            .padding(.horizontal, 14)
            .frame(height: HarborTheme.panelHeaderHeight)
            .background(HarborTheme.panelHeaderBackground(colorScheme))

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            content
                .frame(maxWidth: .infinity, alignment: .leading)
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
                    .frame(width: 3)
            }

            content
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(
            Group {
                if tintedBackground, let accentColor {
                    HarborTheme.panelBackground(colorScheme)
                        .overlay(accentColor.opacity(colorScheme == .dark ? 0.08 : 0.045))
                } else {
                    HarborTheme.panelBackground(colorScheme)
                }
            }
        )
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                tintedBackground && accentColor != nil
                    ? accentColor!.opacity(colorScheme == .dark ? 0.30 : 0.24)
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
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    .fill(HarborTheme.controlSurface(colorScheme))
                    .frame(width: 34, height: 34)
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                            .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                    )
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(.secondary)
            }

            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.82))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        HarborTheme.controlSurface(colorScheme),
                        in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                            .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
                    )
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 20)
    }
}

/// Subtle panel header link/action styled consistently across modules.
public struct HarborPanelAction: View {
    @Environment(\.colorScheme) private var colorScheme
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
            HStack(spacing: 4) {
                Text(title)
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 9, weight: .semibold))
                }
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
