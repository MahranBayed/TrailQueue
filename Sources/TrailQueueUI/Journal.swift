import Foundation
import Observation
import TrailQueue

/// One isolated notebook and one simulated server per preview session.
@MainActor @Observable
final class Journal {
    private var cloud = MockCloud()
    private var notebook: Notebook?
    private(set) var snapshot: NotebookSnapshot?
    private(set) var serverCount = 0
    private(set) var online = false
    private(set) var isBusy = false
    private(set) var problem: Problem?
    var dropReply = false
    var draft = ""

    enum Problem { case lostReply, sync, save, startup }

    var canAdd: Bool {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        return !isBusy && notebook != nil && !text.isEmpty && draft.count <= 240
    }

    func start() async {
        guard notebook == nil, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let file = FileManager.default.temporaryDirectory
                .appending(path: UUID().uuidString, directoryHint: .isDirectory)
                .appending(path: "notes.json")
            let book = try Notebook(file: file, cloud: cloud)
            _ = try await book.add("Pine cones along the ridge")
            _ = try await book.add("Fresh tracks by the creek")
            try await book.sync()
            notebook = book
            problem = nil
            await refresh(book)
        } catch is CancellationError {
            cloud = MockCloud()
        } catch {
            cloud = MockCloud()
            problem = .startup
        }
    }

    func addNote() async {
        guard let notebook, canAdd else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await notebook.add(draft)
            draft = ""
            if problem == .save { problem = nil }
            if online { await push(notebook) }
            await refresh(notebook)
        } catch {
            problem = .save
        }
    }

    func setOnline(_ value: Bool) async {
        guard !isBusy else { return }
        online = value
        if value { await sync() }
    }

    func sync() async {
        guard let notebook, online, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        await push(notebook)
        await refresh(notebook)
    }

    private func push(_ book: Notebook) async {
        if dropReply, !(await book.snapshot()).pendingIDs.isEmpty {
            await cloud.dropNextReply()
            dropReply = false
        }
        do {
            try await book.sync()
            problem = nil
        } catch SyncError.lostReply {
            problem = .lostReply
        } catch is CancellationError {
            return
        } catch {
            problem = .sync
        }
    }

    private func refresh(_ book: Notebook) async {
        snapshot = await book.snapshot()
        serverCount = await cloud.noteCount()
    }
}
