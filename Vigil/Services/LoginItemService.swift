import Foundation
import ServiceManagement

/// Thin wrapper around `SMAppService.mainApp` that keeps the
/// "launch at login" preference in sync with the OS.
///
/// Uses the modern `ServiceManagement` API (macOS 13+), which
/// registers the current app bundle as a login item without
/// needing a helper bundle or a separate launch agent. The
/// registration is tied to the app's bundle identifier; uninstalls
/// (moving the app to the Trash) drop the login item automatically.
///
/// The user interacts with this through the Settings window
/// toggle; we surface `isEnabled` as a computed property and
/// tolerate API failures gracefully (log, don't crash) so the
/// Settings UI stays responsive if something goes wrong.
@MainActor
enum LoginItemService {

    /// True when the app is registered to launch at login. Reads
    /// the real system state each time, so a user removing Vigil
    /// from System Settings → General → Login Items is reflected
    /// the next time the user opens our Settings window.
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// True when the user has explicitly approved launch-at-login
    /// via a system prompt (or implicitly by registering without
    /// hitting the approval path). Used to tell the user they may
    /// need to visit System Settings if registration is pending
    /// approval.
    static var requiresApproval: Bool {
        SMAppService.mainApp.status == .requiresApproval
    }

    /// Register or unregister the app as a login item. Failures
    /// are logged but don't throw; the Settings UI should re-read
    /// `isEnabled` after calling to reflect the actual state.
    static func setEnabled(_ enabled: Bool) {
        let service = SMAppService.mainApp
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            NSLog("Vigil: SMAppService.\(enabled ? "register" : "unregister") failed: \(error)")
        }
    }
}
