import Foundation
import AVFoundation
import Speech

/// Обёртка над `Speech` и `AVFoundation`, отвечающая за живую транскрибацию
/// с микрофона и распознавание из аудиофайлов.
///
/// Вся работа с UI-состоянием происходит на главном акторе, поэтому класс
/// можно безопасно использовать напрямую из SwiftUI-вью.
@MainActor
final class SpeechRecognizer: ObservableObject {

    enum RecognizerError: LocalizedError {
        case notAuthorizedToRecognize
        case notPermittedToRecord
        case recognizerUnavailable

        var errorDescription: String? {
            switch self {
            case .notAuthorizedToRecognize:
                return "Нет разрешения на распознавание речи. Разрешите его в Настройках."
            case .notPermittedToRecord:
                return "Нет доступа к микрофону. Разрешите его в Настройках."
            case .recognizerUnavailable:
                return "Распознавание недоступно для выбранного языка."
            }
        }
    }

    // MARK: - Публичное состояние

    @Published private(set) var transcript: String = ""
    @Published private(set) var isRecording: Bool = false
    @Published private(set) var isTranscribingFile: Bool = false
    @Published var errorMessage: String?

    /// Требовать распознавание строго на устройстве (офлайн). Если модель
    /// для языка не загружена, распознавание может быть недоступно.
    @Published var onDeviceOnly: Bool = false

    /// Выбранный язык распознавания.
    @Published var locale: Locale = Locale(identifier: "ru-RU") {
        didSet {
            guard locale != oldValue else { return }
            recognizer = SFSpeechRecognizer(locale: locale)
        }
    }

    // MARK: - Приватное

    private var recognizer: SFSpeechRecognizer?
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    init() {
        recognizer = SFSpeechRecognizer(locale: locale)
    }

    // MARK: - Разрешения

    /// Запрашивает доступ к распознаванию речи и микрофону.
    func requestPermissions() async -> Bool {
        let speechAuthorized = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        guard speechAuthorized else {
            errorMessage = RecognizerError.notAuthorizedToRecognize.errorDescription
            return false
        }

        let micAuthorized = await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
        guard micAuthorized else {
            errorMessage = RecognizerError.notPermittedToRecord.errorDescription
            return false
        }
        return true
    }

    // MARK: - Живая транскрибация

    func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            Task { await startRecording() }
        }
    }

    func startRecording() async {
        guard !isRecording else { return }
        errorMessage = nil

        guard await requestPermissions() else { return }

        guard let recognizer, recognizer.isAvailable else {
            errorMessage = RecognizerError.recognizerUnavailable.errorDescription
            return
        }

        transcript = ""

        do {
            try configureAudioSession()

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition {
                request.requiresOnDeviceRecognition = onDeviceOnly
            }
            self.request = request

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let result {
                        self.transcript = result.bestTranscription.formattedString
                    }
                    if let error {
                        // Игнорируем штатную отмену при остановке записи.
                        if self.isRecording {
                            self.errorMessage = error.localizedDescription
                        }
                        self.stopRecording()
                    } else if result?.isFinal == true {
                        self.stopRecording()
                    }
                }
            }
        } catch {
            errorMessage = error.localizedDescription
            stopRecording()
        }
    }

    func stopRecording() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        isRecording = false
        deactivateAudioSession()
    }

    // MARK: - Транскрибация файла

    /// Распознаёт речь из аудиофайла по URL и возвращает готовый текст.
    func transcribeFile(at url: URL) async -> String? {
        errorMessage = nil

        let speechAuthorized = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        guard speechAuthorized else {
            errorMessage = RecognizerError.notAuthorizedToRecognize.errorDescription
            return nil
        }

        guard let recognizer, recognizer.isAvailable else {
            errorMessage = RecognizerError.recognizerUnavailable.errorDescription
            return nil
        }

        // Файлы, полученные из Files/iCloud, требуют явного доступа к
        // защищённому ресурсу.
        let needsAccess = url.startAccessingSecurityScopedResource()
        defer { if needsAccess { url.stopAccessingSecurityScopedResource() } }

        isTranscribingFile = true
        defer { isTranscribingFile = false }

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = false

        return await withCheckedContinuation { continuation in
            var didResume = false
            recognizer.recognitionTask(with: request) { result, error in
                if let error {
                    if !didResume {
                        didResume = true
                        Task { @MainActor in self.errorMessage = error.localizedDescription }
                        continuation.resume(returning: nil)
                    }
                    return
                }
                guard let result, result.isFinal else { return }
                if !didResume {
                    didResume = true
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }

    // MARK: - Аудиосессия

    private func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)
    }

    private func deactivateAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
