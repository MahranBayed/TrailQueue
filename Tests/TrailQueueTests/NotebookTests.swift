import Foundation
import Testing
import TrailQueue

@Suite("Offline storage and recovery")
struct NotebookTests {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var file: URL { folder.appendingPathComponent("notes.json") }
    private let cloud = MockCloud()

    @Test("A lost reply survives reopening and retries without a duplicate")
    func lostReply() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let first: TrailNote
        let second: TrailNote
        do {
            let book = try Notebook(file: file, cloud: cloud)
            first = try await book.add("Spring by the oak")
            second = try await book.add("Fallen tree")
            await cloud.dropNextReply()
            await #expect(throws: SyncError.lostReply) { try await book.sync() }
            #expect(try await cloud.fetch() == [first])
        }

        let reopened = try Notebook(file: file, cloud: cloud)
        #expect(await reopened.snapshot().pendingIDs == [first.id, second.id])
        try await reopened.sync()
        try await reopened.sync()
        #expect(await cloud.noteCount() == 2)
        let restored = try Notebook(file: file, cloud: cloud)
        let snapshot = await restored.snapshot()
        #expect(snapshot.pendingIDs.isEmpty)
        #expect(Set(snapshot.notes.map(\.id)) == [first.id, second.id])
        #expect(Set(try await cloud.fetch().map(\.id)) == [first.id, second.id])
    }

    @Test("Identical observations on two offline devices are independent records")
    func twoDevices() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let a = try Notebook(file: file, cloud: cloud)
        let b = try Notebook(file: folder.appendingPathComponent("other.json"), cloud: cloud)
        let north = try await a.add("Rain")
        let south = try await b.add("Rain")
        #expect(north.id != south.id)
        try await b.sync()
        try await a.sync()
        try await b.sync()
        let remote = await cloud.noteCount()
        #expect(remote == 2)
        for book in [a, b] {
            let local = await book.snapshot()
            #expect(local.pendingIDs.isEmpty)
            #expect(Set(local.notes.map(\.id)) == [north.id, south.id])
        }
    }

    @Test("The server rejects a reused ID with a different payload")
    func collision() async throws {
        let one = TrailNote(id: UUID(), text: "North", createdAt: Date())
        let two = TrailNote(id: one.id, text: "East", createdAt: one.createdAt)
        try await cloud.put(one)
        await #expect(throws: SyncError.conflictingNote) { try await cloud.put(two) }
        #expect(try await cloud.fetch() == [one])
    }

    @Test("Validation runs before committing an observation")
    func validation() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let book = try Notebook(file: file, cloud: cloud)
        await #expect(throws: SyncError.emptyNote) { try await book.add("  \n ") }
        let limit = String(repeating: "ن", count: 240)
        await #expect(throws: SyncError.noteTooLong) { try await book.add(limit + "!") }
        let note = try await book.add("  " + limit + "\n")
        let local = await book.snapshot()
        #expect(note.text == limit)
        #expect(local.notes == [note])
        #expect(local.pendingIDs == [note.id])
    }

    @Test("A failed write leaves both notes and pending IDs unchanged")
    func failedWrite() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let book = try Notebook(file: file, cloud: cloud)
        // Make the destination a directory so atomic replacement cannot succeed.
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        await #expect(throws: CocoaError.self) { try await book.add("Wet rocks") }
        let local = await book.snapshot()
        #expect(local.notes.isEmpty)
        #expect(local.pendingIDs.isEmpty)
    }

    @Test("Corrupt snapshots and orphaned IDs are left intact for recovery")
    func invalidFile() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let orphaned = #"{"notes":[],"pending":["00000000-0000-0000-0000-000000000001"]}"#
        for contents in ["{", orphaned] {
            let bytes = Data(contents.utf8)
            try bytes.write(to: file)
            #expect(throws: (any Error).self) { try Notebook(file: file, cloud: cloud) }
            #expect(try Data(contentsOf: file) == bytes)
        }
    }
}
