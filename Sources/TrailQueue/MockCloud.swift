import Foundation

/// A deterministic, in-memory service shared by any number of local notebooks.
public actor MockCloud: NoteCloud {
    private var records: [UUID: TrailNote] = [:]
    private var loseReply = false

    public init() {}

    public func dropNextReply() { loseReply = true }

    public func put(_ note: TrailNote) async throws {
        try Task.checkCancellation()
        try note.validate()
        if let existing = records[note.id], existing != note {
            throw SyncError.conflictingNote
        }
        records[note.id] = note
        // Deliberately fail AFTER the server accepts the record.
        if loseReply {
            loseReply = false
            throw SyncError.lostReply
        }
    }

    public func fetch() async throws -> [TrailNote] {
        try Task.checkCancellation()
        return Array(records.values)
    }

    public func noteCount() -> Int { records.count }
}
