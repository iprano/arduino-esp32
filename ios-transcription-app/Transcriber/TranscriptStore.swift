import Foundation

/// Хранилище транскрипций с сохранением в JSON в каталоге Documents.
@MainActor
final class TranscriptStore: ObservableObject {
    @Published private(set) var transcripts: [Transcript] = []

    private let fileURL: URL

    init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = documents.appendingPathComponent("transcripts.json")
        load()
    }

    func add(text: String, localeIdentifier: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let transcript = Transcript(text: trimmed, localeIdentifier: localeIdentifier)
        transcripts.insert(transcript, at: 0)
        save()
    }

    func delete(at offsets: IndexSet) {
        transcripts.remove(atOffsets: offsets)
        save()
    }

    func delete(_ transcript: Transcript) {
        transcripts.removeAll { $0.id == transcript.id }
        save()
    }

    // MARK: - Персистентность

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        if let decoded = try? JSONDecoder().decode([Transcript].self, from: data) {
            transcripts = decoded
        }
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(transcripts)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            print("Не удалось сохранить транскрипции: \(error)")
        }
    }
}
