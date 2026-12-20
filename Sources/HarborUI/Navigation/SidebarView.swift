import SwiftUI
import HarborCore

public struct SidebarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    @Binding public var selection: HarborSection
    public let onQuickAdd: () -> Void

    @AppStorage("harbor.sidebar.categoriesExpanded") private var categoriesExpanded: Bool = true
    @State private var colorPopoverCategoryID: UUID? = nil
    @State private var showingNewCategory: Bool = false
    @State private var editingCategory: HarborCategory? = nil

    public init(
        store: HarborStore,
        selection: Binding<HarborSection>,
        onQuickAdd: @escaping () -> Void
    ) {
        self.store = store
        self._selection = selection
        self.onQuickAdd = onQuickAdd
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Prominent New button
            Button(action: onQuickAdd) {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.system(size: 12.5, weight: .bold))
                    Text("New")
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Text("⌘N")
                        .font(.system(size: 11.5, weight: .medium).monospaced())
                        .opacity(0.65)
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .frame(maxWidth: .infinity)
                .background(
                    HarborTheme.inkPrimary(colorScheme),
                    in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                )
                .foregroundStyle(HarborTheme.inkOnPrimary(colorScheme))
            }
            .buttonStyle(.plain)
            .harborCursor(.pointingHand)
            .padding(.horizontal, 12)
            .padding(.top, 18)
            .padding(.bottom, 18)

            // Primary navigation
            VStack(spacing: 3) {
                ForEach([HarborSection.today, .calendar, .tasks, .habits, .timeBlocks, .lists]) { section in
                    navRow(section)
                }
            }
            .padding(.horizontal, 12)

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            // Collapsible Categories dropdown accessible from every screen
            categoriesSection

            Spacer(minLength: 8)

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)
                .padding(.horizontal, 12)

            navRow(.settings)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
        }
        .frame(width: HarborTheme.sidebarWidth)
        .background(HarborTheme.sidebarBackground(colorScheme))
        .sheet(isPresented: $showingNewCategory) {
            NewCategorySheet(store: store)
        }
        .sheet(item: $editingCategory) { category in
            NewCategorySheet(store: store, editing: category)
        }
    }

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        categoriesExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: categoriesExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 12)
                        Text("Categories")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .frame(height: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)

                Button {
                    showingNewCategory = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
                .help("New category")
            }
            .padding(.horizontal, 14)

            if categoriesExpanded {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(store.activeCategories) { category in
                            HStack(spacing: 8) {
                                Button {
                                    colorPopoverCategoryID = category.id
                                } label: {
                                    CategoryDot(colorHex: category.colorHex, size: 9)
                                        .padding(4)
                                        .contentShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .harborCursor(.pointingHand)
                                .help("Change color")
                                .popover(
                                    isPresented: Binding(
                                        get: { colorPopoverCategoryID == category.id },
                                        set: { if !$0 && colorPopoverCategoryID == category.id { colorPopoverCategoryID = nil } }
                                    ),
                                    arrowEdge: .trailing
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

                                Button {
                                    editingCategory = category
                                } label: {
                                    Text(category.name)
                                        .font(.system(size: 13.5, weight: .medium))
                                        .foregroundStyle(.primary.opacity(0.82))
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .buttonStyle(.plain)
                                .harborCursor(.pointingHand)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 30)
                            .contentShape(Rectangle())
                            .contextMenu {
                                Button("Edit…") { editingCategory = category }
                                Button("Change color…") { colorPopoverCategoryID = category.id }
                                Button("Archive") { store.archiveCategory(id: category.id, archived: true) }
                                Divider()
                                Button("Delete", role: .destructive) { store.deleteCategory(id: category.id) }
                            }
                        }

                        Button {
                            showingNewCategory = true
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: "plus")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .frame(width: 17)
                                Text("New category")
                                    .font(.system(size: 13, weight: .medium))
                                Spacer()
                            }
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 14)
                            .frame(height: 28)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .harborCursor(.pointingHand)
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxHeight: 240)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func navRow(_ section: HarborSection) -> some View {
        let isSelected = selection == section
        return Button {
            selection = section
        } label: {
            HStack(spacing: 11) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .frame(width: 20, alignment: .center)

                Text(section.title)
                    .font(.system(size: 14.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.76))

                Spacer()

                if section == .tasks {
                    let count = TodayPlanner.tasksForTodayList(tasks: store.tasks).count
                    if count > 0 {
                        Text("\(count)")
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                isSelected ? HarborTheme.controlSurface(colorScheme) : Color.clear,
                                in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                            )
                    }
                } else if section == .timeBlocks && store.activeTimeBlock != nil {
                    Circle()
                        .fill(HarborTheme.categoryColor(for: store.activeTimeBlock?.categoryID, in: store.categoriesByID))
                        .frame(width: 8, height: 8)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(
                isSelected ? HarborTheme.panelBackground(colorScheme) : Color.clear,
                in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    .strokeBorder(isSelected ? HarborTheme.border(colorScheme) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
