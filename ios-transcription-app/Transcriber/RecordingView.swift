import SwiftUI
import UniformTypeIdentifiers

struct RecordingView: View {
    @EnvironmentObject private var store: TranscriptStore
    @StateObject private var recognizer = SpeechRecognizer()

    @State private var showingFileImporter = false
    @State private var showSavedToast = false

    private let languages = SupportedLanguages.curated

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                controls

                transcriptCard

                Spacer(minLength: 0)

                if let error = recognizer.errorMessage {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                actionButtons
            }
            .padding()
            .navigationTitle("Транскрибация")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingFileImporter = true
                    } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    .disabled(recognizer.isRecording || recognizer.isTranscribingFile)
                    .accessibilityLabel("Транскрибировать аудиофайл")
                }
            }
            .fileImporter(
                isPresented: $showingFileImporter,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
            .overlay(alignment: .top) {
                if showSavedToast {
                    Text("Сохранено в историю")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .padding(.top, 4)
                }
            }
        }
    }

    // MARK: - Составные части

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("Язык", selection: $recognizer.locale) {
                ForEach(languages) { language in
                    Text(language.displayName)
                        .tag(Locale(identifier: language.identifier))
                }
            }
            .pickerStyle(.menu)
            .disabled(recognizer.isRecording)

            Toggle(isOn: $recognizer.onDeviceOnly) {
                Label("Только на устройстве (офлайн)", systemImage: "wifi.slash")
                    .font(.subheadline)
            }
            .disabled(recognizer.isRecording)
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var transcriptCard: some View {
        ScrollView {
            Text(recognizer.transcript.isEmpty ? placeholderText : recognizer.transcript)
                .font(.body)
                .foregroundStyle(recognizer.transcript.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(alignment: .topTrailing) {
            if recognizer.isTranscribingFile {
                ProgressView()
                    .padding()
            }
        }
    }

    private var placeholderText: String {
        recognizer.isRecording
            ? "Говорите…"
            : "Нажмите кнопку записи и начните говорить, либо импортируйте аудиофайл."
    }

    private var actionButtons: some View {
        HStack(spacing: 16) {
            Button {
                let localeId = recognizer.locale.identifier
                store.add(text: recognizer.transcript, localeIdentifier: localeId)
                flashSavedToast()
            } label: {
                Label("Сохранить", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
            .disabled(recognizer.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      || recognizer.isRecording)

            Button {
                recognizer.toggleRecording()
            } label: {
                Label(
                    recognizer.isRecording ? "Стоп" : "Запись",
                    systemImage: recognizer.isRecording ? "stop.fill" : "mic.fill"
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(recognizer.isRecording ? .red : .accentColor)
            .disabled(recognizer.isTranscribingFile)
        }
    }

    // MARK: - Действия

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            Task {
                if let text = await recognizer.transcribeFile(at: url) {
                    store.add(text: text, localeIdentifier: recognizer.locale.identifier)
                    flashSavedToast()
                }
            }
        case .failure(let error):
            recognizer.errorMessage = error.localizedDescription
        }
    }

    private func flashSavedToast() {
        withAnimation { showSavedToast = true }
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            withAnimation { showSavedToast = false }
        }
    }
}

#Preview {
    RecordingView()
        .environmentObject(TranscriptStore())
}
