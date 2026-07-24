import Foundation

/// Сохранённая транскрипция.
struct Transcript: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var text: String
    var date: Date = Date()
    var localeIdentifier: String

    /// Заголовок для списка — первая непустая строка текста.
    var title: String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Без текста" }
        let firstLine = trimmed.split(separator: "\n").first.map(String.init) ?? trimmed
        return firstLine.count > 60 ? String(firstLine.prefix(60)) + "…" : firstLine
    }

    var languageName: String {
        Locale.current.localizedString(forIdentifier: localeIdentifier) ?? localeIdentifier
    }
}
