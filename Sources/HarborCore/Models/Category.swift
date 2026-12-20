import Foundation

public struct HarborCategory: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var name: String
    public var colorHex: String
    public var sortOrder: Int
    public var isArchived: Bool
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#3B82F6",
        sortOrder: Int = 0,
        isArchived: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.colorHex = HexColorParser.normalize(colorHex)
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.createdAt = createdAt
    }
}

public struct HarborLabel: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var name: String
    public var colorHex: String
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#64748B",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.colorHex = HexColorParser.normalize(colorHex)
        self.createdAt = createdAt
    }
}
