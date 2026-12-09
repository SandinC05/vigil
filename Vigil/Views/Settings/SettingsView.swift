import SwiftUI
import AppKit

/// Preferences window content. Native-macOS-looking form; every
/// visible string goes through `LocalizationService` so the picker
/// at the top re-renders the whole window when the user switches.
struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var loc: LocalizationService
    @EnvironmentObject private var updates: UpdateService

    @State private var launchAtLogin: Bool = LoginItemService.isEnabled
    @State private var hooksStatus: String = ""

    var body: some View {
        Form {
            Section {
                Toggle(loc.t(.settings_launchAtLogin), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { value in
                        LoginItemService.setEnabled(value)
                        launchAtLogin = LoginItemService.isEnabled
                    }

                if LoginItemService.requiresApproval {
                    Text(loc.t(.settings_approveInSettings))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Picker(loc.t(.settings_defaultMode), selection: $appState.mode) {
                    ForEach(VigilMode.allCases, id: \.self) { mode in
                        Text(loc.t(mode.localizationKey)).tag(mode)
                    }
                }

                // Explicit Binding rather than `$loc.language` to
                // be defensive about the ObservedObject key-path
                // projection firing the publisher correctly across
                // the window boundary.
                Picker(loc.t(.settings_language), selection: Binding(
                    get: { loc.language },
                    set: { loc.language = $0 }
                )) {
                    ForEach(Language.allCases) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }

                Toggle(loc.t(.settings_muteSounds), isOn: $appState.muteSounds)
                Toggle(loc.t(.settings_showNowPlaying), isOn: $appState.showNowPlaying)
            } header: {
                Text(loc.t(.settings_general))
            }

            Section {
                Toggle(
                    loc.t(.settings_interceptQuestions),
                    isOn: $appState.interceptQuestions
                )
                Text(loc.t(.settings_interceptQuestions_footer))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                Toggle(
                    loc.t(.settings_interceptPermissions),
                    isOn: $appState.interceptPermissions
                )
                Text(loc.t(.settings_interceptPermissions_footer))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                Toggle(
                    loc.t(.settings_showCompletionToast),
                    isOn: $appState.showCompletionToast
                )

                // Timeout shown as Stepper so the user can pick a value
                // without typing — 30s..600s in 30s increments covers
                // the useful range (under Claude Code's tool timeout
                // ceiling).
                Stepper(
                    "\(loc.t(.settings_questionTimeout)): \(appState.questionTimeoutSeconds)",
                    value: $appState.questionTimeoutSeconds,
                    in: 30...600,
                    step: 30
                )
                .disabled(!appState.interceptQuestions)
                Text(loc.t(.settings_questionTimeout_footer))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } header: {
                Text(loc.t(.settings_featuresSection))
            }

            Section {
                HStack {
                    Button(loc.t(.settings_reinstallHooks), action: reinstallHooks)
                    if !hooksStatus.isEmpty {
                        Text(hooksStatus)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Button(loc.t(.settings_resetOnboarding), action: resetOnboarding)
            } header: {
                Text(loc.t(.settings_hooksSection))
            } footer: {
                Text(loc.t(.settings_hooksFooter))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Section {
                updatesBody
            } header: {
                Text(loc.t(.settings_updates_section))
            }

            Section {
                HStack {
                    Text(loc.t(.settings_version))
                    Spacer()
                    Text(versionString).foregroundStyle(.secondary)
                }
                Button(loc.t(.settings_quit), role: .destructive, action: quitApp)
            } header: {
                Text(loc.t(.settings_about))
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 760)
    }

    // MARK: - Updates section

    @ViewBuilder
    private var updatesBody: some View {
        HStack(alignment: .center, spacing: 10) {
            updateStatusText
            Spacer()
            if updates.updateAvailable, let url = updates.downloadURL {
                Button(loc.t(.settings_updates_download)) {
                    NSWorkspace.shared.open(url)
                }
                .controlSize(.small)
            }
            Button(
                action: {
                    Task { await updates.check() }
                },
                label: {
                    if updates.isChecking {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Text(loc.t(.settings_updates_check))
                    }
                }
            )
            .disabled(updates.isChecking)
            .controlSize(.small)
        }

        if let last = updates.lastChecked {
            Text(loc.t(.settings_updates_lastChecked, relativeTime(last)))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var updateStatusText: some View {
        if let error = updates.lastError {
            Text(loc.t(.settings_updates_error, error))
                .font(.system(size: 11))
                .foregroundStyle(.red)
                .lineLimit(2)
        } else if updates.isChecking {
            Text(loc.t(.settings_updates_checking))
                .foregroundStyle(.secondary)
        } else if updates.updateAvailable, let latest = updates.latestVersion {
            Text(loc.t(.settings_updates_available, latest))
                .foregroundStyle(.primary)
        } else if updates.latestVersion != nil {
            Text(loc.t(.settings_updates_upToDate))
                .foregroundStyle(.secondary)
        } else {
            // No check yet — first launch, endpoint never hit.
            Text(loc.t(.settings_updates_upToDate))
                .foregroundStyle(.secondary)
                .opacity(0.6)
        }
    }

    private func relativeTime(_ date: Date) -> String {
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .abbreviated
        return fmt.localizedString(for: date, relativeTo: Date())
    }

    // MARK: - Actions

    private func reinstallHooks() {
        guard let binaryPath = Bundle.main.path(
            forResource: "vigil-hook",
            ofType: nil,
            inDirectory: "Helpers"
        ) else {
            hooksStatus = loc.t(.settings_hooks_notFound)
            return
        }
        do {
            try ClaudeHookManager.install(binaryPath: binaryPath)
            hooksStatus = loc.t(.settings_hooks_installed)
        } catch {
            hooksStatus = loc.t(.settings_hooks_error, error.localizedDescription)
        }
    }

    private func resetOnboarding() {
        appState.hasCompletedOnboarding = false
    }

    private func quitApp() {
        NSApp.terminate(nil)
    }

    private var versionString: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }
}
