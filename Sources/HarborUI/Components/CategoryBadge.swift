import SwiftUI
import HarborCore

public struct CategoryDotLabel: View {
    public let category: HarborCategory?
    public var fallbackText: String? = nil
    public var font: Font = .caption

    public init(category: HarborCategory?, fallbackText: String? = nil, font: Font = .caption) {
        self.category = category
        self.fallbackText = fallbackText
        self.font = font
    }

    public var body: some View {
        if let category {
            HStack(spacing: 5) {
                Circle()
                    .fill(Color(harborHex: category.colorHex))
                    .frame(width: 7, height: 7)
                Text(category.name)
                    .font(font)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } else if let fallbackText {
            HStack(spacing: 5) {
                Circle()
                    .fill(Color.secondary.opacity(0.45))
                    .frame(width: 7, height: 7)
                Text(fallbackText)
                    .font(font)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

public struct CategoryDot: View {
    public let colorHex: String?
    public var size: CGFloat = 8

    public init(colorHex: String?, size: CGFloat = 8) {
        self.colorHex = colorHex
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(colorHex.map { Color(harborHex: $0) } ?? Color.secondary.opacity(0.45))
            .frame(width: size, height: size)
    }
}

public struct LabelChip: View {
    public let label: HarborLabel

    public init(label: HarborLabel) {
        self.label = label
    }

    public var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(Color(harborHex: label.colorHex))
                .frame(width: 5, height: 5)
            Text(label.name)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 4))
    }
}

public struct ColorPresetPicker: View {
    @Binding public var colorHex: String
    public var showsHexField: Bool

    public init(colorHex: Binding<String>, showsHexField: Bool = false) {
        self._colorHex = colorHex
        self.showsHexField = showsHexField
    }

    public var body: some View {
        HStack(spacing: 7) {
            ForEach(ColorPreset.defaults) { preset in
                let isSelected = HexColorParser.normalize(colorHex) == preset.hex
                Button {
                    colorHex = preset.hex
                } label: {
                    Circle()
                        .fill(Color(harborHex: preset.hex))
                        .frame(width: 18, height: 18)
                        .overlay {
                            if isSelected {
                                Circle()
                                    .strokeBorder(Color.primary.opacity(0.8), lineWidth: 1.5)
                                    .padding(-2)
                            }
                        }
                }
                .buttonStyle(.plain)
                .help(preset.name)
                .accessibilityLabel(preset.name)
            }

            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(width: 1, height: 18)
                .padding(.horizontal, 2)

            ColorPicker(selection: Binding(
                get: { Color(harborHex: colorHex) },
                set: { colorHex = $0.toHarborHex() }
            ), supportsOpacity: false) {
                HStack(spacing: 4) {
                    Image(systemName: "paintpalette")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    if showsHexField {
                        Text("Custom")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .fixedSize()
            .help("Pick a custom color")
        }
    }
}

/// Compact popover editor for changing any category's color (presets, macOS color wheel, or hex).
public struct CategoryColorPopover: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding public var colorHex: String
    @State private var hexDraft: String

    public init(colorHex: Binding<String>) {
        self._colorHex = colorHex
        self._hexDraft = State(initialValue: HexColorParser.normalize(colorHex.wrappedValue))
    }

    public var body: some View {
        let columns = Array(repeating: GridItem(.fixed(24), spacing: 8), count: 4)

        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(ColorPreset.defaults) { preset in
                    let isSelected = HexColorParser.normalize(colorHex) == preset.hex
                    Button {
                        colorHex = preset.hex
                        hexDraft = preset.hex
                    } label: {
                        Circle()
                            .fill(Color(harborHex: preset.hex))
                            .frame(width: 22, height: 22)
                            .overlay {
                                if isSelected {
                                    Circle()
                                        .strokeBorder(Color.primary.opacity(0.85), lineWidth: 2)
                                        .padding(-2.5)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help(preset.name)
                }
            }

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            HStack(spacing: 8) {
                ColorPicker(selection: Binding(
                    get: { Color(harborHex: colorHex) },
                    set: {
                        let hex = $0.toHarborHex()
                        colorHex = hex
                        hexDraft = hex
                    }
                ), supportsOpacity: false) {
                    Text("Custom")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .fixedSize()

                Spacer(minLength: 4)

                TextField("#3B82F6", text: $hexDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, weight: .medium).monospaced())
                    .frame(width: 68)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                    )
                    .onSubmit {
                        let normalized = HexColorParser.normalize(hexDraft)
                        colorHex = normalized
                        hexDraft = normalized
                    }
            }
        }
        .padding(12)
        .frame(width: 196)
        .onChange(of: colorHex) { _, newValue in
            hexDraft = HexColorParser.normalize(newValue)
        }
    }
}
