import AppKit
import SwiftUI
import Combine

@MainActor
final class StatusBarController {
    private var statusItem: NSStatusItem
    private var popover: NSPopover
    private var cancellables = Set<AnyCancellable>()
    private var pulseTimer: Timer?
    private var pulseBright = true

    init(state: AppState) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        popover    = NSPopover()

        let contentView = PopoverContentView(state: state)
        popover.contentViewController = NSHostingController(rootView: contentView)
        popover.behavior = .transient
        popover.animates = true

        if let btn = statusItem.button {
            btn.image = menuBarImage(name: "mic")
            btn.action = #selector(togglePopover(_:))
            btn.target  = self
        }

        state.$status
            .receive(on: RunLoop.main)
            .sink { [weak self] status in self?.updateIcon(status: status) }
            .store(in: &cancellables)
    }

    private func menuBarImage(name: String) -> NSImage? {
        let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        img?.isTemplate = true
        return img
    }

    private func updateIcon(status: AppStatus) {
        guard let btn = statusItem.button else { return }

        pulseTimer?.invalidate()
        pulseTimer = nil
        pulseBright = true

        btn.image = menuBarImage(name: status.symbolName)

        switch status {
        case .recording:
            btn.contentTintColor = .systemRed
            pulseTimer = Timer.scheduledTimer(withTimeInterval: 0.55, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.pulseBright.toggle()
                    self.statusItem.button?.contentTintColor = self.pulseBright
                        ? .systemRed
                        : NSColor.systemRed.withAlphaComponent(0.2)
                }
            }
        case .transcribing:
            btn.contentTintColor = .systemBlue
        case .error:
            btn.contentTintColor = .systemOrange
        default:
            btn.contentTintColor = nil
        }
    }

    @objc func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else if let btn = statusItem.button {
            popover.show(relativeTo: btn.bounds, of: btn, preferredEdge: .minY)
        }
    }
}
