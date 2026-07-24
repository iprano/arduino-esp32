import Foundation
import Speech

/// Язык распознавания для выбора в интерфейсе.
struct RecognitionLanguage: Identifiable, Hashable {
    var id: String { identifier }
    let identifier: String
    let displayName: String
}

enum SupportedLanguages {
    /// Курируемый список популярных языков. Оставляем только те, что реально
    /// поддерживаются устройством.
    static let curated: [RecognitionLanguage] = {
        let candidates: [(String, String)] = [
            ("ru-RU", "Русский"),
            ("en-US", "English (US)"),
            ("en-GB", "English (UK)"),
            ("uk-UA", "Українська"),
            ("de-DE", "Deutsch"),
            ("fr-FR", "Français"),
            ("es-ES", "Español"),
            ("it-IT", "Italiano"),
            ("pt-BR", "Português (BR)"),
            ("tr-TR", "Türkçe"),
            ("zh-CN", "中文 (简体)"),
            ("ja-JP", "日本語"),
            ("ko-KR", "한국어"),
        ]
        let supported = SFSpeechRecognizer.supportedLocales().map { $0.identifier }
        let supportedSet = Set(supported)

        let filtered = candidates
            .filter { supportedSet.contains($0.0) }
            .map { RecognitionLanguage(identifier: $0.0, displayName: $0.1) }

        // Если по какой-то причине ничего не совпало — отдаём хотя бы русский.
        return filtered.isEmpty
            ? [RecognitionLanguage(identifier: "ru-RU", displayName: "Русский")]
            : filtered
    }()
}
