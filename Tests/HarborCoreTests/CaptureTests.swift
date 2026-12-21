import Foundation
import Testing
@testable import HarborCore

@Suite("Universal Capture & Inbox")
struct CaptureTests {
    @MainActor
    private func makeStore() throws -> HarborStore {
        let db = try SQLiteDatabase(path: ":memory:")
        let repo = try HarborRepository(database: db)
        return HarborStore(repository: repo)
    }

    @MainActor
    @Test func capturePersistsTextAndVoiceSourcesAndExports() throws {
        let db = try SQLiteDatabase(path: ":memory:")
        let repo = try HarborRepository(database: db)
        let store = HarborStore(repository: repo)

        let textItem = try #require(store.createCaptureItem(text: "Look into ergonomic desk lamp", source: .text))
        let voiceItem = try #require(store.createCaptureItem(text: "Pick up oat milk tomorrow", source: .voice))

        #expect(store.pendingCaptureItems.count == 2)
        #expect(store.processedCaptureItems.isEmpty)
        #expect(textItem.source == .text)
        #expect(voiceItem.source == .voice)

        // Blank whitespace should be ignored.
        #expect(store.createCaptureItem(text: "   \n  ") == nil)

        // Reload from persistence confirms durability.
        let reloaded = HarborStore(repository: repo)
        #expect(reloaded.captureItems.count == 2)

        // JSON export includes capture items.
        let data = try reloaded.exportJSONData()
        let json = String(data: data, encoding: .utf8) ?? ""
        #expect(json.contains("Look into ergonomic desk lamp"))
        #expect(json.contains("Pick up oat milk tomorrow"))
    }

    @MainActor
    @Test func promotesCaptureToTaskShoppingAndWishListWithLinks() throws {
        let store = try makeStore()
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 20
        comps.hour = 10
        let ref = try #require(Calendar.current.date(from: comps))

        let taskDump = try #require(store.createCaptureItem(text: "Call dentist tomorrow", source: .voice, createdAt: ref))
        let shopDump = try #require(store.createCaptureItem(text: "Olive oil", source: .text, createdAt: ref))
        let wishDump = try #require(store.createCaptureItem(text: "Mechanical keyboard", source: .voice, createdAt: ref))

        let task = try #require(store.promoteCaptureToTask(id: taskDump.id, referenceDate: ref))
        #expect(task.title == "Call dentist")
        #expect(task.scheduledDate != nil)

        let shop = try #require(store.promoteCaptureToShoppingItem(id: shopDump.id, now: ref))
        #expect(shop.name == "Olive oil")

        let wish = try #require(store.promoteCaptureToWishListItem(id: wishDump.id, now: ref))
        #expect(wish.name == "Mechanical keyboard")

        #expect(store.pendingCaptureItems.isEmpty)
        #expect(store.processedCaptureItems.count == 3)

        let processedTask = try #require(store.captureItems.first { $0.id == taskDump.id })
        #expect(processedTask.processedTarget == "task")
        #expect(processedTask.processedRecordID == task.id)

        // Restore pulls it cleanly back into Inbox.
        store.restoreCaptureItem(id: taskDump.id)
        #expect(store.pendingCaptureItems.count == 1)
        #expect(store.pendingCaptureItems.first?.processedRecordID == nil)
    }

    @MainActor
    @Test func archiveAndDeleteCreateTombstone() throws {
        let db = try SQLiteDatabase(path: ":memory:")
        let repo = try HarborRepository(database: db)
        let store = HarborStore(repository: repo)

        let item = try #require(store.createCaptureItem(text: "Random walking thought"))
        store.markCaptureProcessed(id: item.id, target: "archived")
        #expect(store.pendingCaptureItems.isEmpty)
        #expect(store.processedCaptureItems.first?.targetDisplayName == "Archived")

        store.deleteCaptureItem(id: item.id)
        #expect(store.captureItems.isEmpty)

        let tombstones = try db.query(
            "SELECT entity_type, record_id FROM sync_tombstones WHERE entity_type = 'capture_item';"
        ) { row in (row.string(0) ?? "", row.string(1) ?? "") }
        #expect(tombstones.count == 1)
        #expect(tombstones[0].1 == item.id.uuidString)
    }
}
