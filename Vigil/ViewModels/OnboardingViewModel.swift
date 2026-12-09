import Foundation
import SwiftUI

/// Drives the 5-step first-run flow.
///
/// Each step corresponds to one choice:
///   1. `.welcome`   — animated brand moment, nothing to pick.
///   2. `.language`  — localization preference.
///   3. `.mode`      — default `VigilMode` (Off / Guard / Full).
///   4. `.autostart` — SMAppService launch-at-login toggle.
///   5. `.install`   — writes Vigil's hooks to `~/.claude/settings.json`
///                     and finishes. Has its own `InstallState`
///                     sub-state (idle → installing → installed / failed).
///
/// All picked values are buffered in the view model and only
/// committed when the user taps "Install & Finish" on the last step.
/// That way pressing Back on step 3 and changing the mode doesn't
/// leave a half-written preference behind if the user quits mid-flow.
@MainActor
final class OnboardingViewModel: ObservableObject {

    enum Step: Int, Equatable, CaseIterable {
        case welcome = 0
        case language
        case mode
        case autostart
        case install

        /// 0-based index used by the progress dots.
        var index: Int { rawValue }
        /// Total number of steps, for the progress indicator.
        static var total: Int { Step.allCases.count }
    }

    enum InstallState: Equatable {
        case idle
        case installing
        case installed
        case failed(message: String)
    }

    @Published var step: Step = .welcome
    @Published var installState: InstallState = .idle

    /// Buffered selections. Committed to `AppState` /
    /// `LocalizationService` / `LoginItemService` only when the
    /// user finishes the flow.
    @Published var pickedMode: VigilMode = .guardMode
    @Published var pickedLaunchAtLogin: Bool = true
    // Language is applied live — the whole onboarding UI should
    // switch the instant the user picks one, so we write it
    // straight to `LocalizationService` from the view.

    /// Invoked by AppDelegate when the flow is over.
    var onFinish: (() -> Void)?

    // MARK: - Navigation

    func next() {
        guard let nextStep = Step(rawValue: step.rawValue + 1) else { return }
        withAnimation(.smooth(duration: 0.28)) {
            step = nextStep
        }
    }

    func back() {
        guard let prevStep = Step(rawValue: step.rawValue - 1) else { return }
        withAnimation(.smooth(duration: 0.28)) {
            step = prevStep
        }
    }

    // MARK: - Apply choices + install

    /// Write the buffered selections to their respective services
    /// and kick off the hook install. Called by the view when the
    /// user taps the final CTA on the install step.
    func commitAndInstall(appState: AppState) {
        appState.mode = pickedMode
        LoginItemService.setEnabled(pickedLaunchAtLogin)
        installState = .installing
        Task { await performInstall() }
    }

    func retryInstall() {
        installState = .installing
        Task { await performInstall() }
    }

    func finish() {
        onFinish?()
    }

    // MARK: - Private

    private func performInstall() async {
        guard let binaryPath = Self.resolveHookBinaryPath() else {
            installState = .failed(message: "vigil-hook binary is missing from the app bundle. Rebuild the project and try again.")
            return
        }

        let result: Result<Void, Error> = await Task.detached {
            do {
                try ClaudeHookManager.install(binaryPath: binaryPath)
                return .success(())
            } catch {
                return .failure(error)
            }
        }.value

        switch result {
        case .success:
            installState = .installed
            // Close the window a beat after the check appears — gives
            // the user's eyes a moment to register the success state
            // before the window disappears.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 800_000_000)
                onFinish?()
            }
        case .failure(let error):
            installState = .failed(message: error.localizedDescription)
        }
    }

    /// Resolves the absolute path of the `vigil-hook` binary inside
    /// the running app bundle.
    static func resolveHookBinaryPath() -> String? {
        if let url = Bundle.main.url(
            forResource: "vigil-hook",
            withExtension: nil,
            subdirectory: "Helpers"
        ), FileManager.default.isExecutableFile(atPath: url.path) {
            return url.path
        }
        if let url = Bundle.main.url(forResource: "vigil-hook", withExtension: nil),
           FileManager.default.isExecutableFile(atPath: url.path) {
            return url.path
        }
        return nil
    }
}
