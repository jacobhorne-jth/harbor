import SwiftUI
import HarborCore

public enum ListsTab: String, CaseIterable, Identifiable {
    case shopping = "Shopping"
    case wishList = "Wish List"

    public var id: String { rawValue }
}

public struct ListsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL
    @Bindable public var store: HarborStore

    @State private var tab: ListsTab
    @State private var newShoppingInput = ""
    @State private var selectedListName: String = "All"
    @State private var showShoppingHistory = false
    @State private var editingShoppingItem: ShoppingItem? = nil

    @State private var newWishInput = ""
    @State private var showWishPurchased = false
    @State private var editingWishItem: WishListItem? = nil

    public init(store: HarborStore, initialTab: ListsTab = .shopping) {
        self.store = store
        self._tab = State(initialValue: initialTab)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                switch tab {
                case .shopping:
                    shoppingContent
                case .wishList:
                    wishListContent
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .frame(maxWidth: 880, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(HarborTheme.canvasBackground(colorScheme))
        .sheet(item: $editingShoppingItem) { item in
            ShoppingItemEditorSheet(store: store, item: item)
        }
        .sheet(item: $editingWishItem) { item in
            WishListItemEditorSheet(store: store, item: item)
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Text(tab.rawValue)
                .font(.system(size: 27, weight: .bold))
                .tracking(-0.5)

            Spacer()

            HarborSegmentedControl(
                options: ListsTab.allCases,
                selection: $tab,
                title: { $0.rawValue }
            )
        }
    }

    // MARK: - Shopping List

    @ViewBuilder
    private var shoppingContent: some View {
        let listNames = store.shoppingListNames
        let activeItems = store.activeShoppingItems.filter {
            selectedListName == "All" || $0.listName == selectedListName
        }
        let historyItems = store.purchasedShoppingItems.filter {
            selectedListName == "All" || $0.listName == selectedListName
        }

        if listNames.count > 1 {
            HStack(spacing: 6) {
                listFilterPill("All")
                ForEach(listNames, id: \.self) { name in
                    listFilterPill(name)
                }
            }
        }

        HarborPanel(title: "To Buy", count: activeItems.count) {
            VStack(alignment: .leading, spacing: 0) {
                if activeItems.isEmpty {
                    HarborEmptyState(
                        systemImage: "bag",
                        title: "Nothing to buy"
                    )
                    .frame(minHeight: 150)
                } else {
                    ForEach(Array(activeItems.enumerated()), id: \.element.id) { idx, item in
                        shoppingRow(item)
                        if idx < activeItems.count - 1 {
                            Rectangle()
                                .fill(HarborTheme.borderSubtle(colorScheme))
                                .frame(height: 1)
                                .padding(.leading, 50)
                        }
                    }
                }

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                HStack(spacing: 10) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Add an item...", text: $newShoppingInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14.5))
                        .onSubmit(addShoppingItem)
                    if !newShoppingInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button("Add", action: addShoppingItem)
                            .buttonStyle(HarborPrimaryButtonStyle())
                    }
                }
                .padding(.horizontal, 18)
                .frame(height: 48)
                .background(HarborTheme.panelHeaderBackground(colorScheme).opacity(0.7))
            }
        }

        if !historyItems.isEmpty {
            HarborPanel(
                title: "Purchased",
                count: historyItems.count,
                trailing: {
                    HarborPanelAction(showShoppingHistory ? "Hide" : "Show") {
                        withAnimation(.easeOut(duration: 0.14)) {
                            showShoppingHistory.toggle()
                        }
                    }
                }
            ) {
                if showShoppingHistory {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(historyItems.enumerated()), id: \.element.id) { idx, item in
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary.opacity(0.7))

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.name)
                                        .font(.system(size: 14))
                                        .foregroundStyle(.secondary)
                                    if !item.storeName.isEmpty || !item.quantity.isEmpty {
                                        Text([item.quantity, item.storeName].filter { !$0.isEmpty }.joined(separator: " · "))
                                            .font(.system(size: 12))
                                            .foregroundStyle(.tertiary)
                                    }
                                }

                                Spacer()

                                Button("Re-add") {
                                    store.reAddShoppingItem(from: item)
                                }
                                .buttonStyle(HarborSecondaryButtonStyle(compact: true))

                                Button {
                                    store.deleteShoppingItem(id: item.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 26, height: 26)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)

                            if idx < historyItems.count - 1 {
                                Rectangle()
                                    .fill(HarborTheme.borderSubtle(colorScheme))
                                    .frame(height: 1)
                            }
                        }
                    }
                }
            }
        }
    }

    private func listFilterPill(_ name: String) -> some View {
        let selected = selectedListName == name
        return Button {
            selectedListName = name
        } label: {
            Text(name)
                .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? HarborTheme.inkOnPrimary(colorScheme) : .secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(
                    selected ? HarborTheme.inkPrimary(colorScheme) : HarborTheme.controlSurface(colorScheme),
                    in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                )
        }
        .buttonStyle(.plain)
    }

    private func shoppingRow(_ item: ShoppingItem) -> some View {
        HStack(spacing: 12) {
            Button {
                store.toggleShoppingItemPurchased(id: item.id)
            } label: {
                Circle()
                    .strokeBorder(Color.secondary.opacity(0.65), lineWidth: 1.5)
                    .frame(width: 20, height: 20)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(.primary)

                let meta = [item.quantity, item.storeName].filter { !$0.isEmpty }
                if !meta.isEmpty || item.categoryID != nil {
                    HStack(spacing: 8) {
                        if !meta.isEmpty {
                            Text(meta.joined(separator: " · "))
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                        if let catID = item.categoryID, let cat = store.categoriesByID[catID] {
                            CategoryDotLabel(category: cat, font: .system(size: 12))
                        }
                    }
                }
            }

            Spacer()

            if selectedListName == "All" && store.shoppingListNames.count > 1 {
                Text(item.listName)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture {
            editingShoppingItem = item
        }
        .contextMenu {
            Button("Mark Purchased") { store.toggleShoppingItemPurchased(id: item.id) }
            Button("Edit") { editingShoppingItem = item }
            Divider()
            Button("Delete", role: .destructive) { store.deleteShoppingItem(id: item.id) }
        }
    }

    // MARK: - Wish List

    @ViewBuilder
    private var wishListContent: some View {
        let activeItems = store.activeWishListItems
        let purchasedItems = store.purchasedWishListItems

        HarborPanel(title: "Saved", count: activeItems.count) {
            VStack(alignment: .leading, spacing: 0) {
                if activeItems.isEmpty {
                    HarborEmptyState(
                        systemImage: "sparkles",
                        title: "Wish list is empty"
                    )
                    .frame(minHeight: 150)
                } else {
                    ForEach(Array(activeItems.enumerated()), id: \.element.id) { idx, item in
                        wishRow(item)
                        if idx < activeItems.count - 1 {
                            Rectangle()
                                .fill(HarborTheme.borderSubtle(colorScheme))
                                .frame(height: 1)
                                .padding(.leading, 50)
                        }
                    }
                }

                Rectangle()
                    .fill(HarborTheme.borderSubtle(colorScheme))
                    .frame(height: 1)

                HStack(spacing: 10) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Add a wish list item...", text: $newWishInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14.5))
                        .onSubmit(addWishItem)
                    if !newWishInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button("Add", action: addWishItem)
                            .buttonStyle(HarborPrimaryButtonStyle())
                    }
                }
                .padding(.horizontal, 18)
                .frame(height: 48)
                .background(HarborTheme.panelHeaderBackground(colorScheme).opacity(0.7))
            }
        }

        if !purchasedItems.isEmpty {
            HarborPanel(
                title: "Purchased",
                count: purchasedItems.count,
                trailing: {
                    HarborPanelAction(showWishPurchased ? "Hide" : "Show") {
                        withAnimation(.easeOut(duration: 0.14)) {
                            showWishPurchased.toggle()
                        }
                    }
                }
            ) {
                if showWishPurchased {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(purchasedItems.enumerated()), id: \.element.id) { idx, item in
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary.opacity(0.7))
                                Text(item.name)
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if let price = item.price {
                                    Text(formatPrice(price))
                                        .font(.system(size: 13).monospacedDigit())
                                        .foregroundStyle(.tertiary)
                                }
                                Button("Restore") {
                                    store.toggleWishListItemPurchased(id: item.id)
                                }
                                .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)

                            if idx < purchasedItems.count - 1 {
                                Rectangle()
                                    .fill(HarborTheme.borderSubtle(colorScheme))
                                    .frame(height: 1)
                            }
                        }
                    }
                }
            }
        }
    }

    private func wishRow(_ item: WishListItem) -> some View {
        let priorityColor = HarborTheme.priorityColor(for: item.priority)
        return HStack(spacing: 12) {
            Button {
                store.toggleWishListItemPurchased(id: item.id)
            } label: {
                Circle()
                    .strokeBorder(item.priority == .none ? Color.secondary.opacity(0.65) : priorityColor, lineWidth: item.priority == .none ? 1.5 : 2)
                    .frame(width: 20, height: 20)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(item.name)
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(.primary)

                    if let url = item.validURL {
                        Button {
                            openURL(url)
                        } label: {
                            Image(systemName: "arrow.up.right.square")
                                .font(.system(size: 12.5))
                                .foregroundStyle(HarborTheme.subtleAccent)
                        }
                        .buttonStyle(.plain)
                        .help(url.absoluteString)
                    }
                }

                if !item.notes.isEmpty || item.categoryID != nil {
                    HStack(spacing: 8) {
                        if let catID = item.categoryID, let cat = store.categoriesByID[catID] {
                            CategoryDotLabel(category: cat, font: .system(size: 12))
                        }
                        if !item.notes.isEmpty {
                            Text(item.notes)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }

            Spacer()

            if let price = item.price {
                Text(formatPrice(price))
                    .font(.system(size: 14, weight: .medium).monospacedDigit())
                    .foregroundStyle(.primary.opacity(0.85))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture {
            editingWishItem = item
        }
        .contextMenu {
            Button("Mark Purchased") { store.toggleWishListItemPurchased(id: item.id) }
            Button("Edit") { editingWishItem = item }
            if let url = item.validURL {
                Button("Open Link") { openURL(url) }
            }
            Divider()
            Button("Delete", role: .destructive) { store.deleteWishListItem(id: item.id) }
        }
    }

    // MARK: - Actions

    private func addShoppingItem() {
        let targetList = selectedListName == "All" ? "Shopping" : selectedListName
        guard store.createShoppingItem(name: newShoppingInput, listName: targetList) != nil else { return }
        newShoppingInput = ""
    }

    private func addWishItem() {
        guard store.createWishListItem(name: newWishInput) != nil else { return }
        newWishInput = ""
    }

    private func formatPrice(_ value: Double) -> String {
        if value == value.rounded() {
            return "$\(Int(value))"
        }
        return String(format: "$%.2f", value)
    }
}
