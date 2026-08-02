import AppKit
import ApplicationServices

protocol HotkeyDelegate: AnyObject {
    func hotkeyDidPress()
    func hotkeyDidRelease()
}

// All public methods must be called from the main thread.
// Uses CGEventTap (.defaultTap) so the hotkey is fully consumed — never reaches the active app.
final class HotkeyManager {
    weak var delegate: HotkeyDelegate?
    var onShortcutRecorded: ((UInt16, NSEvent.ModifierFlags, String) -> Void)?
    var onRecordingCancelled: (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var localKeyDown: Any?
    private var localKeyUp: Any?
    private var localFlags: Any?
    private var axPollTimer: Timer?

    private var keyCode: UInt16 = 49
    private var modFlags: NSEvent.ModifierFlags = .option
    private var isRecordingShortcut = false
    private var isDown = false
    private var heldModifiers: NSEvent.ModifierFlags = []
    private var wasTrusted = false

    // Static slot so the C callback can reach us without unsafe retain gymnastics
    private static var _instance: HotkeyManager?

    // MARK: - Configuration

    func setHotkey(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) {
        self.keyCode  = keyCode
        self.modFlags = modifiers
    }

    func setRecordingMode(_ recording: Bool) {
        isRecordingShortcut = recording
    }

    // MARK: - Lifecycle

    func start() {
        checkAndUpdateAXStatus()
        registerEventMonitors()
        axPollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.checkAndUpdateAXStatus(reregisterIfNewlyTrusted: true)
        }
        log("HotkeyManager gestartet  AX=\(AXIsProcessTrusted())")
    }

    func stop() {
        axPollTimer?.invalidate(); axPollTimer = nil
        unregisterEventMonitors()
    }

    // MARK: - Event handlers (main thread)

    private func updateHeldModifiers(_ flags: NSEvent.ModifierFlags) {
        heldModifiers = flags
    }

    // Returns true → caller should suppress the event
    @discardableResult
    private func handleKeyDown(_ ev: NSEvent) -> Bool {
        if isRecordingShortcut {
            if ev.keyCode == 53 { onRecordingCancelled?(); return true }
            let mods = ev.modifierFlags.intersection([.command, .option, .control, .shift])
            guard !mods.isEmpty else { return false }
            onShortcutRecorded?(ev.keyCode, mods, Self.displayKey(for: ev))
            return true
        }
        let required = modFlags.intersection([.command, .option, .control, .shift])
        let actual   = ev.modifierFlags.union(heldModifiers).intersection([.command, .option, .control, .shift])
        guard ev.keyCode == keyCode, actual == required, !isDown else { return false }
        isDown = true
        delegate?.hotkeyDidPress()
        return true
    }

    private func handleKeyUp(_ ev: NSEvent) {
        guard ev.keyCode == keyCode, isDown else { return }
        isDown = false
        delegate?.hotkeyDidRelease()
    }

    // MARK: - CGEventTap callback (runs on main thread via main runloop)

    fileprivate func handleCGEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passRetained(event)
        }
        switch type {
        case .flagsChanged:
            updateHeldModifiers(NSEvent.ModifierFlags(rawValue: UInt(event.flags.rawValue)))
            return Unmanaged.passRetained(event)
        case .keyDown:
            guard let nsEvent = NSEvent(cgEvent: event) else { return Unmanaged.passRetained(event) }
            return handleKeyDown(nsEvent) ? nil : Unmanaged.passRetained(event)
        case .keyUp:
            guard let nsEvent = NSEvent(cgEvent: event) else { return Unmanaged.passRetained(event) }
            handleKeyUp(nsEvent)
            return Unmanaged.passRetained(event)
        default:
            return Unmanaged.passRetained(event)
        }
    }

    // MARK: - AX check

    private func checkAndUpdateAXStatus(reregisterIfNewlyTrusted: Bool = false) {
        let trusted = AXIsProcessTrusted()
        DispatchQueue.main.async { AppState.shared.accessibilityGranted = trusted }
        if trusted && reregisterIfNewlyTrusted && !wasTrusted {
            log("AX neu erteilt → Monitore neu registrieren")
            unregisterEventMonitors()
            registerEventMonitors()
        }
        wasTrusted = trusted
    }

    // MARK: - Monitor registration

    private func registerEventMonitors() {
        HotkeyManager._instance = self

        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
                              | (1 << CGEventType.keyUp.rawValue)
                              | (1 << CGEventType.flagsChanged.rawValue)

        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ -> Unmanaged<CGEvent>? in
                return HotkeyManager._instance?.handleCGEvent(type: type, event: event)
                    ?? Unmanaged.passRetained(event)
            },
            userInfo: nil
        )

        if let tap {
            let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            eventTap = tap
            runLoopSource = src
            log("CGEventTap aktiv")
        } else {
            log("CGEventTap fehlgeschlagen – AX nicht erteilt, Hotkey inaktiv")
        }

        // Local monitors for when DiktierApp itself is frontmost (Settings window)
        localFlags = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] ev in
            self?.updateHeldModifiers(ev.modifierFlags); return ev
        }
        localKeyDown = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] ev -> NSEvent? in
            guard let self else { return ev }
            return handleKeyDown(ev) ? nil : ev
        }
        localKeyUp = NSEvent.addLocalMonitorForEvents(matching: .keyUp) { [weak self] ev in
            self?.handleKeyUp(ev); return ev
        }
    }

    private func unregisterEventMonitors() {
        HotkeyManager._instance = nil
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let src = runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes) }
        }
        eventTap = nil; runLoopSource = nil
        [localKeyDown, localKeyUp, localFlags].compactMap { $0 }.forEach { NSEvent.removeMonitor($0) }
        localKeyDown = nil; localKeyUp = nil; localFlags = nil
    }

    // MARK: - Helpers

    private static func displayKey(for ev: NSEvent) -> String {
        switch ev.keyCode {
        case 49:  return "Space"
        case 36:  return "↩"
        case 48:  return "⇥"
        case 51:  return "⌫"
        case 53:  return "Esc"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        default:  return ev.charactersIgnoringModifiers?.uppercased() ?? "?"
        }
    }

    private func log(_ msg: String) { NSLog("DiktierApp: %@", msg) }
}
