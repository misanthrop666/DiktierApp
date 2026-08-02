import AppKit
import Foundation
import SwiftUI

enum AppStatus: Equatable {
    case idle
    case recording
    case transcribing
    case error(String)

    var label: String {
        switch self {
        case .idle:           return "Bereit"
        case .recording:      return "Aufnahme läuft…"
        case .transcribing:   return "Transkribiere…"
        case .error(let msg): return "Fehler: \(msg)"
        }
    }

    var color: Color {
        switch self {
        case .idle:          return .green
        case .recording:     return .red
        case .transcribing:  return Color(red: 0.2, green: 0.6, blue: 1.0)
        case .error:         return .orange
        }
    }

    var symbolName: String {
        switch self {
        case .idle:         return "mic"
        case .recording:    return "mic.fill"
        case .transcribing: return "waveform"
        case .error:        return "exclamationmark.triangle"
        }
    }
}

struct TranscriptionEntry: Identifiable {
    let id = UUID()
    let timestamp: Date
    let text: String

    var formattedTime: String {
        let f = DateFormatter()
        f.timeStyle = .short
        return f.string(from: timestamp)
    }
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    // MARK: - Runtime state (not persisted)
    @Published var status: AppStatus = .idle
    @Published var lastTranscription: String = ""
    @Published var interimTranscription: String = ""
    @Published var history: [TranscriptionEntry] = []
    @Published var accessibilityGranted: Bool = false
    @Published var isRecordingShortcut: Bool = false

    // MARK: - Persisted settings

    @Published var fillerFilterEnabled: Bool = true {
        didSet { ud.set(fillerFilterEnabled, forKey: Key.fillerFilter) }
    }
    @Published var launchAtLogin: Bool = false {
        didSet { ud.set(launchAtLogin, forKey: Key.launchAtLogin) }
    }
    @Published var showInDock: Bool = true {
        didSet { ud.set(showInDock, forKey: Key.showInDock) }
    }
    @Published var silenceTimeout: Double = 2.5 {
        didSet { ud.set(silenceTimeout, forKey: Key.silenceTimeout) }
    }

    // Hotkey
    @Published var hotkeyKeyCode: UInt16 = 49 {
        didSet { ud.set(Int(hotkeyKeyCode), forKey: Key.hotkeyCode) }
    }
    @Published var hotkeyModifierFlags: NSEvent.ModifierFlags = .option {
        didSet { ud.set(Int(hotkeyModifierFlags.rawValue), forKey: Key.hotkeyMods) }
    }
    @Published var hotkeyDisplayKey: String = "Space" {
        didSet { ud.set(hotkeyDisplayKey, forKey: Key.hotkeyLabel) }
    }

    var hotkeyModifierDisplay: String {
        var s = ""
        if hotkeyModifierFlags.contains(.control) { s += "^" }
        if hotkeyModifierFlags.contains(.option)  { s += "⌥" }
        if hotkeyModifierFlags.contains(.shift)   { s += "⇧" }
        if hotkeyModifierFlags.contains(.command) { s += "⌘" }
        return s
    }

    // MARK: - Init

    private let ud = UserDefaults.standard
    private enum Key {
        static let fillerFilter   = "fillerFilterEnabled"
        static let launchAtLogin  = "launchAtLogin"
        static let showInDock     = "showInDock"
        static let silenceTimeout = "silenceTimeout"
        static let hotkeyCode     = "hotkeyKeyCode"
        static let hotkeyMods     = "hotkeyModifierFlags"
        static let hotkeyLabel    = "hotkeyDisplayKey"
    }

    private init() {
        if let b = ud.object(forKey: Key.fillerFilter)   as? Bool   { fillerFilterEnabled = b }
        if let b = ud.object(forKey: Key.launchAtLogin)  as? Bool   { launchAtLogin = b }
        if let b = ud.object(forKey: Key.showInDock)     as? Bool   { showInDock = b }
        if let d = ud.object(forKey: Key.silenceTimeout) as? Double { silenceTimeout = d }
        let kc = ud.integer(forKey: Key.hotkeyCode)
        if kc != 0 { hotkeyKeyCode = UInt16(kc) }
        if let mf = ud.object(forKey: Key.hotkeyMods) as? Int {
            hotkeyModifierFlags = NSEvent.ModifierFlags(rawValue: UInt(mf))
        }
        if let dk = ud.string(forKey: Key.hotkeyLabel) { hotkeyDisplayKey = dk }
    }

    // MARK: - Actions

    func addTranscription(_ text: String) {
        lastTranscription = text
        history.insert(TranscriptionEntry(timestamp: Date(), text: text), at: 0)
        if history.count > 20 { history.removeLast() }
    }
}
