import AppKit
import CoreGraphics

struct TextInserter {
    func insert(text: String) {
        let pasteboard = NSPasteboard.general

        // Alten Inhalt sichern (nur Strings — komplexe Typen überspringen)
        let previousString = pasteboard.string(forType: .string)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        // Kleiner Verzug damit das ursprüngliche Fenster wieder Fokus hat
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            self.postCmdV()
            // Clipboard nach Einfügen wiederherstellen
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                pasteboard.clearContents()
                if let prev = previousString {
                    pasteboard.setString(prev, forType: .string)
                }
            }
        }
    }

    private func postCmdV() {
        let src = CGEventSource(stateID: .hidSystemState)
        let vDown = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: true)
        vDown?.flags = .maskCommand
        vDown?.post(tap: .cgAnnotatedSessionEventTap)

        let vUp = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: false)
        vUp?.flags = .maskCommand
        vUp?.post(tap: .cgAnnotatedSessionEventTap)
    }
}
