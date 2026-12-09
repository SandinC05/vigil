import AppKit
import Combine
import SwiftUI

/// Owns the top-level runtime objects: the shared app state, the notch
/// overlay window, and the menu bar fallback controller.
///
/// Everything that needs a reference to a long-lived singleton (the monitor,
/// the state, the services) hangs off this delegate so that the SwiftUI
/// views can inject them as @ObservedObject / @EnvironmentObject.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    /// Shared observable state that drives every view in the app.
    let appState = AppState()
    /// System-wide Now Playing poller — injected into the SwiftUI
    /// hierarchy as an `@EnvironmentObject`.
    let nowPlaying = NowPlayingService()

    private var notchWindowController: NotchWindowController?
    private var processMonitor: ProcessMonitor?
    private var socketServer: SocketServer?
    private var onboardingController: OnboardingWindowController?
    private var cancellables: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ask for banner permission up-front. Sounds still play if denied.
        NotificationService.shared.requestAuthorization()
        // Wire the service to the shared state so it can publish
        // in-notch completion toasts.
        NotificationService.shared.bind(appState: appState)

        // Settings window is lazy-loaded but needs a reference to
        // AppState for its form bindings.
        SettingsWindowController.shared.bind(appState: appState)

        // Start Sparkle, then trigger a background check. Sparkle
        // also runs its own scheduled checks based on
        // SUScheduledCheckInterval in Info.plist, so this is just
        // the first one — the gear icon picks up the badge
        // automatically via `UpdateService.shared.updateAvailable`.
        UpdateService.shared.start()
        UpdateService.shared.checkInBackgroundIfNeeded()

        // Start background services immediately — they are useful even
        // during onboarding (the socket server needs to be up before the
        // hook install step completes so the first agent invocation works).
        processMonitor = ProcessMonitor(appState: appState)
        processMonitor?.start()

        nowPlaying.start()

        do {
            let server = SocketServer(appState: appState)
            try server.start()
            socketServer = server
        } catch {
            NSLog("Vigil: failed to start socket server: \(error)")
        }

        // Keep the IOKit power assertion in sync with whichever
        // agents have the Keep-Awake flag on. Fires on any agent
        // list change: user toggling the flag, ProcessMonitor
        // discovering / removing processes, etc.
        appState.$agents
            .sink { agents in
                SleepAssertionService.shared.sync(with: agents)
            }
            .store(in: &cancellables)

        // Route the launch: first-run → onboarding, otherwise → the panel.
        if appState.hasCompletedOnboarding {
            // Self-heal hooks in case the running bundle path no longer
            // matches what onboarding wrote (e.g. user installed Vigil
            // to /Applications after a Debug build, or DerivedData was
            // wiped). Cheap when nothing's wrong.
            ClaudeHookManager.healIfNeeded()
            presentPanel()
        } else {
            presentOnboarding()
        }
    }

    // MARK: - Presentation

    private func presentOnboarding() {
        let controller = OnboardingWindowController(appState: appState)
        controller.onFinished = { [weak self] in
            self?.onboardingController = nil
            self?.presentPanel()
        }
        controller.show()
        onboardingController = controller
    }

    /// Bring up the notch overlay pill. On notched Macs the pill maps to
    /// the physical notch; on non-notched Macs `NotchDetector` returns a
    /// synthetic 200-pt pill centered at the top of the menu bar, so the
    /// same code path covers both cases.
    private func presentPanel() {
        notchWindowController = NotchWindowController(
            appState: appState,
            nowPlaying: nowPlaying
        )
        notchWindowController?.show()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Never terminate just because a window closed — we are a persistent
        // background UI, not a document-based app.
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Release any socket handlers suspended on a pending permission
        // prompt. Deny is the safe default — the user quit before
        // deciding, which we read as "don't approve." Otherwise the
        // `vigil-hook` processes would hang on a socket that's gone.
        PermissionResolver.shared.denyAll()
    }
}
