import Foundation

enum TranscriptionError: Error, LocalizedError {
    case binaryNotFound
    case processFailed(Int32, String)
    case outputNotFound

    var errorDescription: String? {
        switch self {
        case .binaryNotFound:         return "mlx_whisper nicht gefunden"
        case .processFailed(let c, let msg): return "Prozess fehlgeschlagen (Exit \(c)): \(msg)"
        case .outputNotFound:         return "Ausgabedatei nicht gefunden"
        }
    }
}

struct WhisperTranscriber {
    // mlx_whisper aus Python 3.9 user-install
    private let binaryPath = "/Users/lars/Library/Python/3.9/bin/mlx_whisper"
    private let modelName  = "mlx-community/whisper-large-v3-turbo"

    func transcribe(audioURL: URL) async throws -> String {
        guard FileManager.default.fileExists(atPath: binaryPath) else {
            throw TranscriptionError.binaryNotFound
        }

        let tempDir = audioURL.deletingLastPathComponent()
        let outputName = audioURL.deletingPathExtension().lastPathComponent + "_out"
        let resultURL = tempDir.appendingPathComponent(outputName + ".txt")

        // Ggf. altes Ergebnis entfernen
        try? FileManager.default.removeItem(at: resultURL)

        return try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: binaryPath)
            process.arguments = [
                "--model",         modelName,
                "--language",      "de",
                "--output-format", "txt",
                "--output-dir",    tempDir.path,
                "--output-name",   outputName,
                audioURL.path
            ]

            let errPipe = Pipe()
            process.standardError = errPipe
            process.standardOutput = Pipe() // Stdout verwerfen (Fortschrittsausgabe)

            process.terminationHandler = { proc in
                let exitCode = proc.terminationStatus
                if exitCode == 0, let txt = try? String(contentsOf: resultURL, encoding: .utf8) {
                    continuation.resume(returning: txt)
                } else if exitCode == 0 {
                    continuation.resume(throwing: TranscriptionError.outputNotFound)
                } else {
                    let errOutput = String(
                        data: errPipe.fileHandleForReading.readDataToEndOfFile(),
                        encoding: .utf8
                    ) ?? "(kein Output)"
                    continuation.resume(throwing: TranscriptionError.processFailed(exitCode, errOutput))
                }
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}
