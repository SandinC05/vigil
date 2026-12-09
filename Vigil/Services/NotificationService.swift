import Foundation
import AppKit
import UserNotifications

/// Central dispatcher for the feedback signals Vigil fires on
/// significant events. Despite the name it has **stopped** posting
/// system (UNUserNotification) banners for agent-finish events —
/// those now render as compact toasts inside the notch itself, which
/// is visually consistent with the rest of the UX. The banner path
/// is still used for `guardDidDeny` because a blocked command is a
/// negative signal the user may miss if Vigil isn't in view.
///
/// Singleton because AppKit / UNUserNotificationCenter are already
/// process-global, and giving this a single owner keeps call sites
/// tidy. `bind(appState:)` wires in the shared state once from
/// `AppDelegate` so notch toasts can be published from any thread
/// via this entry point.
@MainActor
final class NotificationService {

    static let shared = NotificationService()
    private init() {}

    private var authorized = false
    private weak var appState: AppState?

    /// Hook the service up to the shared `AppState`. Call from
    /// `AppDelegate.applicationDidFinishLaunching` after the state
    /// is constructed.
    func bind(appState: AppState) {
        self.appState = appState
    }

    /// Called once from AppDelegate to ask the user for banner
    /// permission. We don't block on this — if the user declines we
    /// still play sounds and still show in-notch toasts.
    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound]
        ) { [weak self] granted, _ in
            Task { @MainActor in self?.authorized = granted }
        }
    }

    /// Agent finished a task. Plays the chime and surfaces an
    /// in-notch "✓ <agent> · Completed" toast (clickable — jumps to
    /// the terminal tab). No system banner.
    ///
    /// The 7-second auto-dismiss lives in `NotchOverlayView`
    /// instead of here — it needs access to the hover controller
    /// so it can `forceClose()` the pill *before* clearing
    /// `activeCompletion`. Without the forceClose, when the toast
    /// clears the panel briefly renders the normal Vigil content
    /// behind it during the close animation.
    func agentDidFinish(agent: Agent) {
        if appState?.muteSounds != true {
            ChipTuneSynth.shared.playFinishJingle()
        }
        guard let appState else { return }
        // Respect the user's "show completion toast" toggle — the
        // chime above is gated separately by `muteSounds` so the
        // user can silence the visual without losing the audio cue
        // (or vice versa).
        guard appState.showCompletionToast else { return }

        appState.activeCompletion = AgentCompletion(
            agentTitle: agent.title,
            agentKind: agent.kind,
            pid: agent.pid,
            terminalHost: agent.terminalHost
        )
    }

    /// Called when GUARD mode blocks a destructive request. Still
    /// posts a system banner here because a blocked command is a
    /// negative-surface signal that the user likely isn't expecting;
    /// unlike a "done!" chime, they benefit from the extra weight.
    func guardDidDeny(request: PermissionRequest) {
        if appState?.muteSounds != true {
            ChipTuneSynth.shared.playDenyBuzz()
        }
        postBanner(
            title: LocalizationService.shared.t(.guard_banner_title),
            body: request.command ?? request.toolName
        )
    }

    // MARK: - Banners

    private func postBanner(title: String, body: String) {
        guard authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = nil // we handle sound via NSSound for finer control

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil // deliver immediately
        )
        UNUserNotificationCenter.current().add(request)
    }
}
