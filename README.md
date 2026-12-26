# TrailQueue

What should a phone do when the server saves a note but the reply never arrives?

TrailQueue is a SwiftUI field journal that makes this failure easy to reproduce. Add a note offline, reconnect and drop the reply. The phone still shows **1 pending** even though the server has **3 notes**. Retry and the pending count falls to **0**. The server still has **3**.

[<img src="Previews/Retry.png" width="46%" alt="Reply lost. Three notes on the device, one pending and three on the simulated server.">](Previews/Retry.png)
[<img src="Previews/Synced.png" width="46%" alt="After retry, all three notes are confirmed with zero pending and three on the server.">](Previews/Synced.png)

## Try it

Use Swift 6 with Xcode 16 or later on macOS 14+. The package has no third-party dependencies.

```sh
git clone https://github.com/MahranBayed/TrailQueue.git
cd TrailQueue
swift test
swift run trail-demo
swift run TrailQueueApp
```

1. In the app, leave **Online** off. Choose **Add observation**, write a note and save it.
2. Turn on **Drop next reply**, then **Online**. Look at the difference between the pending and server counts.
3. Choose **Retry sync**. The same note is acknowledged without creating a fourth entry.

For iOS 17+, add this package to an app target in Xcode, link the `TrailQueueUI` product, import `TrailQueueUI` and present `TrailQueueView()`.

The [command-line demo](Sources/TrailQueueDemo/TrailDemo.swift) uses two notebooks and adds two offline notes. It reopens the first notebook from disk after the lost reply, then pulls the records onto the second device.

## How recovery works

- **Save first.** [Notebook](Sources/TrailQueue/Notebook.swift) writes the observation and its pending ID to one JSON file with atomic replacement. The actor updates its in-memory state only after that write succeeds.
- **Retry the same ID.** [MockCloud](Sources/TrailQueue/MockCloud.swift) can lose a reply after it stores a record. Sending the same UUID and payload again succeeds. Reusing the UUID with different content raises a conflict.
- **Keep new writes.** A sync pass takes a snapshot of the pending IDs. After each suspension it applies acknowledgements to the latest state, so notes added during a request stay queued for the next pass. Overlapping sync calls wait their turn.

## What the tests cover

[Recovery tests](Tests/TrailQueueTests/NotebookTests.swift) reopen the file, retry lost replies and compare two devices. They also exercise invalid input, failed writes, damaged snapshots and ID collisions.

[Concurrency tests](Tests/TrailQueueTests/ConcurrencyTests.swift) pause the transport at specific points without sleeps. They cover cancellation after a remote commit, new notes during push and pull, concurrent adds, overlapping sync attempts and conflicting records.

[GitHub Actions](https://github.com/MahranBayed/TrailQueue/actions/workflows/tests.yml) runs the tests and command-line demo on pushes and pull requests.

## Scope

This demo uses an in-memory server and a new temporary notebook for each UI session. It makes no network requests. The storage layer can reopen a file across launches, with one active notebook per file. The records are append-only. Full-file writes and full pulls keep the example readable for a small journal. A larger collection would benefit from transactional storage and incremental pulls.
