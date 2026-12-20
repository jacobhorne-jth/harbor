import Foundation
import SQLite3

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public enum SQLiteValue: Sendable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)

    public static func uuid(_ value: UUID?) -> SQLiteValue {
        guard let value else { return .null }
        return .text(value.uuidString)
    }

    public static func date(_ value: Date?) -> SQLiteValue {
        guard let value else { return .null }
        return .real(value.timeIntervalSince1970)
    }

    public static func bool(_ value: Bool) -> SQLiteValue {
        .integer(value ? 1 : 0)
    }

    public static func int(_ value: Int?) -> SQLiteValue {
        guard let value else { return .null }
        return .integer(Int64(value))
    }

    public static func double(_ value: Double) -> SQLiteValue {
        .real(value)
    }
}

public enum DatabaseError: Error, LocalizedError, Sendable {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case executionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg),
             .prepareFailed(let msg),
             .stepFailed(let msg),
             .executionFailed(let msg):
            return msg
        }
    }
}

public final class SQLiteRow {
    private let statement: OpaquePointer

    fileprivate init(statement: OpaquePointer) {
        self.statement = statement
    }

    public func isNull(_ index: Int32) -> Bool {
        sqlite3_column_type(statement, index) == SQLITE_NULL
    }

    public func string(_ index: Int32) -> String? {
        guard !isNull(index), let cString = sqlite3_column_text(statement, index) else {
            return nil
        }
        return String(cString: cString)
    }

    public func uuid(_ index: Int32) -> UUID? {
        string(index).flatMap(UUID.init(uuidString:))
    }

    public func int(_ index: Int32) -> Int? {
        guard !isNull(index) else { return nil }
        return Int(sqlite3_column_int64(statement, index))
    }

    public func bool(_ index: Int32) -> Bool {
        (int(index) ?? 0) != 0
    }

    public func double(_ index: Int32) -> Double? {
        guard !isNull(index) else { return nil }
        return sqlite3_column_double(statement, index)
    }

    public func date(_ index: Int32) -> Date? {
        double(index).map(Date.init(timeIntervalSince1970:))
    }
}

public final class SQLiteDatabase {
    private var handle: OpaquePointer?

    public let path: String

    public init(path: String) throws {
        self.path = path
        if path != ":memory:" {
            let url = URL(fileURLWithPath: path)
            let dir = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        var db: OpaquePointer?
        let status = sqlite3_open_v2(
            path,
            &db,
            SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX,
            nil
        )
        guard status == SQLITE_OK, let db else {
            let message = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unable to open database"
            if let db { sqlite3_close(db) }
            throw DatabaseError.openFailed(message)
        }
        self.handle = db

        if path != ":memory:" {
            try execute("PRAGMA journal_mode = WAL;")
        }
        try execute("PRAGMA foreign_keys = ON;")
        try execute("PRAGMA busy_timeout = 5000;")
    }

    deinit {
        if let handle {
            sqlite3_close(handle)
        }
    }

    public func execute(_ sql: String) throws {
        guard let handle else { throw DatabaseError.executionFailed("Database closed") }
        var errorMessage: UnsafeMutablePointer<CChar>?
        let status = sqlite3_exec(handle, sql, nil, nil, &errorMessage)
        if status != SQLITE_OK {
            let msg = errorMessage.map { String(cString: $0) } ?? String(cString: sqlite3_errmsg(handle))
            sqlite3_free(errorMessage)
            throw DatabaseError.executionFailed(msg)
        }
    }

    public func run(_ sql: String, bindings: [SQLiteValue] = []) throws {
        let statement = try prepare(sql, bindings: bindings)
        defer { sqlite3_finalize(statement) }
        let status = sqlite3_step(statement)
        if status != SQLITE_DONE && status != SQLITE_ROW {
            throw DatabaseError.stepFailed(lastErrorMessage())
        }
    }

    public func query<T>(_ sql: String, bindings: [SQLiteValue] = [], map: (SQLiteRow) throws -> T) throws -> [T] {
        let statement = try prepare(sql, bindings: bindings)
        defer { sqlite3_finalize(statement) }
        var results: [T] = []
        let row = SQLiteRow(statement: statement)
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_ROW {
                results.append(try map(row))
            } else if status == SQLITE_DONE {
                break
            } else {
                throw DatabaseError.stepFailed(lastErrorMessage())
            }
        }
        return results
    }

    public func transaction<T>(_ body: () throws -> T) throws -> T {
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let value = try body()
            try execute("COMMIT;")
            return value
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    private func prepare(_ sql: String, bindings: [SQLiteValue]) throws -> OpaquePointer {
        guard let handle else { throw DatabaseError.prepareFailed("Database closed") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw DatabaseError.prepareFailed("\(lastErrorMessage()) [SQL: \(sql)]")
        }

        for (index, value) in bindings.enumerated() {
            let col = Int32(index + 1)
            let status: Int32
            switch value {
            case .null:
                status = sqlite3_bind_null(statement, col)
            case .integer(let v):
                status = sqlite3_bind_int64(statement, col, v)
            case .real(let v):
                status = sqlite3_bind_double(statement, col, v)
            case .text(let v):
                status = sqlite3_bind_text(statement, col, v, -1, sqliteTransient)
            }
            if status != SQLITE_OK {
                sqlite3_finalize(statement)
                throw DatabaseError.prepareFailed("Bind failed at index \(col): \(lastErrorMessage())")
            }
        }
        return statement
    }

    private func lastErrorMessage() -> String {
        guard let handle else { return "Database closed" }
        return String(cString: sqlite3_errmsg(handle))
    }
}
