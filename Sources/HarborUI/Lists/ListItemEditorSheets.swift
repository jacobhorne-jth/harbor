import SwiftUI
import HarborCore

public struct ShoppingItemEditorSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Bindable public var store: HarborStore

    @State private var name: String
    @State private var quantity: String
    @State private var storeName: String
    @State private var listName: String
    @State private var categoryID: UUID?

    private let original: ShoppingItem

    public init(store: HarborStore, item: ShoppingItem) {
        self.store = store
        self.original = item
        self._name = State(initialValue: item.name)
        self._quantity = State(initialValue: item.quantity)
        self._storeName = State(initialValue: item.storeName)
        self._listName = State(initialValue: item.listName)
        self._categoryID = State(initialValue: item.categoryID)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit Item")
                .font(.system(size: 17, weight: .semibold))

            HarborInputBox(height: 40) {
                TextField("Item name", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Quantity")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    HarborInputBox(height: 36) {
                        TextField("Optional", text: $quantity)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Store")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    HarborInputBox(height: 36) {
                        TextField("Optional", text: $storeName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                    }
                }
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("List")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    HarborInputBox(height: 36) {
                        TextField("Shopping", text: $listName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Category")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Picker("Category", selection: $categoryID) {
                        Text("None").tag(Optional<UUID>.none)
                        ForEach(store.activeCategories) { cat in
                            Text(cat.name).tag(Optional(cat.id))
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            HStack(spacing: 10) {
                Button(role: .destructive) {
                    store.deleteShoppingItem(id: original.id)
                    dismiss()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                .help("Delete item")

                Spacer()

                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)

                Button("Save") {
                    var copy = original
                    copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.quantity = quantity.trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.storeName = storeName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let trimmedList = listName.trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.listName = trimmedList.isEmpty ? "Shopping" : trimmedList
                    copy.categoryID = categoryID
                    store.updateShoppingItem(copy)
                    dismiss()
                }
                .buttonStyle(HarborPrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 440)
        .background(HarborTheme.panelBackground(colorScheme))
    }
}

public struct WishListItemEditorSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Bindable public var store: HarborStore

    @State private var name: String
    @State private var urlString: String
    @State private var priceText: String
    @State private var notes: String
    @State private var priority: TaskPriority
    @State private var categoryID: UUID?

    private let original: WishListItem

    public init(store: HarborStore, item: WishListItem) {
        self.store = store
        self.original = item
        self._name = State(initialValue: item.name)
        self._urlString = State(initialValue: item.urlString)
        if let price = item.price {
            self._priceText = State(initialValue: price == price.rounded() ? "\(Int(price))" : String(format: "%.2f", price))
        } else {
            self._priceText = State(initialValue: "")
        }
        self._notes = State(initialValue: item.notes)
        self._priority = State(initialValue: item.priority)
        self._categoryID = State(initialValue: item.categoryID)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit Wish List Item")
                .font(.system(size: 17, weight: .semibold))

            HarborInputBox(height: 40) {
                TextField("Item name", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Price")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    HarborInputBox(height: 36) {
                        TextField("Optional", text: $priceText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5).monospacedDigit())
                    }
                }
                .frame(width: 130)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Priority")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Picker("Priority", selection: $priority) {
                        ForEach(TaskPriority.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Category")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Picker("Category", selection: $categoryID) {
                        Text("None").tag(Optional<UUID>.none)
                        ForEach(store.activeCategories) { cat in
                            Text(cat.name).tag(Optional(cat.id))
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Link")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                HarborInputBox(height: 36) {
                    TextField("https://...", text: $urlString)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Notes")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                HarborInputBox(height: nil) {
                    TextField("Optional", text: $notes, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                        .lineLimit(2...4)
                }
            }

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            HStack(spacing: 10) {
                Button(role: .destructive) {
                    store.deleteWishListItem(id: original.id)
                    dismiss()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                .help("Delete item")

                Spacer()

                Button("Cancel") { dismiss() }
                    .buttonStyle(HarborSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)

                Button("Save") {
                    var copy = original
                    copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.urlString = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
                    let cleanedPrice = priceText
                        .replacingOccurrences(of: "$", with: "")
                        .replacingOccurrences(of: ",", with: "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.price = cleanedPrice.isEmpty ? nil : Double(cleanedPrice)
                    copy.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
                    copy.priority = priority
                    copy.categoryID = categoryID
                    store.updateWishListItem(copy)
                    dismiss()
                }
                .buttonStyle(HarborPrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 460)
        .background(HarborTheme.panelBackground(colorScheme))
    }
}
