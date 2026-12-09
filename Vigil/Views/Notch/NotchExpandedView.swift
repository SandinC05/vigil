//
//  NotchExpandedView.swift
//  Vigil
//
//  Visual design adapted from DynamicNotchKit by Kai Azim (MIT, © 2025).
//

import SwiftUI

/// The drop-down panel shown when the user hovers the pill.
///
/// Layout:
/// ```
///   ┌────────────────────────────────────────────────┐
///   │ ● VIGIL  ◉ MODE_CHIP          4 AGENTS          │   header
///   │ ─────────────────────────────────────────────── │
///   │ [icon] title                     [pills]   27s  │   agent rows
///   │ [icon] title                     [pills]    1m  │
///   │ ...                                              │
///   └────────────────────────────────────────────────┘
/// ```
///
/// The mode toggle lives *inline* in the header (compact chip) instead
/// of as a footer — frees a row of vertical space and makes the active
/// mode visible without scanning past the agent list.
struct NotchExpandedView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var nowPlaying: NowPlayingService
    @EnvironmentObject private var loc: LocalizationService
    @ObservedObject private var updates = UpdateService.shared

    var body: some View {
        ZStack(alignment: .top) {
            ambientHighlight

            VStack(alignment: .leading, spacing: 0) {
                // Pending prompts take over the panel. Questions
                // (AskUserQuestion) win over permission requests when
                // both happen to be queued — picking an option
                // generally unblocks the model faster than an
                // Allow/Deny diff review, and the two rarely coexist
                // in practice anyway. The keep-awake picker is a
                // user-initiated mini-sheet, so it displaces the
                // normal agent list but yields to either prompt
                // type if one arrives mid-picker.
                if let head = appState.pendingQuestions.first {
                    QuestionRequestView(request: head)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                } else if let head = appState.pendingRequests.first {
                    PermissionRequestView(request: head)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                } else if let pickerID = appState.keepAwakePickerAgentID,
                          let agent = appState.agents.first(where: { $0.id == pickerID }) {
                    KeepAwakePickerView(agent: agent)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                } else {
                    header
                        // Horizontal padding matches the permission
                        // panel (20pt) so the normal expanded island
                        // has the same breathing room against the
                        // pill's curved sides.
                        .padding(.horizontal, PillPadding.horizontal)
                        .padding(.top, 10)
                        .padding(.bottom, 10)

                    sectionDivider

                    agentSection

                    // Now Playing mini player — only visible when
                    // there's active music *and* the user hasn't
                    // disabled the integration in Settings.
                    if appState.showNowPlaying && nowPlaying.hasNowPlaying {
                        sectionDivider
                        NowPlayingView()
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
            }
            .animation(.smooth(duration: 0.28), value: appState.pendingRequests.first?.id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white)
    }

    // MARK: - Ambient highlight

    /// Very subtle top-down gradient, `white 0.035 → clear`, that mimics
    /// the "glint" of light across Control Center's dark material. Kept
    /// tight enough that it reads as polish, not decoration.
    private var ambientHighlight: some View {
        LinearGradient(
            colors: [
                Color.white.opacity(0.035),
                Color.clear
            ],
            startPoint: .top,
            endPoint: .center
        )
        .allowsHitTesting(false)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(loc.t(.notch_brand))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)

            ModeChipView()

            Spacer()

            Text(headerBadge)
                .font(.system(size: 11, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.45))

            settingsButton
        }
    }

    /// Small gear that opens the preferences window. Lives in the
    /// header next to the agent count — it's already the natural
    /// "app-chrome" corner of the panel. Small colored dot overlaid
    /// when an update is available so the user has an always-visible
    /// nudge to open Settings.
    private var settingsButton: some View {
        Button {
            SettingsWindowController.shared.show()
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.white.opacity(0.07))
                )
                .overlay(alignment: .topTrailing) {
                    if updates.updateAvailable {
                        Circle()
                            .fill(Color(red: 0.30, green: 1.0, blue: 0.59))
                            .frame(width: 6, height: 6)
                            .overlay(
                                Circle()
                                    .stroke(Color.black.opacity(0.4), lineWidth: 0.5)
                            )
                            .offset(x: 2, y: -2)
                    }
                }
        }
        .buttonStyle(.plain)
        .help(loc.t(.notch_settings_tooltip))
    }

    private var headerBadge: String {
        if appState.agents.isEmpty { return loc.t(.notch_idle) }
        return loc.t(
            count: appState.agents.count,
            singular: .notch_agentsSingular,
            plural: .notch_agentsPlural
        )
    }

    // MARK: - Dividers

    private var sectionDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.07))
            .frame(height: 0.5)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.04))
            .frame(height: 0.5)
            .padding(.leading, PillPadding.rowDividerLeading)
            .padding(.trailing, PillPadding.rowDividerTrailing)
    }

    // MARK: - Agent section

    @ViewBuilder
    private var agentSection: some View {
        if appState.agents.isEmpty {
            emptyState
                .padding(.horizontal, PillPadding.horizontal)
                .padding(.vertical, 18)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    let agents = appState.agents
                    ForEach(Array(agents.enumerated()), id: \.element.id) { index, agent in
                        AgentRowView(agent: agent)
                        if index < agents.count - 1 {
                            rowDivider
                        }
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 8)
            }
            // Caps the visible list at roughly 4 rows (~45pt each with
            // live activity lines). Anything beyond scrolls under the
            // bottom fade mask — keeps the panel short even when the
            // user has many agents running.
            .frame(maxHeight: 180)
            .mask(scrollFadeMask)
        }
    }

    /// A vertical mask that fades the last ~18pt of the scroll view into
    /// transparency. Gives a continuous "more below" cue without the
    /// macOS scroll indicator, and stays quiet when the content is short.
    private var scrollFadeMask: some View {
        VStack(spacing: 0) {
            Rectangle().fill(.black)
            LinearGradient(
                colors: [.black, .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 18)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 7) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 20, weight: .light))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.white.opacity(0.32))

            Text(loc.t(.notch_noAgents_title))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))

            Text(loc.t(.notch_noAgents_body))
                .font(.system(size: 10, weight: .regular, design: .rounded))
                .foregroundStyle(.white.opacity(0.38))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}
