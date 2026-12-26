import Foundation
import Testing
import TrailQueue

/// A one-shot barrier lets a test drive the exact interleaving, even on slow machines.
private actor PausingCloud: NoteCloud {
    enum Barrier: CaseIterable, Sendable { case afterCommit, beforeReturningSnapshot }
    enum ProbeError: Error { case syncEndedBeforeBarrier }

    private var barrier: Barrier?
    private var reached: CheckedContinuation<Void, Error>?
    private var reply: CheckedContinuation<Void, Never>?
    private var records: [UUID: TrailNote] = [:]
    private(set) var attempts: [UUID] = []

    func put(_ note: TrailNote) async {
        attempts.append(note.id)
        records[note.id] = note
        await pauseIfNeeded(.afterCommit)
    }

    func fetch() async -> [TrailNote] {
        let snapshot = Array(records.values)
        await pauseIfNeeded(.beforeReturningSnapshot)
        return snapshot
    }

    /// Return only once the request is in flight. If sync exits early, fail instead of hanging.
    func suspendSync(_ notebook: Notebook, at point: Barrier) async throws -> Task<Void, Error> {
        barrier = point
        let task = Task {
            defer {
                reached?.resume(throwing: ProbeError.syncEndedBeforeBarrier)
                reached = nil
            }
            try await notebook.sync()
        }
        try await withCheckedThrowingContinuation { reached = $0 }
        return task
    }

    func release() {
        reply?.resume()
        reply = nil
    }

    private func pauseIfNeeded(_ point: Barrier) async {
        guard barrier == point else { return }
        barrier = nil
        await withCheckedContinuation {
            reply = $0
            reached?.resume()
            reached = nil
        }
    }
}

@Suite("Concurrent notebook operations")
struct ConcurrencyTests {
    private let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private let cloud = PausingCloud()

    @Test("A local write survives a suspended request", arguments: PausingCloud.Barrier.allCases)
    private func addDuringSync(_ point: PausingCloud.Barrier) async throws {
        defer { try? FileManager.default.removeItem(at: file) }
        let book = try Notebook(file: file, cloud: cloud)
        let first = try await book.add("Rocky crossing")
        let sync = try await cloud.suspendSync(book, at: point)
        let second = await Task { try await book.add("Pines ahead") }.result
        await cloud.release()
        try await sync.value

        let added = try second.get()
        let local = await book.snapshot()
        #expect(Set(local.notes.map(\.id)) == [first.id, added.id])
        #expect(local.pendingIDs == [added.id])
        try await book.sync()
        #expect(await cloud.attempts == [first.id, added.id])
    }

    @Test("Cancellation after remote commit preserves the pending ID for retry")
    func cancelAfterCommit() async throws {
        defer { try? FileManager.default.removeItem(at: file) }
        let book = try Notebook(file: file, cloud: cloud)
        let note = try await book.add("Fog on the ridge")
        let sync = try await cloud.suspendSync(book, at: .afterCommit)
        sync.cancel()
        await cloud.release()
        await #expect(throws: CancellationError.self) { try await sync.value }
        #expect(await book.snapshot().pendingIDs == [note.id])

        try await book.sync()
        let remote = await cloud.fetch()
        #expect(await cloud.attempts == [note.id, note.id])
        #expect(remote == [note])
        #expect(await book.snapshot().pendingIDs.isEmpty)
    }

    @Test("Concurrent adds survive reopening the notebook")
    func concurrentAdds() async throws {
        defer { try? FileManager.default.removeItem(at: file) }
        let book = try Notebook(file: file, cloud: cloud)
        let inputs = (1...24).map { "Marker \($0)" }
        try await withThrowingTaskGroup(of: Void.self) { group in
            for text in inputs {
                group.addTask { _ = try await book.add(text) }
            }
            try await group.waitForAll()
        }

        let reopened = try Notebook(file: file, cloud: cloud)
        let local = await reopened.snapshot()
        #expect(local.notes.count == inputs.count)
        #expect(Set(local.notes.map(\.text)) == Set(inputs))
        #expect(local.pendingIDs == Set(local.notes.map(\.id)))
    }

    @Test("Overlapping sync requests send each pending note once")
    func overlappingSyncs() async throws {
        defer { try? FileManager.default.removeItem(at: file) }
        let book = try Notebook(file: file, cloud: cloud)
        let a = try await book.add("River bend")
        let b = try await book.add("Wooden bridge")
        let first = try await cloud.suspendSync(book, at: .afterCommit)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<8 {
                group.addTask { try await book.sync() }
            }
            await cloud.release()
            try await first.value
            try await group.waitForAll()
        }

        let attempts = await cloud.attempts
        #expect(attempts.count == 2)
        #expect(Set(attempts) == [a.id, b.id])
        #expect(await book.snapshot().pendingIDs.isEmpty)
    }

    @Test("A conflicting pull cannot replace an existing note")
    func conflictingPull() async throws {
        defer { try? FileManager.default.removeItem(at: file) }
        let book = try Notebook(file: file, cloud: cloud)
        let note = try await book.add("North fork")
        try await book.sync()
        await cloud.put(TrailNote(id: note.id, text: "South fork", createdAt: note.createdAt))

        await #expect(throws: SyncError.conflictingNote) { try await book.sync() }
        let reopened = try Notebook(file: file, cloud: cloud)
        #expect(await book.snapshot().notes == [note])
        #expect(await reopened.snapshot().notes == [note])
    }
}
