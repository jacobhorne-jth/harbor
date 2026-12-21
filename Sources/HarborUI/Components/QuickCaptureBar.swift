import SwiftUI
import Observation
import HarborCore
#if os(macOS) || os(iOS)
import AVFoundation
import Speech
#endif

/// Lightweight on-device/system voice dictation controller built on `SFSpeechRecognizer` + `AVAudioEngine`.
/// Degrades gracefully if microphone or speech permissions are denied or no audio input device exists.
@MainActor
@Observable
public final class VoiceDictationController {
    public private(set) var isListening = false
    public var errorMessage: String? = nil

    #if os(macOS) || os(iOS)
    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    #endif

    public init() {}

    public func toggle(
        initialText: String,
        onTranscript: @escaping @MainActor (String) -> Void
    ) {
        if isListening {
            stop()
        } else {
            start(initialText: initialText, onTranscript: onTranscript)
        }
    }

    public func start(
        initialText: String,
        onTranscript: @escaping @MainActor (String) -> Void
    ) {
        #if os(macOS) || os(iOS)
        errorMessage = nil
        stop()

        let baseText = initialText.trimmingCharacters(in: .whitespacesAndNewlines)

        Task { @MainActor in
            let speechGranted = await requestSpeechAuthorization()
            guard speechGranted else {
                errorMessage = "Speech recognition permission denied"
                return
            }

            let micGranted = await requestMicrophoneAuthorization()
            guard micGranted else {
                errorMessage = "Microphone permission denied"
                return
            }

            guard let recognizer = SFSpeechRecognizer(locale: .current), recognizer.isAvailable else {
                errorMessage = "Speech recognition unavailable"
                return
            }

            let engine = AVAudioEngine()
            let inputNode = engine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            guard format.sampleRate > 0 && format.channelCount > 0 else {
                errorMessage = "No microphone detected"
                return
            }

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true

            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }

            do {
                engine.prepare()
                try engine.start()
            } catch {
                inputNode.removeTap(onBus: 0)
                errorMessage = "Could not start microphone"
                return
            }

            self.audioEngine = engine
            self.recognitionRequest = request
            self.isListening = true

            self.recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result {
                        let spoken = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                        let combined = baseText.isEmpty ? spoken : "\(baseText) \(spoken)"
                        onTranscript(combined)
                        if result.isFinal {
                            self.stop()
                        }
                    } else if error != nil {
                        self.stop()
                    }
                }
            }
        }
        #else
        errorMessage = "Dictation unavailable"
        #endif
    }

    public func stop() {
        #if os(macOS) || os(iOS)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil

        if let engine = audioEngine {
            if engine.isRunning {
                engine.stop()
            }
            engine.inputNode.removeTap(onBus: 0)
            audioEngine = nil
        }
        #endif
        isListening = false
    }

    #if os(macOS) || os(iOS)
    private func requestSpeechAuthorization() async -> Bool {
        let current = SFSpeechRecognizer.authorizationStatus()
        if current == .authorized { return true }
        if current == .denied || current == .restricted { return false }
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    private func requestMicrophoneAuthorization() async -> Bool {
        let current = AVCaptureDevice.authorizationStatus(for: .audio)
        if current == .authorized { return true }
        if current == .denied || current == .restricted { return false }
        return await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                continuation.resume(returning: granted)
            }
        }
    }
    #endif
}

/// Compact single-line idea dump & voice capture bar used at the top of Today and Inbox.
public struct QuickCaptureBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public var placeholder: String
    public var showsInboxLink: Bool
    public var onOpenInbox: (() -> Void)?

    @State private var text: String = ""
    @State private var usedVoice: Bool = false
    @State private var dictation = VoiceDictationController()
    @State private var justSaved = false
    @FocusState private var isFocused: Bool

    public init(
        store: HarborStore,
        placeholder: String = "Capture anything…",
        showsInboxLink: Bool = false,
        onOpenInbox: (() -> Void)? = nil
    ) {
        self.store = store
        self.placeholder = placeholder
        self.showsInboxLink = showsInboxLink
        self.onOpenInbox = onOpenInbox
    }

    public var body: some View {
        let pendingCount = store.pendingCaptureItems.count
        let isEmpty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Image(systemName: dictation.isListening ? "waveform" : (justSaved ? "checkmark" : "bolt.fill"))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(
                        dictation.isListening
                            ? HarborTheme.overdueColor
                            : (justSaved ? Color.green : Color.secondary)
                    )
                    .frame(width: 16)

                TextField(dictation.isListening ? "Listening…" : placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($isFocused)
                    .onSubmit(submit)

                if !isEmpty {
                    Button(action: submit) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(HarborTheme.inkOnPrimary(colorScheme))
                            .frame(width: 24, height: 24)
                            .background(HarborTheme.inkPrimary(colorScheme), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .harborCursor(.pointingHand)
                    .help("Save to Inbox")
                }

                Button {
                    if !dictation.isListening {
                        usedVoice = true
                    }
                    dictation.toggle(initialText: text) { updated in
                        text = updated
                        usedVoice = true
                    }
                } label: {
                    Image(systemName: dictation.isListening ? "stop.fill" : "mic")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(dictation.isListening ? Color.white : Color.secondary)
                        .frame(width: 28, height: 28)
                        .background(
                            dictation.isListening ? HarborTheme.overdueColor : HarborTheme.controlSurface(colorScheme),
                            in: Circle()
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    dictation.isListening ? HarborTheme.overdueColor : HarborTheme.borderSubtle(colorScheme),
                                    lineWidth: 1
                                )
                        )
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
                .help(dictation.isListening ? "Stop dictation" : "Dictate capture")

                if showsInboxLink && pendingCount > 0, let onOpenInbox {
                    Rectangle()
                        .fill(HarborTheme.borderSubtle(colorScheme))
                        .frame(width: 1, height: 18)

                    Button(action: onOpenInbox) {
                        HStack(spacing: 5) {
                            Image(systemName: "tray")
                                .font(.system(size: 11.5, weight: .medium))
                            Text("\(pendingCount)")
                                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .harborCursor(.pointingHand)
                    .help("Open Inbox")
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(
                HarborTheme.panelBackground(colorScheme),
                in: RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
                    .strokeBorder(
                        dictation.isListening
                            ? HarborTheme.overdueColor.opacity(0.65)
                            : (isFocused ? HarborTheme.borderStrong(colorScheme) : HarborTheme.border(colorScheme)),
                        lineWidth: 1
                    )
            )

            if let error = dictation.errorMessage {
                Text(error)
                    .font(.system(size: 11.5))
                    .foregroundStyle(HarborTheme.overdueColor)
                    .padding(.horizontal, 4)
            }
        }
        .onDisappear {
            if dictation.isListening {
                dictation.stop()
            }
        }
    }

    private func submit() {
        if dictation.isListening {
            dictation.stop()
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.createCaptureItem(text: trimmed, source: usedVoice ? .voice : .text)
        text = ""
        usedVoice = false
        dictation.errorMessage = nil
        justSaved = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            justSaved = false
        }
    }
}
