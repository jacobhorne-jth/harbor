import Foundation

public struct HarborCategory: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var name: String
    public var colorHex: String
    public var sortOrder: Int
    public var isArchived: Bool
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#3B82F6",
        sortOrder: Int = 0,
        isArchived: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.colorHex = HexColorParser.normalize(colorHex)
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}

public struct HarborLabel: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var name: String
    public var colorHex: String
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#64748B",
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.colorHex = HexColorParser.normalize(colorHex)
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}

public struct SyncTombstone: Identifiable, Codable, Sendable, Equatable, Hashable {
    public var id: String { "\(entityType):\(recordID.uuidString)" }
    public let entityType: String
    public let recordID: UUID
    public let deletedAt: Date

    public init(entityType: String, recordID: UUID, deletedAt: Date = Date()) {
        self.entityType = entityType
        self.recordID = recordID
        self.deletedAt = deletedAt
    }
}
