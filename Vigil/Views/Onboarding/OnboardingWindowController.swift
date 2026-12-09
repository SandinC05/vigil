import AppKit
import SwiftUI

/// Hosts the onboarding flow in a standard centered NSWindow.
///
/// Unlike the notch panel, this is a regular titled window that the user
/// can move and close. It appears once on first run (or when reset from
/// the UI later). Closing it marks onboarding as complete and hands
/// control back to `AppDelegate.onOnboardingFinished`.
@MainActor
final class OnboardingWindowController {

    private let appState: AppState
    private var window: NSWindow?

    /// Invoked when the user finishes or skips onboarding.
    var onFinished: (() -> Void)?

    init(appState: AppState) {
        self.appState = appState
    }

    func show() {
        let root = OnboardingView(onDone: { [weak self] in
            self?.handleFinished()
        })
        .environmentObject(LocalizationService.shared)
        .environmentObject(appState)

        let hosting = NSHostingController(rootView: root)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.contentViewController = hosting
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)

        // Temporarily promote the app to a regular foreground app while
        // onboarding is on screen so the window can take focus properly.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        self.window = window
    }

    private func handleFinished() {
        appState.hasCompletedOnboarding = true
        window?.close()
        window = nil
        // Drop back to accessory (menu-bar / overlay-only) mode.
        NSApp.setActivationPolicy(.accessory)
        onFinished?()
    }
}
