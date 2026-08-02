import AVFoundation
import Foundation

final class AudioRecorder: NSObject {
    private var recorder: AVAudioRecorder?
    private var meteringTimer: Timer?
    private var finished = false
    private(set) var currentURL: URL?

    var onFinished: ((URL?) -> Void)?
    private var silenceTimeoutValue: TimeInterval = 2.5

    // Aufnahme starten → URL der WAV-Datei zurückgeben
    func start(silenceTimeout: TimeInterval = 2.5) throws -> URL {
        finished = false
        silenceTimeoutValue = silenceTimeout
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("diktierapp", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let url = dir.appendingPathComponent("recording.wav")
        currentURL = url

        let settings: [String: Any] = [
            AVFormatIDKey:             Int(kAudioFormatLinearPCM),
            AVSampleRateKey:           16_000.0,
            AVNumberOfChannelsKey:     1,
            AVLinearPCMBitDepthKey:    16,
            AVLinearPCMIsFloatKey:     false,
            AVLinearPCMIsBigEndianKey: false
        ]

        recorder = try AVAudioRecorder(url: url, settings: settings)
        recorder?.delegate = self
        recorder?.isMeteringEnabled = true
        recorder?.record()

        startSilenceWatch()
        return url
    }

    // Snapshot der laufenden Aufnahme für Zwischen-Transkription
    func snapshot() throws -> URL {
        guard let sourceURL = currentURL, recorder != nil else {
            throw NSError(domain: "AudioRecorder", code: 1, userInfo: [NSLocalizedDescriptionKey: "Keine aktive Aufnahme"])
        }
        let data = try Data(contentsOf: sourceURL)
        guard data.count > 44 else {
            throw NSError(domain: "AudioRecorder", code: 2, userInfo: [NSLocalizedDescriptionKey: "Zu wenig Audio"])
        }
        // WAV-Header korrigieren (Größenfelder während der Aufnahme oft 0)
        var wav = data
        var riffSize = UInt32(littleEndian: UInt32(data.count) - 8)
        var dataSize = UInt32(littleEndian: UInt32(data.count) - 44)
        withUnsafeBytes(of: &riffSize) { wav.replaceSubrange(4..<8, with: $0) }
        withUnsafeBytes(of: &dataSize) { wav.replaceSubrange(40..<44, with: $0) }

        let snapURL = sourceURL.deletingLastPathComponent()
            .appendingPathComponent("snapshot_\(Int(Date().timeIntervalSince1970)).wav")
        try wav.write(to: snapURL)
        return snapURL
    }

    // Aufnahme manuell stoppen (Taste losgelassen)
    func stop() {
        guard !finished else { return }
        finished = true
        meteringTimer?.invalidate()
        meteringTimer = nil
        recorder?.stop()
        recorder = nil
        DispatchQueue.main.async { self.onFinished?(self.currentURL) }
    }

    private func startSilenceWatch() {
        var silenceSec: TimeInterval = 0
        meteringTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, let rec = self.recorder else { return }
            rec.updateMeters()
            let level = rec.averagePower(forChannel: 0)
            if level < -45.0 {
                silenceSec += 0.1
                if self.silenceTimeoutValue > 0 && silenceSec >= self.silenceTimeoutValue { self.stop() }
            } else {
                silenceSec = 0
            }
        }
    }
}

extension AudioRecorder: AVAudioRecorderDelegate {
    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {}
    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        DispatchQueue.main.async { self.onFinished?(nil) }
    }
}
