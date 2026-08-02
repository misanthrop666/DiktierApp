import Foundation

@MainActor
final class DictationCoordinator: HotkeyDelegate {
    private let state       = AppState.shared
    private let recorder    = AudioRecorder()
    private let transcriber = WhisperTranscriber()
    private let inserter    = TextInserter()
    private let filter      = FillWordFilter()
    private var streamingTimer: Timer?
    private var isTranscribingInterim = false

    init() {
        recorder.onFinished = { [weak self] url in
            guard let self, let url else {
                self?.state.status = .idle
                return
            }
            Task { await self.transcribeAndInsert(url: url) }
        }
    }

    // MARK: - HotkeyDelegate

    nonisolated func hotkeyDidPress() {
        Task { @MainActor in
            guard state.status == .idle else { return }
            do {
                _ = try recorder.start(silenceTimeout: state.silenceTimeout)
                state.status = .recording
                state.interimTranscription = ""
                startStreamingTimer()
            } catch {
                state.status = .error(error.localizedDescription)
                resetAfterDelay()
            }
        }
    }

    nonisolated func hotkeyDidRelease() {
        Task { @MainActor in
            guard state.status == .recording else { return }
            stopStreamingTimer()
            recorder.stop()
        }
    }

    private func startStreamingTimer() {
        streamingTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.transcribeInterim() }
        }
    }

    private func stopStreamingTimer() {
        streamingTimer?.invalidate()
        streamingTimer = nil
    }

    private func transcribeInterim() async {
        guard !isTranscribingInterim, state.status == .recording else { return }
        guard let snapURL = try? recorder.snapshot() else { return }
        isTranscribingInterim = true
        defer {
            isTranscribingInterim = false
            try? FileManager.default.removeItem(at: snapURL)
        }
        do {
            var text = try await transcriber.transcribe(audioURL: snapURL)
            if state.fillerFilterEnabled { text = filter.filter(text) }
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { state.interimTranscription = text }
        } catch {}
    }

    // MARK: - Transcription

    private func transcribeAndInsert(url: URL) async {
        stopStreamingTimer()
        state.interimTranscription = ""
        state.status = .transcribing
        do {
            var text = try await transcriber.transcribe(audioURL: url)
            if state.fillerFilterEnabled { text = filter.filter(text) }
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)

            guard !text.isEmpty else {
                state.status = .idle
                return
            }

            state.addTranscription(text)
            inserter.insert(text: text)
        } catch {
            state.status = .error(error.localizedDescription)
            resetAfterDelay()
            return
        }
        state.status = .idle
    }

    private func resetAfterDelay() {
        Task {
            try? await Task.sleep(for: .seconds(3))
            state.status = .idle
        }
    }
}
