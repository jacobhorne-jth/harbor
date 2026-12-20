import Foundation

public enum CalendarSyncStatus: Sendable, Equatable {
    case notConfigured
    case disconnected
    case connected(accountEmail: String)
    case error(String)

    public var label: String {
        switch self {
        case .notConfigured: return "Not configured"
        case .disconnected: return "Disconnected"
        case .connected(let email): return email
        case .error(let message): return message
        }
    }
}

public enum CalendarSyncError: Error, LocalizedError, Sendable {
    case notConfigured(String)

    public var errorDescription: String? {
        switch self {
        case .notConfigured(let message):
            return message
        }
    }
}

public protocol CalendarSyncProvider: Sendable {
    var providerID: String { get }
    var displayName: String { get }
    func status() async -> CalendarSyncStatus
    func fetchChanges(since: Date?) async throws -> [CalendarEvent]
    func pushEvent(_ event: CalendarEvent) async throws -> String
    func deleteEvent(externalID: String) async throws
}

public struct GoogleCalendarSyncProvider: CalendarSyncProvider {
    public let providerID = "google_calendar"
    public let displayName = "Google Calendar"

    public init() {}

    public func status() async -> CalendarSyncStatus {
        .notConfigured
    }

    public func fetchChanges(since: Date?) async throws -> [CalendarEvent] {
        throw CalendarSyncError.notConfigured(
            "Google Calendar OAuth credentials are not configured."
        )
    }

    public func pushEvent(_ event: CalendarEvent) async throws -> String {
        throw CalendarSyncError.notConfigured(
            "Google Calendar OAuth credentials are not configured."
        )
    }

    public func deleteEvent(externalID: String) async throws {
        throw CalendarSyncError.notConfigured(
            "Google Calendar OAuth credentials are not configured."
        )
    }
}
