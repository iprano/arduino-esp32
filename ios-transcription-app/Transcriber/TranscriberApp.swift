import SwiftUI

@main
struct TranscriberApp: App {
    @StateObject private var store = TranscriptStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
