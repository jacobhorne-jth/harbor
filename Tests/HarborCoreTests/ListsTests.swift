import Testing
import Foundation
@testable import HarborCore

@Suite("Lists")
struct ListsTests {
    @Test @MainActor func shoppingItemLifecycleAndReAddPreservesHistory() throws {
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)
        let groceries = store.createCategory(name: "Personal", colorHex: "#D97706")!

        // Name-only capture requires no optional fields
        let item = store.createShoppingItem(name: "Oat milk", quantity: "2", storeName: "Trader Joe's", listName: "Groceries", categoryID: groceries.id)!
        #expect(store.activeShoppingItems.count == 1)
        #expect(store.purchasedShoppingItems.isEmpty)

        store.toggleShoppingItemPurchased(id: item.id)
        #expect(store.activeShoppingItems.isEmpty)
        #expect(store.purchasedShoppingItems.count == 1)

        // Re-adding creates a fresh active record while keeping purchase history
        let reAdded = store.reAddShoppingItem(from: store.purchasedShoppingItems[0])!
        #expect(reAdded.id != item.id)
        #expect(store.activeShoppingItems.count == 1)
        #expect(store.purchasedShoppingItems.count == 1)

        // Deleting category safely nullifies references
        store.deleteCategory(id: groceries.id)
        #expect(store.shoppingItems.allSatisfy { $0.categoryID == nil })

        // Deleting records sync tombstone
        store.deleteShoppingItem(id: reAdded.id)
        let tombstones = try repo.fetchTombstones()
        #expect(tombstones.contains { $0.entityType == "shopping_item" && $0.recordID == reAdded.id })
    }

    @Test @MainActor func wishListItemLifecycleURLAndExport() throws {
        let repo = try HarborRepository.openInMemory()
        let store = HarborStore(repository: repo)

        let item = store.createWishListItem(
            name: "Mechanical keyboard",
            urlString: "example.com/kb",
            price: 179.5,
            notes: "Low profile",
            priority: .medium
        )!
        #expect(item.validURL?.absoluteString == "https://example.com/kb")
        #expect(store.activeWishListItems.count == 1)

        store.toggleWishListItemPurchased(id: item.id)
        #expect(store.activeWishListItems.isEmpty)
        #expect(store.purchasedWishListItems.count == 1)

        store.toggleWishListItemPurchased(id: item.id)
        #expect(store.activeWishListItems.count == 1)

        let data = try store.exportJSONData()
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("Mechanical keyboard"))

        store.deleteWishListItem(id: item.id)
        let tombstones = try repo.fetchTombstones()
        #expect(tombstones.contains { $0.entityType == "wish_list_item" && $0.recordID == item.id })
    }
}
