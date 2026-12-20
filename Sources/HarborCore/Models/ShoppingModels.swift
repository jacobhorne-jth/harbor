import Foundation

public struct ShoppingItem: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public var name: String
    public var quantity: String
    public var storeName: String
    public var listName: String
    public var categoryID: UUID?
    public var purchasedAt: Date?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        quantity: String = "",
        storeName: String = "",
        listName: String = "Shopping",
        categoryID: UUID? = nil,
        purchasedAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.storeName = storeName
        self.listName = listName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Shopping" : listName
        self.categoryID = categoryID
        self.purchasedAt = purchasedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }

    public var isPurchased: Bool { purchasedAt != nil }
}

public struct WishListItem: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public var name: String
    public var urlString: String
    public var price: Double?
    public var notes: String
    public var priority: TaskPriority
    public var categoryID: UUID?
    public var purchasedAt: Date?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        urlString: String = "",
        price: Double? = nil,
        notes: String = "",
        priority: TaskPriority = .none,
        categoryID: UUID? = nil,
        purchasedAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.urlString = urlString
        self.price = price
        self.notes = notes
        self.priority = priority
        self.categoryID = categoryID
        self.purchasedAt = purchasedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }

    public var isPurchased: Bool { purchasedAt != nil }

    public var validURL: URL? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return URL(string: trimmed)
        }
        return URL(string: "https://\(trimmed)")
    }
}
