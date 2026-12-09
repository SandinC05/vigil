import Foundation
import Combine
import Sparkle

/// Update orchestration on top of Sparkle 2.
///
/// Sparkle does the heavy lifting: it polls the appcast hosted at
/// `SUFeedURL` (configured in Info.plist), verifies each release's
/// EdDSA signature against `SUPublicEDKey`, and runs the install +
/// relaunch flow with its native UI. We keep this thin wrapper so:
///
///   * Settings can read `@Published` state to render the status
///     line and the gear-icon update badge without owning Sparkle
///     internals.
///   * "Check for updates" in Settings is a single method call.
///   * The startup throttle (don't check more than once per 6 hours
///     across relaunches) lives in one place.
///
/// Sparkle is the source of truth for "is there an update right
/// now" — we mirror its delegate callbacks into Combine publishers
/// the SwiftUI views observe.
@MainActor
final class UpdateService: NSObject, ObservableObject {
    static let shared = UpdateService()

    /// Raw version string of the newest update Sparkle has found.
    /// nil when up-to-date (or when no check has run yet).
    @Published private(set) var latestVersion: String?
    /// Direct DMG URL — exposed so Settings can offer a manual
    /// "Download" fallback for users who'd rather grab the file
    /// themselves than let Sparkle handle install.
    @Published private(set) var downloadURL: URL?
    @Published private(set) var releaseNotes: String?
    @Published private(set) var lastChecked: Date?
    @Published private(set) var isChecking: Bool = false
    @Published private(set) var lastError: String?

    /// True when Sparkle has surfaced a strictly-newer version.
    var updateAvailable: Bool {
        guard let latest = latestVersion else { return false }
        return latest.compare(Self.currentVersion, options: .numeric) == .orderedDescending
    }

    /// Running app version, pulled from Info.plist.
    static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    /// Sparkle's standard controller. `startingUpdater: false` so
    /// the polling doesn't kick off until we explicitly call
    /// `start()` from AppDelegate — keeps launch-time ordering
    /// predictable (we want services bound first).
    private var controller: SPUStandardUpdaterController!

    override private init() {
        super.init()
        controller = SPUStandardUpdaterController(
            startingUpdater: false,
            updaterDelegate: self,
            userDriverDelegate: nil
        )

        // Restore last-checked timestamp so the Settings UI can
        // show "Last checked 2 hours ago" across relaunches.
        if let t = UserDefaults.standard.object(forKey: Keys.lastChecked) as? Date {
            self.lastChecked = t
        }
    }

    /// Start the Sparkle updater. Called once from AppDelegate
    /// after services have been bound.
    func start() {
        controller.startUpdater()
    }

    /// Background-friendly check; respects Sparkle's own scheduled
    /// polling so we don't double-fire on launch. The 6-hour
    /// throttle is kept for the "open the app, click Check"
    /// flow rather than the automatic background loop, which
    /// Sparkle paces itself via `SUScheduledCheckInterval`.
    func checkInBackgroundIfNeeded() {
        if let last = lastChecked, Date().timeIntervalSince(last) < 6 * 60 * 60 {
            return
        }
        check(userInitiated: false)
    }

    /// Manual check — always runs. Bound to the "Check for
    /// Updates" button in Settings. User-initiated checks let
    /// Sparkle pop its native "you're up to date" alert.
    func check(userInitiated: Bool = true) {
        guard !isChecking else { return }
        isChecking = true
        lastError = nil
        if userInitiated {
            controller.checkForUpdates(nil)
        } else {
            controller.updater.checkForUpdatesInBackground()
        }
    }

    // Sparkle's async Task-friendly wrapper for the Settings view.
    // SettingsView calls `Task { await updates.check() }` — keep
    // that shape so the migration to Sparkle is a transparent swap.
    func check() async {
        check(userInitiated: true)
    }

    private enum Keys {
        static let lastChecked = "vigil.update.lastChecked"
    }
}

// MARK: - SPUUpdaterDelegate

extension UpdateService: SPUUpdaterDelegate {
    /// Sparkle found a valid item in the appcast that's newer than
    /// the running app. Mirror the info into our @Published state
    /// so the gear-icon update badge lights up and Settings can
    /// show the version banner.
    nonisolated func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        let version = item.displayVersionString
        let urlString = item.fileURL?.absoluteString
        let notes = item.itemDescription
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.latestVersion = version
            if let urlString { self.downloadURL = URL(string: urlString) }
            self.releaseNotes = notes
            self.recordChecked()
        }
    }

    /// Sparkle finished a check and the running app is the latest.
    /// Clear any stale "update available" badge state.
    nonisolated func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.latestVersion = nil
            self.downloadURL = nil
            self.releaseNotes = nil
            self.recordChecked()
        }
    }

    /// Surfaced when the check itself fails (network, malformed
    /// appcast, signature mismatch). Sparkle still ends the cycle
    /// via `didFinishUpdateCycleFor:` below, so this is just for
    /// the error message.
    nonisolated func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor [weak self] in
            self?.lastError = message
        }
    }

    /// Always called at the end of an update cycle, success or
    /// failure. Flips `isChecking` off so the spinner in Settings
    /// goes away.
    nonisolated func updater(
        _ updater: SPUUpdater,
        didFinishUpdateCycleFor updateCheck: SPUUpdateCheck,
        error: Error?
    ) {
        let errMessage = error?.localizedDescription
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isChecking = false
            if let errMessage {
                self.lastError = errMessage
            }
        }
    }

    @MainActor
    private func recordChecked() {
        lastChecked = Date()
        UserDefaults.standard.set(lastChecked, forKey: Keys.lastChecked)
    }
}
