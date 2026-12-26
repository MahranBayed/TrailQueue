import Foundation
import TrailQueue

@main
enum TrailDemo {
    static func main() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }

        let cloud = MockCloud()
        let file = directory.appendingPathComponent("field.json")
        let other = try Notebook(file: directory.appendingPathComponent("base.json"), cloud: cloud)
        try await other.add("Footbridge open")
        try await other.sync()

        do {
            let notes = try Notebook(file: file, cloud: cloud)
            try await notes.sync()
            try await notes.add("Fresh tracks by the stream")
            try await notes.add("Mist lifting over the ridge")
            await report("Offline", notes, cloud)
            await cloud.dropNextReply()
            do {
                try await notes.sync()
            } catch SyncError.lostReply {
                await report("Reply lost", notes, cloud)
            }
        }

        let reopened = try Notebook(file: file, cloud: cloud)
        await report("Reopened", reopened, cloud)
        try await reopened.sync()
        await report("Retried", reopened, cloud)
        try await other.sync()
        await report("Second device", other, cloud)
    }

    private static func report(_ label: String, _ book: Notebook, _ cloud: MockCloud) async {
        let view = await book.snapshot()
        let remote = await cloud.noteCount()
        print("\(label): \(view.notes.count) local, \(view.pendingIDs.count) pending, \(remote) on server")
    }
}
