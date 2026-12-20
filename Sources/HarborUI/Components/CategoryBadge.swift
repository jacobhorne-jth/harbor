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

/// Reusable modal for creating or editing a shared category anywhere (with presets, custom color wheel, hex input, and live preview).
public struct NewCategorySheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Bindable public var store: HarborStore
    public var editing: HarborCategory?
    public var onCreated: ((HarborCategory) -> Void)?

    @State private var name: String
    @State private var colorHex: String
    @State private var hexDraft: String
    @FocusState private var nameFocused: Bool

    public init(store: HarborStore, editing: HarborCategory? = nil, onCreated: ((HarborCategory) -> Void)? = nil) {
        self.store = store
        self.editing = editing
        self.onCreated = onCreated
        let initialColor = editing?.colorHex ?? ColorPreset.defaults[1].hex
        self._name = State(initialValue: editing?.name ?? "")
        self._colorHex = State(initialValue: initialColor)
        self._hexDraft = State(initialValue: HexColorParser.normalize(initialColor))
    }

    public var body: some View {
        let customPreview = liveEventPreviewColor

        VStack(alignment: .leading, spacing: 16) {
            Text(editing == nil ? "New Category" : "Edit Category")
                .font(.system(size: 16.5, weight: .semibold))

            HarborInputBox(height: 40) {
                TextField("Category name", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5))
                    .focused($nameFocused)
                    .onSubmit(save)
            }

            VStack(alignment: .leading, spacing: 10) {
                ColorPresetPicker(colorHex: $colorHex, showsHexField: true)

                HStack(spacing: 10) {
                    Text("Hex")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)

                    TextField("#3B82F6", text: $hexDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5, weight: .medium).monospaced())
                        .frame(width: 78)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: 5))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(HarborTheme.borderSubtle(colorScheme), lineWidth: 1)
                        )
                        .onSubmit {
                            let normalized = HexColorParser.normalize(hexDraft)
                            colorHex = normalized
                            hexDraft = normalized
                        }

                    Spacer()

                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(harborHex: colorHex))
                            .frame(width: 8, height: 8)
                        Text(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Preview" : name)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(HarborTheme.contrastingInk(on: customPreview))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(customPreview, in: RoundedRectangle(cornerRadius: 4))
                }
            }

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            HStack(spacing: 8) {
                if let editing {
                    Button(role: .destructive) {
                        store.deleteCategory(id: editing.id)
                        dismiss()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    .help("Delete category")

                    Button(editing.isArchived ? "Restore" : "Archive") {
                        store.archiveCategory(id: editing.id, archived: !editing.isArchived)
                        dismiss()
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                }

                Spacer()

                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)

                Button(editing == nil ? "Add Category" : "Save", action: save)
                    .buttonStyle(HarborPrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 420)
        .background(HarborTheme.panelBackground(colorScheme))
        .onChange(of: colorHex) { _, newValue in
            hexDraft = HexColorParser.normalize(newValue)
        }
        .onAppear {
            nameFocused = true
        }
    }

    private var liveEventPreviewColor: Color {
        let tempID = UUID()
        let tempCat = HarborCategory(id: tempID, name: "", colorHex: colorHex)
        return HarborTheme.eventFillColor(for: tempID, in: [tempID: tempCat], colorScheme: colorScheme)
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let normalized = HexColorParser.normalize(colorHex)
        if var existing = editing {
            existing.name = trimmed
            existing.colorHex = normalized
            store.updateCategory(existing)
        } else if let created = store.createCategory(name: trimmed, colorHex: normalized) {
            onCreated?(created)
        }
        dismiss()
    }
}
