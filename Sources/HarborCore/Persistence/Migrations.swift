import Foundation

public struct SchemaMigration: Sendable {
    public let version: Int
    public let name: String
    public let statements: [String]
}

public enum DatabaseMigrations {
    public static let currentVersion = 6

    public static let all: [SchemaMigration] = [
        SchemaMigration(
            version: 1,
            name: "initial_schema",
            statements: [
                """
                CREATE TABLE IF NOT EXISTS categories (
                    id TEXT PRIMARY KEY NOT NULL,
                    name TEXT NOT NULL,
                    color_hex TEXT NOT NULL,
                    sort_order INTEGER NOT NULL DEFAULT 0,
                    is_archived INTEGER NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL
                );
                """,
                """
                CREATE TABLE IF NOT EXISTS labels (
                    id TEXT PRIMARY KEY NOT NULL,
                    name TEXT NOT NULL,
                    color_hex TEXT NOT NULL,
                    created_at REAL NOT NULL
                );
                """,
                """
                CREATE TABLE IF NOT EXISTS tasks (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    notes TEXT NOT NULL DEFAULT '',
                    list_type TEXT NOT NULL DEFAULT 'have_to_do',
                    category_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
                    label_ids_json TEXT NOT NULL DEFAULT '[]',
                    scheduled_date REAL,
                    scheduled_has_time INTEGER NOT NULL DEFAULT 0,
                    due_date REAL,
                    due_has_time INTEGER NOT NULL DEFAULT 0,
                    recurrence_json TEXT,
                    priority INTEGER NOT NULL DEFAULT 0,
                    subtasks_json TEXT NOT NULL DEFAULT '[]',
                    sort_order INTEGER NOT NULL DEFAULT 0,
                    completed_at REAL,
                    deleted_at REAL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_tasks_category ON tasks(category_id);
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_tasks_status ON tasks(deleted_at, completed_at, list_type);
                """,
                """
                CREATE TABLE IF NOT EXISTS task_completion_records (
                    id TEXT PRIMARY KEY NOT NULL,
                    task_id TEXT NOT NULL,
                    task_title TEXT NOT NULL,
                    category_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
                    completed_at REAL NOT NULL
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_completion_task ON task_completion_records(task_id);
                """,
                """
                CREATE TABLE IF NOT EXISTS calendar_events (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    notes TEXT NOT NULL DEFAULT '',
                    location TEXT NOT NULL DEFAULT '',
                    start_at REAL NOT NULL,
                    end_at REAL NOT NULL,
                    is_all_day INTEGER NOT NULL DEFAULT 0,
                    category_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
                    label_ids_json TEXT NOT NULL DEFAULT '[]',
                    recurrence_json TEXT,
                    reminder_minutes INTEGER,
                    linked_task_id TEXT REFERENCES tasks(id) ON DELETE SET NULL,
                    external_source TEXT,
                    external_id TEXT,
                    external_updated_at REAL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_events_range ON calendar_events(start_at, end_at);
                """,
                """
                CREATE TABLE IF NOT EXISTS time_blocks (
                    id TEXT PRIMARY KEY NOT NULL,
                    activity_name TEXT NOT NULL DEFAULT '',
                    notes TEXT NOT NULL DEFAULT '',
                    category_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
                    label_ids_json TEXT NOT NULL DEFAULT '[]',
                    started_at REAL NOT NULL,
                    ended_at REAL,
                    adjusted_duration_seconds INTEGER,
                    linked_task_id TEXT REFERENCES tasks(id) ON DELETE SET NULL,
                    linked_event_id TEXT REFERENCES calendar_events(id) ON DELETE SET NULL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_time_blocks_started ON time_blocks(started_at DESC);
                """,
                """
                CREATE TABLE IF NOT EXISTS settings (
                    key TEXT PRIMARY KEY NOT NULL,
                    value_json TEXT NOT NULL
                );
                """
            ]
        ),
        SchemaMigration(
            version: 2,
            name: "sync_metadata_and_tombstones",
            statements: [
                """
                ALTER TABLE categories ADD COLUMN updated_at REAL NOT NULL DEFAULT 0;
                """,
                """
                UPDATE categories SET updated_at = created_at WHERE updated_at = 0;
                """,
                """
                ALTER TABLE labels ADD COLUMN updated_at REAL NOT NULL DEFAULT 0;
                """,
                """
                UPDATE labels SET updated_at = created_at WHERE updated_at = 0;
                """,
                """
                CREATE TABLE IF NOT EXISTS sync_tombstones (
                    entity_type TEXT NOT NULL,
                    record_id TEXT NOT NULL,
                    deleted_at REAL NOT NULL,
                    PRIMARY KEY (entity_type, record_id)
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_sync_tombstones_deleted_at ON sync_tombstones(deleted_at);
                """
            ]
        ),
        SchemaMigration(
            version: 3,
            name: "habits_and_entries",
            statements: [
                """
                CREATE TABLE IF NOT EXISTS habits (
                    id TEXT PRIMARY KEY NOT NULL,
                    name TEXT NOT NULL,
                    kind TEXT NOT NULL DEFAULT 'boolean',
                    target_value REAL NOT NULL DEFAULT 1,
                    unit TEXT NOT NULL DEFAULT '',
                    category_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
                    scheduled_weekdays_json TEXT NOT NULL DEFAULT '[]',
                    sort_order INTEGER NOT NULL DEFAULT 0,
                    is_archived INTEGER NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_habits_category ON habits(category_id);
                """,
                """
                CREATE TABLE IF NOT EXISTS habit_entries (
                    id TEXT PRIMARY KEY NOT NULL,
                    habit_id TEXT NOT NULL REFERENCES habits(id) ON DELETE CASCADE,
                    day_key TEXT NOT NULL,
                    value REAL NOT NULL DEFAULT 0,
                    is_skipped INTEGER NOT NULL DEFAULT 0,
                    is_failed INTEGER NOT NULL DEFAULT 0,
                    notes TEXT NOT NULL DEFAULT '',
                    updated_at REAL NOT NULL,
                    UNIQUE(habit_id, day_key)
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_habit_entries_habit_day ON habit_entries(habit_id, day_key);
                """
            ]
        ),
        SchemaMigration(
            version: 4,
            name: "shopping_and_wish_list",
            statements: [
                """
                CREATE TABLE IF NOT EXISTS shopping_items (
                    id TEXT PRIMARY KEY NOT NULL,
                    name TEXT NOT NULL,
                    quantity TEXT NOT NULL DEFAULT '',
                    store_name TEXT NOT NULL DEFAULT '',
                    list_name TEXT NOT NULL DEFAULT 'Shopping',
                    category_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
                    purchased_at REAL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_shopping_items_status ON shopping_items(purchased_at, list_name);
                """,
                """
                CREATE TABLE IF NOT EXISTS wish_list_items (
                    id TEXT PRIMARY KEY NOT NULL,
                    name TEXT NOT NULL,
                    url_string TEXT NOT NULL DEFAULT '',
                    price REAL,
                    notes TEXT NOT NULL DEFAULT '',
                    priority INTEGER NOT NULL DEFAULT 0,
                    category_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
                    purchased_at REAL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_wish_list_items_status ON wish_list_items(purchased_at, priority);
                """
            ]
        ),
        SchemaMigration(
            version: 5,
            name: "birthdays",
            statements: [
                """
                CREATE TABLE IF NOT EXISTS birthdays (
                    id TEXT PRIMARY KEY NOT NULL,
                    name TEXT NOT NULL,
                    month INTEGER NOT NULL,
                    day INTEGER NOT NULL,
                    birth_year INTEGER,
                    notes TEXT NOT NULL DEFAULT '',
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_birthdays_month_day ON birthdays(month, day);
                """
            ]
        ),
        SchemaMigration(
            version: 6,
            name: "capture_items",
            statements: [
                """
                CREATE TABLE IF NOT EXISTS capture_items (
                    id TEXT PRIMARY KEY NOT NULL,
                    text TEXT NOT NULL,
                    source TEXT NOT NULL DEFAULT 'text',
                    processed_at REAL,
                    processed_target TEXT,
                    processed_record_id TEXT,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );
                """,
                """
                CREATE INDEX IF NOT EXISTS idx_capture_items_status ON capture_items(processed_at, created_at DESC);
                """
            ]
        )
    ]

    public static func apply(to database: SQLiteDatabase) throws {
        try database.execute("""
            CREATE TABLE IF NOT EXISTS schema_migrations (
                version INTEGER PRIMARY KEY NOT NULL,
                name TEXT NOT NULL,
                applied_at REAL NOT NULL
            );
        """)

        let appliedVersions = Set(
            try database.query("SELECT version FROM schema_migrations;") { row in
                row.int(0) ?? 0
            }
        )

        for migration in all.sorted(by: { $0.version < $1.version }) {
            guard !appliedVersions.contains(migration.version) else { continue }
            try database.transaction {
                for sql in migration.statements {
                    try database.execute(sql)
                }
                try database.run(
                    "INSERT INTO schema_migrations (version, name, applied_at) VALUES (?, ?, ?);",
                    bindings: [
                        .integer(Int64(migration.version)),
                        .text(migration.name),
                        .date(Date())
                    ]
                )
            }
        }
    }

    public static func appliedVersion(in database: SQLiteDatabase) throws -> Int {
        let versions = try database.query("SELECT COALESCE(MAX(version), 0) FROM schema_migrations;") { row in
            row.int(0) ?? 0
        }
        return versions.first ?? 0
    }
}
