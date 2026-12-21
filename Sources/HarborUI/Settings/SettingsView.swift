import SwiftUI
import UniformTypeIdentifiers
import HarborCore

public struct SettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore

    @State private var newCategoryName = ""
    @State private var newCategoryColor = ColorPreset.defaults[1].hex
    @State private var editingCategory: HarborCategory? = nil
    @State private var colorPopoverCategoryID: UUID? = nil
    @State private var categoryPendingDelete: HarborCategory? = nil

    @State private var newLabelName = ""
    @State private var newLabelColor = ColorPreset.defaults[0].hex
    @State private var editingLabel: HarborLabel? = nil

    @State private var syncStatusText = "Not configured"
    @State private var exportMessage: String? = nil
    @State private var showingBirthdaysSheet = false

    public init(store: HarborStore) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings")
                    .font(.system(size: 27, weight: .bold))
                    .tracking(-0.5)

                categoriesPanel
                labelsPanel
                appearancePanel
                calendarPanel
                integrationsPanel
                dataPanel
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(HarborTheme.canvasBackground(colorScheme))
        .sheet(item: $editingCategory) { category in
            CategoryEditorSheet(category: category) { updated in
                store.updateCategory(updated)
            }
        }
        .sheet(item: $editingLabel) { label in
            LabelEditorSheet(label: label) { updated in
                store.updateLabel(updated)
            }
        }
        .sheet(isPresented: $showingBirthdaysSheet) {
            BirthdaysSheet(store: store)
        }
        .confirmationDialog(
            "Delete category \"\(categoryPendingDelete?.name ?? "")\"?",
            isPresented: Binding(
                get: { categoryPendingDelete != nil },
                set: { if !$0 { categoryPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let cat = categoryPendingDelete {
                    store.deleteCategory(id: cat.id)
                }
                categoryPendingDelete = nil
            }
            Button("Cancel", role: .cancel) {
                categoryPendingDelete = nil
            }
        } message: {
            Text("Linked items remain intact without a category.")
        }
        .task {
            let status = await store.syncProvider.status()
            syncStatusText = status.label
        }
    }

    // MARK: - Categories

    private var categoriesPanel: some View {
        HarborPanel(title: "Categories", count: store.activeCategories.count) {
            VStack(alignment: .leading, spacing: 0) {
                if !store.activeCategories.isEmpty {
                    ForEach(Array(store.activeCategories.enumerated()), id: \.element.id) { index, category in
                        HStack(spacing: 12) {
                            Button {
                                colorPopoverCategoryID = category.id
                            } label: {
                                CategoryDot(colorHex: category.colorHex, size: 13)
                                    .padding(4)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .help("Change color")
                            .popover(
                                isPresented: Binding(
                                    get: { colorPopoverCategoryID == category.id },
                                    set: { if !$0 && colorPopoverCategoryID == category.id { colorPopoverCategoryID = nil } }
                                ),
                                arrowEdge: .bottom
                            ) {
                                CategoryColorPopover(
                                    colorHex: Binding(
                                        get: { store.categoriesByID[category.id]?.colorHex ?? category.colorHex },
                                        set: { newHex in
                                            var updated = store.categoriesByID[category.id] ?? category
                                            updated.colorHex = newHex
                                            store.updateCategory(updated)
                                        }
                                    )
                                )
                            }

                            Text(category.name)
                                .font(.system(size: 14.5, weight: .medium))

                            Spacer()

                            HStack(spacing: 4) {
                                iconButton("chevron.up", disabled: index == 0) {
                                    moveCategory(at: index, direction: -1)
                                }
                                iconButton("chevron.down", disabled: index == store.activeCategories.count - 1) {
                                    moveCategory(at: index, direction: 1)
                                }
                                iconButton("pencil") {
                                    editingCategory = category
                                }
                                iconButton("archivebox") {
                                    store.archiveCategory(id: category.id, archived: true)
                                }
                                iconButton("trash") {
                                    categoryPendingDelete = category
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)

                        Rectangle()
                            .fill(HarborTheme.borderSubtle(colorScheme))
                            .frame(height: 1)
                    }
                }

                // Inline creation band
                HStack(spacing: 12) {
                    HarborInputBox(height: 36) {
                        TextField("New category name", text: $newCategoryName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                            .onSubmit(addCategory)
                    }
                    .frame(maxWidth: 230)

                    ColorPresetPicker(colorHex: $newCategoryColor)

                    Spacer()

                    Button("Add", action: addCategory)
                        .buttonStyle(HarborPrimaryButtonStyle())
                        .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(HarborTheme.panelHeaderBackground(colorScheme).opacity(0.6))

                if !store.archivedCategories.isEmpty {
                    DisclosureGroup("Archived (\(store.archivedCategories.count))") {
                        VStack(spacing: 0) {
                            ForEach(store.archivedCategories) { category in
                                HStack(spacing: 10) {
                                    CategoryDot(colorHex: category.colorHex, size: 9)
                                    Text(category.name)
                                        .font(.system(size: 13.5))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Button("Restore") {
                                        store.archiveCategory(id: category.id, archived: false)
                                    }
                                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                                    Button("Delete", role: .destructive) {
                                        categoryPendingDelete = category
                                    }
                                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                                }
                                .padding(.vertical, 6)
                            }
                        }
                        .padding(.top, 6)
                    }
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                }
            }
        }
    }

    // MARK: - Labels

    private var labelsPanel: some View {
        HarborPanel(title: "Labels", count: store.labels.count) {
            VStack(alignment: .leading, spacing: 0) {
                if !store.labels.isEmpty {
                    FlowLayout(spacing: 8) {
                        ForEach(store.labels) { label in
                            HStack(spacing: 7) {
                                CategoryDot(colorHex: label.colorHex, size: 8)
                                Text(label.name)
                                    .font(.system(size: 13.5, weight: .medium))
                                Button {
                                    editingLabel = label
                                } label: {
                                    Image(systemName: "pencil")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                Button {
                                    store.deleteLabel(id: label.id)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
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
                    .padding(18)

                    Rectangle()
                        .fill(HarborTheme.borderSubtle(colorScheme))
                        .frame(height: 1)
                }

                HStack(spacing: 12) {
                    HarborInputBox(height: 36) {
                        TextField("New label name", text: $newLabelName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                            .onSubmit(addLabel)
                    }
                    .frame(maxWidth: 230)

                    ColorPresetPicker(colorHex: $newLabelColor)

                    Spacer()

                    Button("Add", action: addLabel)
                        .buttonStyle(HarborPrimaryButtonStyle())
                        .disabled(newLabelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(HarborTheme.panelHeaderBackground(colorScheme).opacity(0.6))
            }
        }
    }

    // MARK: - Appearance

    private var appearancePanel: some View {
        HarborPanel(title: "Appearance") {
            HStack {
                Text("Theme")
                    .font(.system(size: 14.5, weight: .medium))
                Spacer()
                HarborSegmentedControl(
                    options: AppearanceMode.allCases,
                    selection: Binding(
                        get: { store.settings.appearanceMode },
                        set: { mode in store.updateSettings { $0.appearanceMode = mode } }
                    ),
                    title: { $0.displayName }
                )
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
    }

    // MARK: - Calendar

    private var calendarPanel: some View {
        HarborPanel(title: "Calendar") {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Week starts on")
                        .font(.system(size: 14.5, weight: .medium))
                    Spacer()
                    Picker("", selection: Binding(
                        get: { store.settings.weekStartsOn },
                        set: { day in store.updateSettings { $0.weekStartsOn = day } }
                    )) {
                        Text("Sunday").tag(1)
                        Text("Monday").tag(2)
                    }
                    .labelsHidden()
                    .controlSize(.large)
                    .frame(width: 130)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                Toggle("Show scheduled tasks on calendar", isOn: Binding(
                    get: { store.settings.showTasksOnCalendar },
                    set: { val in store.updateSettings { $0.showTasksOnCalendar = val } }
                ))
                .font(.system(size: 14.5))
                .padding(.horizontal, 18)
                .padding(.vertical, 12)

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                Toggle("Show task deadlines on calendar", isOn: Binding(
                    get: { store.settings.showDeadlinesOnCalendar },
                    set: { val in store.updateSettings { $0.showDeadlinesOnCalendar = val } }
                ))
                .font(.system(size: 14.5))
                .padding(.horizontal, 18)
                .padding(.vertical, 12)

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                Toggle("Show holidays on calendar", isOn: Binding(
                    get: { store.settings.showHolidaysOnCalendar },
                    set: { val in store.updateSettings { $0.showHolidaysOnCalendar = val } }
                ))
                .font(.system(size: 14.5))
                .padding(.horizontal, 18)
                .padding(.vertical, 12)

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                HStack {
                    Toggle("Show birthdays on calendar", isOn: Binding(
                        get: { store.settings.showBirthdaysOnCalendar },
                        set: { val in store.updateSettings { $0.showBirthdaysOnCalendar = val } }
                    ))
                    .font(.system(size: 14.5))

                    Spacer()

                    Button(store.birthdays.isEmpty ? "Add birthdays" : "Manage (\(store.birthdays.count))") {
                        showingBirthdaysSheet = true
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
        }
    }

    // MARK: - Integrations & Data

    private var integrationsPanel: some View {
        HarborPanel(title: "Integrations") {
            HStack {
                Text("Google Calendar")
                    .font(.system(size: 14.5, weight: .medium))
                Spacer()
                Text(syncStatusText)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        HarborTheme.controlSurface(colorScheme),
                        in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                    )
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
    }

    private var dataPanel: some View {
        HarborPanel(title: "Data") {
            HStack(spacing: 12) {
                Button("Export JSON") {
                    exportJSON()
                }
                .buttonStyle(HarborSecondaryButtonStyle())

                if let exportMessage {
                    Text(exportMessage)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
    }

    private func iconButton(_ systemName: String, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12))
                .foregroundStyle(disabled ? Color.secondary.opacity(0.3) : Color.secondary)
                .frame(width: 28, height: 28)
                .background(
                    HarborTheme.controlSurface(colorScheme).opacity(0.6),
                    in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private func addCategory() {
        guard store.createCategory(name: newCategoryName, colorHex: newCategoryColor) != nil else { return }
        newCategoryName = ""
    }

    private func addLabel() {
        guard store.createLabel(name: newLabelName, colorHex: newLabelColor) != nil else { return }
        newLabelName = ""
    }

    private func moveCategory(at index: Int, direction: Int) {
        var list = store.activeCategories
        let target = index + direction
        guard list.indices.contains(index), list.indices.contains(target) else { return }
        list.swapAt(index, target)
        store.reorderCategories(list + store.archivedCategories)
    }

    private func exportJSON() {
        do {
            let data = try store.exportJSONData()
            #if os(macOS)
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = "harbor-export.json"
            if panel.runModal() == .OK, let url = panel.url {
                try data.write(to: url, options: .atomic)
                exportMessage = "Saved to \(url.lastPathComponent)"
            }
            #endif
        } catch {
            exportMessage = error.localizedDescription
        }
    }
}

private struct CategoryEditorSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var colorHex: String
    let original: HarborCategory
    let onSave: (HarborCategory) -> Void

    init(category: HarborCategory, onSave: @escaping (HarborCategory) -> Void) {
        self.original = category
        self._name = State(initialValue: category.name)
        self._colorHex = State(initialValue: category.colorHex)
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit Category")
                .font(.system(size: 16, weight: .semibold))

            HarborInputBox(height: 40) {
                TextField("Name", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5))
            }

            ColorPresetPicker(colorHex: $colorHex, showsHexField: true)

            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())
                Spacer()
                Button("Save") {
                    var copy = original
                    copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.colorHex = colorHex
                    onSave(copy)
                    dismiss()
                }
                .buttonStyle(HarborPrimaryButtonStyle())
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 400)
        .background(HarborTheme.panelBackground(colorScheme))
    }
}

private struct LabelEditorSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var colorHex: String
    let original: HarborLabel
    let onSave: (HarborLabel) -> Void

    init(label: HarborLabel, onSave: @escaping (HarborLabel) -> Void) {
        self.original = label
        self._name = State(initialValue: label.name)
        self._colorHex = State(initialValue: label.colorHex)
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit Label")
                .font(.system(size: 16, weight: .semibold))

            HarborInputBox(height: 40) {
                TextField("Name", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5))
            }

            ColorPresetPicker(colorHex: $colorHex, showsHexField: true)

            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())
                Spacer()
                Button("Save") {
                    var copy = original
                    copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.colorHex = colorHex
                    onSave(copy)
                    dismiss()
                }
                .buttonStyle(HarborPrimaryButtonStyle())
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 400)
        .background(HarborTheme.panelBackground(colorScheme))
    }
}

public struct FlowLayout: Layout {
    public var spacing: CGFloat = 6

    public init(spacing: CGFloat = 6) {
        self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: y + rowHeight)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
