import SwiftUI

@main
struct DiktierAppMain: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Settings-Fenster: öffnet sich via ⌘, oder Dock-Klick
        Settings {
            SettingsView(state: AppState.shared)
        }
    }
}
