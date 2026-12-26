import Foundation

/// One owner per file. Local changes and the outbox are committed in a single write.
public actor Notebook {
    private struct State: Codable {
        var notes: [UUID: TrailNote] = [:]
        var pending: [UUID] = []

        func validate() throws {
            let unique = Set(pending)
            guard unique.count == pending.count, unique.isSubset(of: notes.keys) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            for (key, note) in notes {
                guard key == note.id else { throw CocoaError(.fileReadCorruptFile) }
                try note.validate()
            }
        }
    }

    private let file: URL
    private let cloud: any NoteCloud
    private var state: State

    // Only sync passes wait their turn. Reads and offline writes stay available
    // while a pass is suspended in the transport.
    private var syncing = false
    private var waiters: [(id: UUID, continuation: CheckedContinuation<Void, any Error>)] = []

    public init(file: URL, cloud: any NoteCloud) throws {
        self.file = file
        self.cloud = cloud
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        do {
            let data = try Data(contentsOf: file)
            let restored = try JSONDecoder().decode(State.self, from: data)
            try restored.validate()
            state = restored
        } catch CocoaError.fileReadNoSuchFile {
            state = State()
        }
    }

    @discardableResult
    public func add(_ text: String) throws -> TrailNote {
        let note = TrailNote(
            id: UUID(), text: text.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: Date()
        )
        try note.validate()
        var next = state
        next.notes[note.id] = note
        next.pending.append(note.id)
        try commit(next)
        return note
    }

    public func snapshot() -> NotebookSnapshot {
        let sorted = state.notes.values.sorted {
            if $0.createdAt == $1.createdAt { return $0.id.uuidString < $1.id.uuidString }
            return $0.createdAt > $1.createdAt
        }
        return NotebookSnapshot(notes: sorted, pendingIDs: Set(state.pending))
    }

    /// Push a bounded FIFO batch, then pull all remote records. A subsequent pass
    /// handles any local notes added while this pass was in flight.
    public func sync() async throws {
        try await acquireTurn()
        defer { releaseTurn() }
        try Task.checkCancellation()

        let batch = state.pending
        for id in batch {
            guard let note = state.notes[id] else { throw CocoaError(.fileReadCorruptFile) }
            try Task.checkCancellation()
            try await cloud.put(note)
            try Task.checkCancellation()
            // Re-read current state after every suspension: add() may have run.
            var next = state
            next.pending.removeAll { $0 == id }
            try commit(next)
        }

        let remote = try await cloud.fetch()
        try Task.checkCancellation()
        var next = state
        for note in remote {
            try note.validate()
            if let current = next.notes[note.id], current != note {
                throw SyncError.conflictingNote
            }
            next.notes[note.id] = note
        }
        // A conflicting pull never partially replaces the local notebook.
        if next.notes.count != state.notes.count { try commit(next) }
    }

    private func commit(_ next: State) throws {
        try JSONEncoder().encode(next).write(to: file, options: .atomic)
        state = next
    }

    private func acquireTurn() async throws {
        try Task.checkCancellation()
        guard syncing else {
            syncing = true
            return
        }
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                waiters.append((id, continuation))
            }
        } onCancel: {
            Task { await self.cancelWaiter(id) }
        }
    }

    private func cancelWaiter(_ id: UUID) {
        guard let index = waiters.firstIndex(where: { $0.id == id }) else { return }
        waiters.remove(at: index).continuation.resume(throwing: CancellationError())
    }

    private func releaseTurn() {
        if waiters.isEmpty {
            syncing = false
        } else {
            waiters.removeFirst().continuation.resume()
        }
    }
}
