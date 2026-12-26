import Foundation

/// Immutable records make retries safe: an ID always refers to the same payload.
public struct TrailNote: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let createdAt: Date

    public init(id: UUID, text: String, createdAt: Date) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
    }

    func validate() throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SyncError.emptyNote
        }
        guard text.count <= 240 else { throw SyncError.noteTooLong }
    }
}

public enum SyncError: Error, Equatable, Sendable {
    case lostReply
    case emptyNote
    case noteTooLong
    case conflictingNote
}

public struct NotebookSnapshot: Sendable {
    public let notes: [TrailNote]
    public let pendingIDs: Set<UUID>
}

public protocol NoteCloud: Sendable {
    /// A repeated ID with the same payload must succeed without inserting a duplicate.
    func put(_ note: TrailNote) async throws
    func fetch() async throws -> [TrailNote]
}
