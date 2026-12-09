import AppKit
import SwiftUI

/// Owns the borderless-but-titled Settings window. Created on
/// first use and reused — same window re-shown rather than rebuilt
/// so the user's scroll position / transient state survives
/// closing and reopening.
///
/// AppDelegate holds the singleton reference; the notch's gear
/// button triggers `.show()` via the singleton accessor so we
/// don't have to thread the controller through the SwiftUI
/// environment.
@MainActor
final class SettingsWindowController {

    static let shared = SettingsWindowController()

    private var window: NSWindow?
    private weak var appState: AppState?

    private init() {}

    func bind(appState: AppState) {
        self.appState = appState
    }

    func show() {
        guard let appState else { return }
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let root = SettingsView()
            .environmentObject(appState)
            .environmentObject(LocalizationService.shared)
            .environmentObject(UpdateService.shared)
        let hosting = NSHostingController(rootView: root)

        // Size the window explicitly to match the SwiftUI frame. If
        // we let NSWindow pick its own initial size the content view
        // has 0×0 until SwiftUI computes it on the next run loop,
        // and `center()` centers the 0×0 rect — which visually
        // reads as "top-left of the screen." Setting a concrete
        // content rect up-front fixes the positioning.
        let initialSize = NSSize(width: 480, height: 560)
        let initialFrame = NSRect(origin: .zero, size: initialSize)
        let window = NSWindow(
            contentRect: initialFrame,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.contentViewController = hosting
        window.title = LocalizationService.shared.t(.settings_title)
        window.isReleasedWhenClosed = false
        window.center()
        self.window = window

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
