import Foundation

public enum TaskListType: String, Codable, CaseIterable, Sendable, Identifiable {
    case haveToDo = "have_to_do"
    case wantToDo = "want_to_do"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .haveToDo: return "Have to Do"
        case .wantToDo: return "Want to Do"
        }
    }
}

public enum TaskPriority: Int, Codable, CaseIterable, Sendable, Comparable, Identifiable {
    case none = 0
    case low = 1
    case medium = 2
    case high = 3

    public var id: Int { rawValue }

    public static func < (lhs: TaskPriority, rhs: TaskPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var displayName: String {
        switch self {
        case .none: return "None"
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }
}

public struct TaskSubtask: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var title: String
    public var isCompleted: Bool

    public init(id: UUID = UUID(), title: String, isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
    }
}

public struct TaskItem: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var title: String
    public var notes: String
    public var listType: TaskListType
    public var categoryID: UUID?
    public var labelIDs: [UUID]
    /// Planned date to work on this task.
    public var scheduledDate: Date?
    public var scheduledHasTime: Bool
    /// Hard deadline for completing this task.
    public var dueDate: Date?
    public var dueHasTime: Bool
    public var recurrence: RecurrenceRule?
    public var priority: TaskPriority
    public var subtasks: [TaskSubtask]
    public var sortOrder: Int
    public var completedAt: Date?
    public var deletedAt: Date?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        listType: TaskListType = .haveToDo,
        categoryID: UUID? = nil,
        labelIDs: [UUID] = [],
        scheduledDate: Date? = nil,
        scheduledHasTime: Bool = false,
        dueDate: Date? = nil,
        dueHasTime: Bool = false,
        recurrence: RecurrenceRule? = nil,
        priority: TaskPriority = .none,
        subtasks: [TaskSubtask] = [],
        sortOrder: Int = 0,
        completedAt: Date? = nil,
        deletedAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.listType = listType
        self.categoryID = categoryID
        self.labelIDs = labelIDs
        self.scheduledDate = scheduledDate
        self.scheduledHasTime = scheduledHasTime
        self.dueDate = dueDate
        self.dueHasTime = dueHasTime
        self.recurrence = recurrence
        self.priority = priority
        self.subtasks = subtasks
        self.sortOrder = sortOrder
        self.completedAt = completedAt
        self.deletedAt = deletedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var isCompleted: Bool { completedAt != nil }
    public var isTrashed: Bool { deletedAt != nil }
    public var isActive: Bool { completedAt == nil && deletedAt == nil }
    public var isInbox: Bool {
        isActive && categoryID == nil && scheduledDate == nil && dueDate == nil
    }
}

public struct TaskCompletionRecord: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public let taskID: UUID
    public var taskTitle: String
    public var categoryID: UUID?
    public let completedAt: Date

    public init(
        id: UUID = UUID(),
        taskID: UUID,
        taskTitle: String,
        categoryID: UUID?,
        completedAt: Date = Date()
    ) {
        self.id = id
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.categoryID = categoryID
        self.completedAt = completedAt
    }
}
