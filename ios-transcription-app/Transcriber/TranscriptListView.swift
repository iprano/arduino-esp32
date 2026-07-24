import SwiftUI
import UIKit

struct TranscriptListView: View {
    @EnvironmentObject private var store: TranscriptStore

    var body: some View {
        NavigationStack {
            Group {
                if store.transcripts.isEmpty {
                    ContentUnavailableView(
                        "Пока пусто",
                        systemImage: "text.bubble",
                        description: Text("Сохранённые транскрипции появятся здесь.")
                    )
                } else {
                    List {
                        ForEach(store.transcripts) { transcript in
                            NavigationLink(value: transcript) {
                                row(for: transcript)
                            }
                        }
                        .onDelete { store.delete(at: $0) }
                    }
                }
            }
            .navigationTitle("История")
            .navigationDestination(for: Transcript.self) { transcript in
                TranscriptDetailView(transcript: transcript)
            }
        }
    }

    private func row(for transcript: Transcript) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(transcript.title)
                .font(.headline)
                .lineLimit(1)
            HStack(spacing: 8) {
                Text(transcript.date, format: .dateTime.day().month().year().hour().minute())
                Text("·")
                Text(transcript.languageName)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct TranscriptDetailView: View {
    @EnvironmentObject private var store: TranscriptStore
    @Environment(\.dismiss) private var dismiss

    let transcript: Transcript
    @State private var showingShare = false

    var body: some View {
        ScrollView {
            Text(transcript.text)
                .font(.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle(Text(transcript.date, format: .dateTime.day().month().hour().minute()))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    UIPasteboard.general.string = transcript.text
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .accessibilityLabel("Копировать")

                Button {
                    showingShare = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Поделиться")

                Button(role: .destructive) {
                    store.delete(transcript)
                    dismiss()
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("Удалить")
            }
        }
        .sheet(isPresented: $showingShare) {
            ShareSheet(items: [transcript.text])
        }
    }
}

#Preview {
    TranscriptListView()
        .environmentObject(TranscriptStore())
}
