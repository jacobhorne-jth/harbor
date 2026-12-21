import Foundation

public final class HarborRepository {
    public let database: SQLiteDatabase
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(database: SQLiteDatabase) throws {
        self.database = database
        try DatabaseMigrations.apply(to: database)
    }

    public static func defaultDatabasePath() -> String {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return appSupport
            .appendingPathComponent("Harbor", isDirectory: true)
            .appendingPathComponent("harbor.sqlite")
            .path
    }

    public static func openDefault() throws -> HarborRepository {
        let db = try SQLiteDatabase(path: defaultDatabasePath())
        return try HarborRepository(database: db)
    }

    public static func openInMemory() throws -> HarborRepository {
        let db = try SQLiteDatabase(path: ":memory:")
        return try HarborRepository(database: db)
    }

    // MARK: - Categories

    public func fetchCategories() throws -> [HarborCategory] {
        try database.query("""
            SELECT id, name, color_hex, sort_order, is_archived, created_at, updated_at
            FROM categories
            ORDER BY sort_order ASC, name COLLATE NOCASE ASC;
        """) { row in
            HarborCategory(
                id: row.uuid(0) ?? UUID(),
                name: row.string(1) ?? "",
                colorHex: row.string(2) ?? "#64748B",
                sortOrder: row.int(3) ?? 0,
                isArchived: row.bool(4),
                createdAt: row.date(5) ?? Date(),
                updatedAt: row.date(6)
            )
        }
    }

    public func saveCategory(_ category: HarborCategory) throws {
        try database.run("""
            INSERT INTO categories (id, name, color_hex, sort_order, is_archived, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                color_hex = excluded.color_hex,
                sort_order = excluded.sort_order,
                is_archived = excluded.is_archived,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(category.id),
            .text(category.name),
            .text(HexColorParser.normalize(category.colorHex)),
            .integer(Int64(category.sortOrder)),
            .bool(category.isArchived),
            .date(category.createdAt),
            .date(category.updatedAt)
        ])
    }

    public func deleteCategory(id: UUID) throws {
        try database.transaction {
            try database.run("UPDATE tasks SET category_id = NULL WHERE category_id = ?;", bindings: [.uuid(id)])
            try database.run("UPDATE calendar_events SET category_id = NULL WHERE category_id = ?;", bindings: [.uuid(id)])
            try database.run("UPDATE time_blocks SET category_id = NULL WHERE category_id = ?;", bindings: [.uuid(id)])
            try database.run("UPDATE habits SET category_id = NULL WHERE category_id = ?;", bindings: [.uuid(id)])
            try database.run("UPDATE shopping_items SET category_id = NULL WHERE category_id = ?;", bindings: [.uuid(id)])
            try database.run("UPDATE wish_list_items SET category_id = NULL WHERE category_id = ?;", bindings: [.uuid(id)])
            try database.run("DELETE FROM categories WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "category", recordID: id)
        }
    }

    // MARK: - Labels

    public func fetchLabels() throws -> [HarborLabel] {
        try database.query("""
            SELECT id, name, color_hex, created_at, updated_at
            FROM labels
            ORDER BY name COLLATE NOCASE ASC;
        """) { row in
            HarborLabel(
                id: row.uuid(0) ?? UUID(),
                name: row.string(1) ?? "",
                colorHex: row.string(2) ?? "#64748B",
                createdAt: row.date(3) ?? Date(),
                updatedAt: row.date(4)
            )
        }
    }

    public func saveLabel(_ label: HarborLabel) throws {
        try database.run("""
            INSERT INTO labels (id, name, color_hex, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                color_hex = excluded.color_hex,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(label.id),
            .text(label.name),
            .text(HexColorParser.normalize(label.colorHex)),
            .date(label.createdAt),
            .date(label.updatedAt)
        ])
    }

    public func deleteLabel(id: UUID) throws {
        try database.transaction {
            let tasks = try fetchTasks()
            for var task in tasks where task.labelIDs.contains(id) {
                task.labelIDs.removeAll { $0 == id }
                try saveTask(task)
            }
            let events = try fetchEvents()
            for var event in events where event.labelIDs.contains(id) {
                event.labelIDs.removeAll { $0 == id }
                try saveEvent(event)
            }
            let blocks = try fetchTimeBlocks()
            for var block in blocks where block.labelIDs.contains(id) {
                block.labelIDs.removeAll { $0 == id }
                try saveTimeBlock(block)
            }
            try database.run("DELETE FROM labels WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "label", recordID: id)
        }
    }

    // MARK: - Tasks

    public func fetchTasks() throws -> [TaskItem] {
        try database.query("""
            SELECT id, title, notes, list_type, category_id, label_ids_json,
                   scheduled_date, scheduled_has_time, due_date, due_has_time,
                   recurrence_json, priority, subtasks_json, sort_order,
                   completed_at, deleted_at, created_at, updated_at
            FROM tasks
            ORDER BY sort_order ASC, created_at ASC;
        """) { row in
            TaskItem(
                id: row.uuid(0) ?? UUID(),
                title: row.string(1) ?? "",
                notes: row.string(2) ?? "",
                listType: TaskListType(rawValue: row.string(3) ?? "") ?? .haveToDo,
                categoryID: row.uuid(4),
                labelIDs: self.decodeJSON([UUID].self, from: row.string(5)) ?? [],
                scheduledDate: row.date(6),
                scheduledHasTime: row.bool(7),
                dueDate: row.date(8),
                dueHasTime: row.bool(9),
                recurrence: self.decodeJSON(RecurrenceRule.self, from: row.string(10)),
                priority: TaskPriority(rawValue: row.int(11) ?? 0) ?? .none,
                subtasks: self.decodeJSON([TaskSubtask].self, from: row.string(12)) ?? [],
                sortOrder: row.int(13) ?? 0,
                completedAt: row.date(14),
                deletedAt: row.date(15),
                createdAt: row.date(16) ?? Date(),
                updatedAt: row.date(17) ?? Date()
            )
        }
    }

    public func saveTask(_ task: TaskItem) throws {
        try database.run("""
            INSERT INTO tasks (
                id, title, notes, list_type, category_id, label_ids_json,
                scheduled_date, scheduled_has_time, due_date, due_has_time,
                recurrence_json, priority, subtasks_json, sort_order,
                completed_at, deleted_at, created_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                title = excluded.title,
                notes = excluded.notes,
                list_type = excluded.list_type,
                category_id = excluded.category_id,
                label_ids_json = excluded.label_ids_json,
                scheduled_date = excluded.scheduled_date,
                scheduled_has_time = excluded.scheduled_has_time,
                due_date = excluded.due_date,
                due_has_time = excluded.due_has_time,
                recurrence_json = excluded.recurrence_json,
                priority = excluded.priority,
                subtasks_json = excluded.subtasks_json,
                sort_order = excluded.sort_order,
                completed_at = excluded.completed_at,
                deleted_at = excluded.deleted_at,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(task.id),
            .text(task.title),
            .text(task.notes),
            .text(task.listType.rawValue),
            .uuid(task.categoryID),
            .text(encodeJSON(task.labelIDs) ?? "[]"),
            .date(task.scheduledDate),
            .bool(task.scheduledHasTime),
            .date(task.dueDate),
            .bool(task.dueHasTime),
            task.recurrence.flatMap(encodeJSON).map(SQLiteValue.text) ?? .null,
            .integer(Int64(task.priority.rawValue)),
            .text(encodeJSON(task.subtasks) ?? "[]"),
            .integer(Int64(task.sortOrder)),
            .date(task.completedAt),
            .date(task.deletedAt),
            .date(task.createdAt),
            .date(task.updatedAt)
        ])
    }

    public func deleteTaskPermanently(id: UUID) throws {
        try database.transaction {
            try database.run("DELETE FROM tasks WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "task", recordID: id)
        }
    }

    // MARK: - Task Completion Records

    public func fetchCompletionRecords() throws -> [TaskCompletionRecord] {
        try database.query("""
            SELECT id, task_id, task_title, category_id, completed_at
            FROM task_completion_records
            ORDER BY completed_at DESC;
        """) { row in
            TaskCompletionRecord(
                id: row.uuid(0) ?? UUID(),
                taskID: row.uuid(1) ?? UUID(),
                taskTitle: row.string(2) ?? "",
                categoryID: row.uuid(3),
                completedAt: row.date(4) ?? Date()
            )
        }
    }

    public func saveCompletionRecord(_ record: TaskCompletionRecord) throws {
        try database.run("""
            INSERT INTO task_completion_records (id, task_id, task_title, category_id, completed_at)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(id) DO NOTHING;
        """, bindings: [
            .uuid(record.id),
            .uuid(record.taskID),
            .text(record.taskTitle),
            .uuid(record.categoryID),
            .date(record.completedAt)
        ])
    }

    public func deleteCompletionRecord(id: UUID) throws {
        try database.run("DELETE FROM task_completion_records WHERE id = ?;", bindings: [.uuid(id)])
    }

    // MARK: - Calendar Events

    public func fetchEvents() throws -> [CalendarEvent] {
        try database.query("""
            SELECT id, title, notes, location, start_at, end_at, is_all_day,
                   category_id, label_ids_json, recurrence_json, reminder_minutes,
                   linked_task_id, external_source, external_id, external_updated_at,
                   created_at, updated_at
            FROM calendar_events
            ORDER BY start_at ASC;
        """) { row in
            CalendarEvent(
                id: row.uuid(0) ?? UUID(),
                title: row.string(1) ?? "",
                notes: row.string(2) ?? "",
                location: row.string(3) ?? "",
                startAt: row.date(4) ?? Date(),
                endAt: row.date(5) ?? Date(),
                isAllDay: row.bool(6),
                categoryID: row.uuid(7),
                labelIDs: self.decodeJSON([UUID].self, from: row.string(8)) ?? [],
                recurrence: self.decodeJSON(RecurrenceRule.self, from: row.string(9)),
                reminderMinutes: row.int(10),
                linkedTaskID: row.uuid(11),
                externalSource: row.string(12),
                externalID: row.string(13),
                externalUpdatedAt: row.date(14),
                createdAt: row.date(15) ?? Date(),
                updatedAt: row.date(16) ?? Date()
            )
        }
    }

    public func saveEvent(_ event: CalendarEvent) throws {
        try database.run("""
            INSERT INTO calendar_events (
                id, title, notes, location, start_at, end_at, is_all_day,
                category_id, label_ids_json, recurrence_json, reminder_minutes,
                linked_task_id, external_source, external_id, external_updated_at,
                created_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                title = excluded.title,
                notes = excluded.notes,
                location = excluded.location,
                start_at = excluded.start_at,
                end_at = excluded.end_at,
                is_all_day = excluded.is_all_day,
                category_id = excluded.category_id,
                label_ids_json = excluded.label_ids_json,
                recurrence_json = excluded.recurrence_json,
                reminder_minutes = excluded.reminder_minutes,
                linked_task_id = excluded.linked_task_id,
                external_source = excluded.external_source,
                external_id = excluded.external_id,
                external_updated_at = excluded.external_updated_at,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(event.id),
            .text(event.title),
            .text(event.notes),
            .text(event.location),
            .date(event.startAt),
            .date(event.endAt),
            .bool(event.isAllDay),
            .uuid(event.categoryID),
            .text(encodeJSON(event.labelIDs) ?? "[]"),
            event.recurrence.flatMap(encodeJSON).map(SQLiteValue.text) ?? .null,
            .int(event.reminderMinutes),
            .uuid(event.linkedTaskID),
            event.externalSource.map(SQLiteValue.text) ?? .null,
            event.externalID.map(SQLiteValue.text) ?? .null,
            .date(event.externalUpdatedAt),
            .date(event.createdAt),
            .date(event.updatedAt)
        ])
    }

    public func deleteEvent(id: UUID) throws {
        try database.transaction {
            try database.run("DELETE FROM calendar_events WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "calendar_event", recordID: id)
        }
    }

    // MARK: - Time Blocks

    public func fetchTimeBlocks() throws -> [TimeBlock] {
        try database.query("""
            SELECT id, activity_name, notes, category_id, label_ids_json,
                   started_at, ended_at, adjusted_duration_seconds,
                   linked_task_id, linked_event_id, created_at, updated_at
            FROM time_blocks
            ORDER BY started_at DESC;
        """) { row in
            TimeBlock(
                id: row.uuid(0) ?? UUID(),
                activityName: row.string(1) ?? "",
                notes: row.string(2) ?? "",
                categoryID: row.uuid(3),
                labelIDs: self.decodeJSON([UUID].self, from: row.string(4)) ?? [],
                startedAt: row.date(5) ?? Date(),
                endedAt: row.date(6),
                adjustedDurationSeconds: row.int(7),
                linkedTaskID: row.uuid(8),
                linkedEventID: row.uuid(9),
                createdAt: row.date(10) ?? Date(),
                updatedAt: row.date(11) ?? Date()
            )
        }
    }

    public func saveTimeBlock(_ block: TimeBlock) throws {
        try database.run("""
            INSERT INTO time_blocks (
                id, activity_name, notes, category_id, label_ids_json,
                started_at, ended_at, adjusted_duration_seconds,
                linked_task_id, linked_event_id, created_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                activity_name = excluded.activity_name,
                notes = excluded.notes,
                category_id = excluded.category_id,
                label_ids_json = excluded.label_ids_json,
                started_at = excluded.started_at,
                ended_at = excluded.ended_at,
                adjusted_duration_seconds = excluded.adjusted_duration_seconds,
                linked_task_id = excluded.linked_task_id,
                linked_event_id = excluded.linked_event_id,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(block.id),
            .text(block.activityName),
            .text(block.notes),
            .uuid(block.categoryID),
            .text(encodeJSON(block.labelIDs) ?? "[]"),
            .date(block.startedAt),
            .date(block.endedAt),
            .int(block.adjustedDurationSeconds),
            .uuid(block.linkedTaskID),
            .uuid(block.linkedEventID),
            .date(block.createdAt),
            .date(block.updatedAt)
        ])
    }

    public func deleteTimeBlock(id: UUID) throws {
        try database.transaction {
            try database.run("DELETE FROM time_blocks WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "time_block", recordID: id)
        }
    }

    // MARK: - Habits

    public func fetchHabits() throws -> [Habit] {
        try database.query("""
            SELECT id, name, kind, target_value, unit, category_id,
                   scheduled_weekdays_json, sort_order, is_archived,
                   created_at, updated_at
            FROM habits
            ORDER BY sort_order ASC, created_at ASC;
        """) { row in
            Habit(
                id: row.uuid(0) ?? UUID(),
                name: row.string(1) ?? "",
                kind: HabitKind(rawValue: row.string(2) ?? "") ?? .boolean,
                targetValue: row.double(3) ?? 1,
                unit: row.string(4) ?? "",
                categoryID: row.uuid(5),
                scheduledWeekdays: self.decodeJSON([Int].self, from: row.string(6)) ?? [],
                sortOrder: row.int(7) ?? 0,
                isArchived: row.bool(8),
                createdAt: row.date(9) ?? Date(),
                updatedAt: row.date(10)
            )
        }
    }

    public func saveHabit(_ habit: Habit) throws {
        try database.run("""
            INSERT INTO habits (
                id, name, kind, target_value, unit, category_id,
                scheduled_weekdays_json, sort_order, is_archived,
                created_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                kind = excluded.kind,
                target_value = excluded.target_value,
                unit = excluded.unit,
                category_id = excluded.category_id,
                scheduled_weekdays_json = excluded.scheduled_weekdays_json,
                sort_order = excluded.sort_order,
                is_archived = excluded.is_archived,
                created_at = excluded.created_at,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(habit.id),
            .text(habit.name),
            .text(habit.kind.rawValue),
            .double(habit.targetValue),
            .text(habit.unit),
            .uuid(habit.categoryID),
            .text(encodeJSON(habit.scheduledWeekdays) ?? "[]"),
            .integer(Int64(habit.sortOrder)),
            .bool(habit.isArchived),
            .date(habit.createdAt),
            .date(habit.updatedAt)
        ])
    }

    public func deleteHabit(id: UUID) throws {
        try database.transaction {
            try database.run("DELETE FROM habits WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "habit", recordID: id)
        }
    }

    // MARK: - Habit Entries

    public func fetchHabitEntries() throws -> [HabitEntry] {
        try database.query("""
            SELECT id, habit_id, day_key, value, is_skipped, is_failed, notes, updated_at
            FROM habit_entries
            ORDER BY day_key DESC;
        """) { row in
            HabitEntry(
                id: row.uuid(0) ?? UUID(),
                habitID: row.uuid(1) ?? UUID(),
                dayKey: row.string(2) ?? "",
                value: row.double(3) ?? 0,
                isSkipped: row.bool(4),
                isFailed: row.bool(5),
                notes: row.string(6) ?? "",
                updatedAt: row.date(7) ?? Date()
            )
        }
    }

    public func saveHabitEntry(_ entry: HabitEntry) throws {
        try database.run("""
            INSERT INTO habit_entries (
                id, habit_id, day_key, value, is_skipped, is_failed, notes, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(habit_id, day_key) DO UPDATE SET
                value = excluded.value,
                is_skipped = excluded.is_skipped,
                is_failed = excluded.is_failed,
                notes = excluded.notes,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(entry.id),
            .uuid(entry.habitID),
            .text(entry.dayKey),
            .double(entry.value),
            .bool(entry.isSkipped),
            .bool(entry.isFailed),
            .text(entry.notes),
            .date(entry.updatedAt)
        ])
    }

    public func deleteHabitEntry(id: UUID) throws {
        try database.transaction {
            try database.run("DELETE FROM habit_entries WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "habit_entry", recordID: id)
        }
    }

    // MARK: - Shopping Items

    public func fetchShoppingItems() throws -> [ShoppingItem] {
        try database.query("""
            SELECT id, name, quantity, store_name, list_name, category_id,
                   purchased_at, created_at, updated_at
            FROM shopping_items
            ORDER BY COALESCE(purchased_at, 0) DESC, created_at ASC;
        """) { row in
            ShoppingItem(
                id: row.uuid(0) ?? UUID(),
                name: row.string(1) ?? "",
                quantity: row.string(2) ?? "",
                storeName: row.string(3) ?? "",
                listName: row.string(4) ?? "Shopping",
                categoryID: row.uuid(5),
                purchasedAt: row.date(6),
                createdAt: row.date(7) ?? Date(),
                updatedAt: row.date(8)
            )
        }
    }

    public func saveShoppingItem(_ item: ShoppingItem) throws {
        try database.run("""
            INSERT INTO shopping_items (
                id, name, quantity, store_name, list_name, category_id,
                purchased_at, created_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                quantity = excluded.quantity,
                store_name = excluded.store_name,
                list_name = excluded.list_name,
                category_id = excluded.category_id,
                purchased_at = excluded.purchased_at,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(item.id),
            .text(item.name),
            .text(item.quantity),
            .text(item.storeName),
            .text(item.listName),
            .uuid(item.categoryID),
            .date(item.purchasedAt),
            .date(item.createdAt),
            .date(item.updatedAt)
        ])
    }

    public func deleteShoppingItem(id: UUID) throws {
        try database.transaction {
            try database.run("DELETE FROM shopping_items WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "shopping_item", recordID: id)
        }
    }

    // MARK: - Wish List Items

    public func fetchWishListItems() throws -> [WishListItem] {
        try database.query("""
            SELECT id, name, url_string, price, notes, priority, category_id,
                   purchased_at, created_at, updated_at
            FROM wish_list_items
            ORDER BY COALESCE(purchased_at, 0) DESC, priority DESC, created_at DESC;
        """) { row in
            WishListItem(
                id: row.uuid(0) ?? UUID(),
                name: row.string(1) ?? "",
                urlString: row.string(2) ?? "",
                price: row.double(3),
                notes: row.string(4) ?? "",
                priority: TaskPriority(rawValue: row.int(5) ?? 0) ?? .none,
                categoryID: row.uuid(6),
                purchasedAt: row.date(7),
                createdAt: row.date(8) ?? Date(),
                updatedAt: row.date(9)
            )
        }
    }

    public func saveWishListItem(_ item: WishListItem) throws {
        let priceValue: SQLiteValue = item.price.map(SQLiteValue.real) ?? .null
        try database.run("""
            INSERT INTO wish_list_items (
                id, name, url_string, price, notes, priority, category_id,
                purchased_at, created_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                url_string = excluded.url_string,
                price = excluded.price,
                notes = excluded.notes,
                priority = excluded.priority,
                category_id = excluded.category_id,
                purchased_at = excluded.purchased_at,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(item.id),
            .text(item.name),
            .text(item.urlString),
            priceValue,
            .text(item.notes),
            .integer(Int64(item.priority.rawValue)),
            .uuid(item.categoryID),
            .date(item.purchasedAt),
            .date(item.createdAt),
            .date(item.updatedAt)
        ])
    }

    public func deleteWishListItem(id: UUID) throws {
        try database.transaction {
            try database.run("DELETE FROM wish_list_items WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "wish_list_item", recordID: id)
        }
    }

    // MARK: - Sync Tombstones

    public func fetchTombstones() throws -> [SyncTombstone] {
        try database.query("""
            SELECT entity_type, record_id, deleted_at
            FROM sync_tombstones
            ORDER BY deleted_at DESC;
        """) { row in
            SyncTombstone(
                entityType: row.string(0) ?? "",
                recordID: row.uuid(1) ?? UUID(),
                deletedAt: row.date(2) ?? Date()
            )
        }
    }

    private func recordTombstone(entityType: String, recordID: UUID, deletedAt: Date = Date()) throws {
        try database.run("""
            INSERT INTO sync_tombstones (entity_type, record_id, deleted_at)
            VALUES (?, ?, ?)
            ON CONFLICT(entity_type, record_id) DO UPDATE SET deleted_at = excluded.deleted_at;
        """, bindings: [
            .text(entityType),
            .uuid(recordID),
            .date(deletedAt)
        ])
    }

    public func clearTombstone(entityType: String, recordID: UUID) throws {
        try database.run(
            "DELETE FROM sync_tombstones WHERE entity_type = ? AND record_id = ?;",
            bindings: [.text(entityType), .uuid(recordID)]
        )
    }

    // MARK: - Birthdays

    public func fetchBirthdays() throws -> [Birthday] {
        let rows: [Birthday?] = try database.query("""
            SELECT id, name, month, day, birth_year, notes, created_at, updated_at
            FROM birthdays
            ORDER BY month ASC, day ASC, name COLLATE NOCASE ASC;
        """) { row -> Birthday? in
            guard let id = row.uuid(0),
                  let name = row.string(1),
                  let month = row.int(2),
                  let day = row.int(3) else {
                return nil
            }
            return Birthday(
                id: id,
                name: name,
                month: month,
                day: day,
                birthYear: row.int(4),
                notes: row.string(5) ?? "",
                createdAt: row.date(6) ?? Date(),
                updatedAt: row.date(7) ?? Date()
            )
        }
        return rows.compactMap { $0 }
    }

    public func saveBirthday(_ birthday: Birthday) throws {
        try database.run("""
            INSERT INTO birthdays (id, name, month, day, birth_year, notes, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                month = excluded.month,
                day = excluded.day,
                birth_year = excluded.birth_year,
                notes = excluded.notes,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(birthday.id),
            .text(birthday.name),
            .integer(Int64(birthday.month)),
            .integer(Int64(birthday.day)),
            birthday.birthYear.map { .integer(Int64($0)) } ?? .null,
            .text(birthday.notes),
            .date(birthday.createdAt),
            .date(birthday.updatedAt)
        ])
    }

    public func deleteBirthday(id: UUID) throws {
        try database.transaction {
            try database.run("DELETE FROM birthdays WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "birthday", recordID: id)
        }
    }

    // MARK: - Capture Items (Universal Inbox)

    public func fetchCaptureItems() throws -> [CaptureItem] {
        let rows: [CaptureItem?] = try database.query("""
            SELECT id, text, source, processed_at, processed_target, processed_record_id, created_at, updated_at
            FROM capture_items
            ORDER BY created_at DESC;
        """) { row -> CaptureItem? in
            guard let id = row.uuid(0),
                  let text = row.string(1) else {
                return nil
            }
            return CaptureItem(
                id: id,
                text: text,
                source: CaptureSource(rawValue: row.string(2) ?? "") ?? .text,
                processedAt: row.date(3),
                processedTarget: row.string(4),
                processedRecordID: row.uuid(5),
                createdAt: row.date(6) ?? Date(),
                updatedAt: row.date(7) ?? Date()
            )
        }
        return rows.compactMap { $0 }
    }

    public func saveCaptureItem(_ item: CaptureItem) throws {
        try database.run("""
            INSERT INTO capture_items (id, text, source, processed_at, processed_target, processed_record_id, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                text = excluded.text,
                source = excluded.source,
                processed_at = excluded.processed_at,
                processed_target = excluded.processed_target,
                processed_record_id = excluded.processed_record_id,
                updated_at = excluded.updated_at;
        """, bindings: [
            .uuid(item.id),
            .text(item.text),
            .text(item.source.rawValue),
            item.processedAt.map { .date($0) } ?? .null,
            item.processedTarget.map { .text($0) } ?? .null,
            item.processedRecordID.map { .uuid($0) } ?? .null,
            .date(item.createdAt),
            .date(item.updatedAt)
        ])
    }

    public func deleteCaptureItem(id: UUID) throws {
        try database.transaction {
            try database.run("DELETE FROM capture_items WHERE id = ?;", bindings: [.uuid(id)])
            try recordTombstone(entityType: "capture_item", recordID: id)
        }
    }

    // MARK: - Settings

    public func fetchSettings() throws -> AppSettings {
        let rows = try database.query("SELECT value_json FROM settings WHERE key = 'app_settings';") { row in
            row.string(0)
        }
        guard let raw = rows.first ?? nil,
              let decoded = decodeJSON(AppSettings.self, from: raw) else {
            return .default
        }
        return decoded
    }

    public func saveSettings(_ settings: AppSettings) throws {
        guard let encoded = encodeJSON(settings) else { return }
        try database.run("""
            INSERT INTO settings (key, value_json)
            VALUES ('app_settings', ?)
            ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json;
        """, bindings: [.text(encoded)])
    }

    // MARK: - JSON Helpers

    private func encodeJSON<T: Encodable>(_ value: T) -> String? {
        guard let data = try? encoder.encode(value) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func decodeJSON<T: Decodable>(_ type: T.Type, from string: String?) -> T? {
        guard let string, let data = string.data(using: .utf8) else { return nil }
        return try? decoder.decode(type, from: data)
    }
}
