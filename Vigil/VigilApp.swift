import SwiftUI
import AppKit

/// Main entry point for Vigil.
///
/// Vigil is a menubar/notch-resident app (LSUIElement = true), so it does not
/// use a WindowGroup. All UI is driven by an AppDelegate that manages the
/// floating notch overlay window (or a menu bar fallback on non-notch Macs).
@main
struct VigilApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Settings scene is the idiomatic way to give a LSUIElement SwiftUI
        // app a window-less lifecycle while still participating in the Scene
        // system. The real UI lives in AppDelegate.
        Settings {
            EmptyView()
        }
    }
}
