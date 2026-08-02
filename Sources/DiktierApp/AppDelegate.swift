import AppKit
import Combine
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarController: StatusBarController?
    private var hotkeyManager: HotkeyManager?
    private var coordinator: DictationCoordinator?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let state = AppState.shared

        NSApp.setActivationPolicy(.accessory)

        statusBarController = StatusBarController(state: state)
        coordinator         = DictationCoordinator()

        let hm = HotkeyManager()
        hm.delegate = coordinator
        hm.setHotkey(keyCode: state.hotkeyKeyCode, modifiers: state.hotkeyModifierFlags)

        // Push hotkey config changes into HotkeyManager
        state.$hotkeyKeyCode.combineLatest(state.$hotkeyModifierFlags)
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak hm] kc, mf in hm?.setHotkey(keyCode: kc, modifiers: mf) }
            .store(in: &cancellables)

        // Push recording-mode flag into HotkeyManager
        state.$isRecordingShortcut
            .receive(on: RunLoop.main)
            .sink { [weak hm] recording in hm?.setRecordingMode(recording) }
            .store(in: &cancellables)

        // Write new shortcut back to AppState (HotkeyManager → AppState)
        hm.onShortcutRecorded = { kc, mf, label in
            AppState.shared.hotkeyKeyCode = kc
            AppState.shared.hotkeyModifierFlags = mf
            AppState.shared.hotkeyDisplayKey = label
            AppState.shared.isRecordingShortcut = false
        }
        hm.onRecordingCancelled = {
            AppState.shared.isRecordingShortcut = false
        }

        hm.start()
        hotkeyManager = hm

        // React to Launch-at-Login toggle
        state.$launchAtLogin
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { enabled in
                do {
                    if enabled { try SMAppService.mainApp.register() }
                    else       { try SMAppService.mainApp.unregister() }
                } catch {
                    NSLog("DiktierApp: SMAppService error: %@", error.localizedDescription)
                }
            }
            .store(in: &cancellables)

        // Sync stored launchAtLogin with actual OS state
        state.launchAtLogin = (SMAppService.mainApp.status == .enabled)

    }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeyManager?.stop()
    }
}
