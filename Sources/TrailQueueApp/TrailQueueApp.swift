#if os(macOS)
import SwiftUI
import TrailQueueUI

@main
struct TrailQueueApp: App {
    var body: some Scene {
        WindowGroup("TrailQueue") {
            TrailQueueView()
                .frame(minWidth: 350, idealWidth: 410, minHeight: 540, idealHeight: 810)
        }
        .windowResizability(.contentSize)
    }
}
#endif
