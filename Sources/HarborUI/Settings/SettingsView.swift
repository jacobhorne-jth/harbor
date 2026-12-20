import SwiftUI
import UniformTypeIdentifiers
import HarborCore

public struct SettingsView: View {
    @Bindable public var store: HarborStore

    @State private var newCategoryName = ""
    @State private var newCategoryColor = ColorPreset.defaults[1].hex
    @State private var editingCategory: HarborCategory? = nil
    @State private var categoryPendingDelete: HarborCategory? = nil

    @State private var newLabelName = ""
    @State private var newLabelColor = ColorPreset.defaults[0].hex
    @State private var editingLabel: HarborLabel? = nil

    @State private var syncStatusText = "Not configured"
    @State private var exportMessage: String? = nil

    public init(store: HarborStore) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("Settings")
                    .font(.system(size: 22, weight: .semibold))

                categoriesSection
                labelsSection
                appearanceSection
                calendarSection
                integrationsSection
                dataSection
            }
            .frame(maxWidth: 720, alignment: .leading)
            .padding(28)
        }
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

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Categories")

            // Active categories
            if !store.activeCategories.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(store.activeCategories.enumerated()), id: \.element.id) { index, category in
                        HStack(spacing: 10) {
                            CategoryDot(colorHex: category.colorHex, size: 10)

                            Text(category.name)
                                .font(.body)

                            Spacer()

                            HStack(spacing: 4) {
                                Button {
                                    moveCategory(at: index, direction: -1)
                                } label: {
                                    Image(systemName: "chevron.up")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 22, height: 22)
                                }
                                .buttonStyle(.plain)
                                .disabled(index == 0)

                                Button {
                                    moveCategory(at: index, direction: 1)
                                } label: {
                                    Image(systemName: "chevron.down")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 22, height: 22)
                                }
                                .buttonStyle(.plain)
                                .disabled(index == store.activeCategories.count - 1)

                                Button {
                                    editingCategory = category
                                } label: {
                                    Image(systemName: "pencil")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 24, height: 24)
                                }
                                .buttonStyle(.plain)
                                .help("Edit category")

                                Button {
                                    store.archiveCategory(id: category.id, archived: true)
                                } label: {
                                    Image(systemName: "archivebox")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 24, height: 24)
                                }
                                .buttonStyle(.plain)
                                .help("Archive category")

                                Button {
                                    categoryPendingDelete = category
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 24, height: 24)
                                }
                                .buttonStyle(.plain)
                                .help("Delete category")
                            }
                        }
                        .padding(.vertical, 8)

                        if index < store.activeCategories.count - 1 {
                            Divider().opacity(0.5)
                        }
                    }
                }
            }

            // Inline new category
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    TextField("New category", text: $newCategoryName)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 220)
                        .onSubmit(addCategory)

                    ColorPresetPicker(colorHex: $newCategoryColor)

                    Button("Add", action: addCategory)
                        .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(.top, 4)

            if !store.archivedCategories.isEmpty {
                DisclosureGroup("Archived (\(store.archivedCategories.count))") {
                    VStack(spacing: 0) {
                        ForEach(store.archivedCategories) { category in
                            HStack(spacing: 10) {
                                CategoryDot(colorHex: category.colorHex, size: 9)
                                Text(category.name)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Restore") {
                                    store.archiveCategory(id: category.id, archived: false)
                                }
                                .font(.caption)
                                Button("Delete", role: .destructive) {
                                    categoryPendingDelete = category
                                }
                                .font(.caption)
                            }
                            .padding(.vertical, 6)
                        }
                    }
                    .padding(.top, 4)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 6)
            }
        }
    }

    // MARK: - Labels

    private var labelsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Labels")

            if !store.labels.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(store.labels) { label in
                        HStack(spacing: 6) {
                            CategoryDot(colorHex: label.colorHex, size: 7)
                            Text(label.name)
                                .font(.callout)
                            Button {
                                editingLabel = label
                            } label: {
                                Image(systemName: "pencil")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            Button {
                                store.deleteLabel(id: label.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 5))
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("New label", text: $newLabelName)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 220)
                    .onSubmit(addLabel)

                ColorPresetPicker(colorHex: $newLabelColor)

                Button("Add", action: addLabel)
                    .disabled(newLabelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 2)
        }
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Appearance")

            HStack {
                Text("Theme")
                    .font(.body)
                Spacer()
                Picker("", selection: Binding(
                    get: { store.settings.appearanceMode },
                    set: { mode in store.updateSettings { $0.appearanceMode = mode } }
                )) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 210)
            }
        }
    }

    // MARK: - Calendar Preferences

    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Calendar")

            HStack {
                Text("Week starts on")
                Spacer()
                Picker("", selection: Binding(
                    get: { store.settings.weekStartsOn },
                    set: { day in store.updateSettings { $0.weekStartsOn = day } }
                )) {
                    Text("Sunday").tag(1)
                    Text("Monday").tag(2)
                }
                .labelsHidden()
                .frame(width: 120)
            }

            Toggle("Show scheduled tasks on calendar", isOn: Binding(
                get: { store.settings.showTasksOnCalendar },
                set: { val in store.updateSettings { $0.showTasksOnCalendar = val } }
            ))

            Toggle("Show task deadlines on calendar", isOn: Binding(
                get: { store.settings.showDeadlinesOnCalendar },
                set: { val in store.updateSettings { $0.showDeadlinesOnCalendar = val } }
            ))
        }
    }

    // MARK: - Integrations

    private var integrationsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Integrations")

            HStack {
                Text("Google Calendar")
                Spacer()
                Text(syncStatusText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Data Export

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Data")

            HStack(spacing: 12) {
                Button("Export JSON") {
                    exportJSON()
                }
                if let exportMessage {
                    Text(exportMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            Divider().opacity(0.6)
        }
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
        VStack(alignment: .leading, spacing: 14) {
            Text("Edit Category")
                .font(.headline)

            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)

            ColorPresetPicker(colorHex: $colorHex)

            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Button("Save") {
                    var copy = original
                    copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.colorHex = colorHex
                    onSave(copy)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 340)
    }
}

private struct LabelEditorSheet: View {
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
        VStack(alignment: .leading, spacing: 14) {
            Text("Edit Label")
                .font(.headline)

            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)

            ColorPresetPicker(colorHex: $colorHex)

            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Button("Save") {
                    var copy = original
                    copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.colorHex = colorHex
                    onSave(copy)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 340)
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
