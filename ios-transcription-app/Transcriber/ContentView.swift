import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            RecordingView()
                .tabItem {
                    Label("Запись", systemImage: "waveform")
                }

            TranscriptListView()
                .tabItem {
                    Label("История", systemImage: "list.bullet.rectangle")
                }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(TranscriptStore())
}
