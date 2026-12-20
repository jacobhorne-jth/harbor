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

    public init(colorHex: Binding<String>) {
        self._colorHex = colorHex
    }

    public var body: some View {
        HStack(spacing: 6) {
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
                                    .strokeBorder(Color.primary.opacity(0.75), lineWidth: 1.5)
                                    .padding(-2)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(preset.name)
            }

            ColorPicker("", selection: Binding(
                get: { Color(harborHex: colorHex) },
                set: { colorHex = $0.toHarborHex() }
            ), supportsOpacity: false)
            .labelsHidden()
            .frame(width: 44, height: 24)
            .padding(.leading, 4)
        }
    }
}
