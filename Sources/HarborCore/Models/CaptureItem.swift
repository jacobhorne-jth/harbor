import Foundation

public enum CaptureSource: String, Codable, Sendable, CaseIterable {
    case text
    case voice
}

/// Zero-friction unstructured capture item waiting in the Inbox until parsed into a task,
/// event, list item, or archive.
public struct CaptureItem: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var text: String
    public var source: CaptureSource
    public var processedAt: Date?
    /// Short destination key: "task", "event", "shopping", "wishlist", or "archived".
    public var processedTarget: String?
    /// Stable UUID of the record created when promoting this capture, if any.
    public var processedRecordID: UUID?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        text: String,
        source: CaptureSource = .text,
        processedAt: Date? = nil,
        processedTarget: String? = nil,
        processedRecordID: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.text = text
        self.source = source
        self.processedAt = processedAt
        self.processedTarget = processedTarget
        self.processedRecordID = processedRecordID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var isProcessed: Bool { processedAt != nil }

    public var targetDisplayName: String? {
        switch processedTarget {
        case "task": return "Task"
        case "event": return "Event"
        case "shopping": return "Shopping"
        case "wishlist": return "Wish List"
        case "archived": return "Archived"
        default: return nil
        }
    }
}
