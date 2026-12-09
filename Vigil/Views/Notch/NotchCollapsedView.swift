import SwiftUI

/// The compact pill view — content sits on either side of the physical
/// notch, never behind it.
///
/// Layout:
/// ```
/// [● ... N]  ═══ NOTCH GAP ═══  [♫]
/// └─left──┘  └──fixed width──┘  └r─┘
/// ```
///
/// The notch gap is a `Color.clear.frame(width: notchWidth)` — a fixed
/// spacer, NOT a flexible SwiftUI `Spacer()`. This guarantees that
/// regardless of pill width, screen size, or notch dimensions, no
/// content ever overlaps the hardware cutout.
struct NotchCollapsedView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var nowPlaying: NowPlayingService

    /// Width of the physical notch (or synthetic pill on non-notched
    /// Macs). Passed from `NotchOverlayView` which owns the metrics.
    let notchWidth: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            // Left of notch: mode indicator + agent count.
            HStack(spacing: 6) {
                indicator

                if !appState.agents.isEmpty {
                    Text("\(appState.agents.count)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)

            // Exact notch gap — content on either side never goes behind
            // the hardware cutout.
            Color.clear
                .frame(width: notchWidth)

            // Right of notch: album art (or music note fallback).
            HStack(spacing: 0) {
                if nowPlaying.hasNowPlaying {
                    nowPlayingIcon
                        .transition(.opacity.combined(with: .scale(scale: 0.6)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    @ViewBuilder
    private var indicator: some View {
        if hasWorkingAgent {
            PulseDot(color: appState.mode.tint, size: 6)
        } else {
            Circle()
                .fill(appState.mode.tint)
                .frame(width: 6, height: 6)
                .shadow(color: appState.mode.tint.opacity(0.65), radius: 3)
        }
    }

    /// Album art as a tiny rounded square, or a music note fallback.
    @ViewBuilder
    private var nowPlayingIcon: some View {
        if let art = nowPlaying.artwork {
            Image(nsImage: art)
                .resizable()
                .scaledToFill()
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
        } else {
            Image(systemName: "music.note")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.pink.opacity(0.85))
        }
    }

    private var hasWorkingAgent: Bool {
        appState.agents.contains { agent in
            if case .working = agent.status { return true }
            return false
        }
    }
}
