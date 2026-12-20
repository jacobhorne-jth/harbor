import Foundation
import Testing
@testable import HarborCore

@Suite("Persistence")
struct PersistenceTests {
    @Test func appliesMigrationsAndPersistsAcrossReopen() throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("harbor-test-\(UUID().uuidString).sqlite")
        defer {
            try? FileManager.default.removeItem(at: tempURL)
            try? FileManager.default.removeItem(atPath: tempURL.path + "-wal")
            try? FileManager.default.removeItem(atPath: tempURL.path + "-shm")
        }

        let category = HarborCategory(name: "Research", colorHex: "#8B5CF6")
        let label = HarborLabel(name: "Focus", colorHex: "#3B82F6")
        let task = TaskItem(
            title: "Read paper",
            notes: "Section 3",
            listType: .haveToDo,
            categoryID: category.id,
            labelIDs: [label.id],
            scheduledDate: Date(timeIntervalSince1970: 1_766_100_000),
            dueDate: Date(timeIntervalSince1970: 1_766_186_400),
            recurrence: RecurrenceRule(frequency: .weekly, interval: 1, weekdays: [2]),
            priority: .high,
            subtasks: [TaskSubtask(title: "Take notes", isCompleted: true)]
        )
        let activeBlock = TimeBlock(
            activityName: "Literature review",
            categoryID: category.id,
            startedAt: Date(timeIntervalSince1970: 1_766_100_000),
            endedAt: nil,
            linkedTaskID: task.id
        )

        do {
            let db = try SQLiteDatabase(path: tempURL.path)
            let repo = try HarborRepository(database: db)
            #expect(try DatabaseMigrations.appliedVersion(in: db) == DatabaseMigrations.currentVersion)
            try repo.saveCategory(category)
            try repo.saveLabel(label)
            try repo.saveTask(task)
            try repo.saveTimeBlock(activeBlock)
        }

        // Reopen and verify everything survived
        let db2 = try SQLiteDatabase(path: tempURL.path)
        let repo2 = try HarborRepository(database: db2)
        let loadedCategories = try repo2.fetchCategories()
        let loadedLabels = try repo2.fetchLabels()
        let loadedTasks = try repo2.fetchTasks()
        let loadedBlocks = try repo2.fetchTimeBlocks()

        #expect(loadedCategories.count == 1)
        #expect(loadedCategories[0].colorHex == "#8B5CF6")
        #expect(loadedLabels.count == 1)
        #expect(loadedTasks.count == 1)
        #expect(loadedTasks[0].subtasks.count == 1)
        #expect(loadedTasks[0].recurrence?.weekdays == [2])
        #expect(loadedBlocks.count == 1)
        #expect(loadedBlocks[0].isActive == true)
        #expect(loadedBlocks[0].linkedTaskID == task.id)
    }

    @Test func deletingCategoryNullifiesChildReferencesSafely() throws {
        let repo = try HarborRepository.openInMemory()
        let cat = HarborCategory(name: "Admin", colorHex: "#64748B")
        let task = TaskItem(title: "Pay invoice", categoryID: cat.id)
        let event = CalendarEvent(
            title: "Errand",
            startAt: Date(),
            endAt: Date().addingTimeInterval(1800),
            categoryID: cat.id
        )
        let block = TimeBlock(activityName: "Paperwork", categoryID: cat.id, startedAt: Date(), endedAt: Date().addingTimeInterval(900))

        try repo.saveCategory(cat)
        try repo.saveTask(task)
        try repo.saveEvent(event)
        try repo.saveTimeBlock(block)

        try repo.deleteCategory(id: cat.id)

        #expect(try repo.fetchCategories().isEmpty)
        #expect(try repo.fetchTasks()[0].categoryID == nil)
        #expect(try repo.fetchEvents()[0].categoryID == nil)
        #expect(try repo.fetchTimeBlocks()[0].categoryID == nil)

        let tombstones = try repo.fetchTombstones()
        #expect(tombstones.count == 1)
        #expect(tombstones[0].entityType == "category")
        #expect(tombstones[0].recordID == cat.id)
    }

    @Test func migratesFromV1ToV2AndBackfillsUpdatedAt() throws {
        let db = try SQLiteDatabase(path: ":memory:")
        try db.execute("""
            CREATE TABLE schema_migrations (
                version INTEGER PRIMARY KEY NOT NULL,
                name TEXT NOT NULL,
                applied_at REAL NOT NULL
            );
        """)
        let v1 = DatabaseMigrations.all.first { $0.version == 1 }!
        for stmt in v1.statements {
            try db.execute(stmt)
        }
        try db.run(
            "INSERT INTO schema_migrations (version, name, applied_at) VALUES (1, 'initial_schema', ?);",
            bindings: [.date(Date(timeIntervalSince1970: 1_760_000_000))]
        )
        let catID = UUID()
        let createdAt = Date(timeIntervalSince1970: 1_760_000_123)
        try db.run(
            "INSERT INTO categories (id, name, color_hex, sort_order, is_archived, created_at) VALUES (?, 'Work', '#3B82F6', 0, 0, ?);",
            bindings: [.uuid(catID), .date(createdAt)]
        )

        let repo = try HarborRepository(database: db)
        #expect(try DatabaseMigrations.appliedVersion(in: db) == DatabaseMigrations.currentVersion)
        let categories = try repo.fetchCategories()
        #expect(categories.count == 1)
        #expect(categories[0].updatedAt == createdAt)
        #expect(try repo.fetchTombstones().isEmpty)
    }
}
