import SwiftUI

/// The two small status labels that sit inside the expanded pill's top
/// strip, flanking the physical notch cutout on either side.
///
/// Layout:
/// ```
///   [ ~24k tokens ]    [====notch====]    [ 7 sessions ]
///   └─── left ────┘    └── fixed gap ─┘   └─── right ───┘
/// ```
///
/// The notch gap is pinned to exactly `notchWidth` so the two side
/// sections expand symmetrically to fill whatever remains of the
/// expanded pill's width. Each label hugs the inner edge (closer to
/// the notch) via `alignment: .trailing` / `.leading`, so they read
/// as "orbiting" the notch instead of being pushed to the outer edges.
struct NotchSideLabels: View {
    @EnvironmentObject private var appState: AppState

    /// Width of the physical notch (or synthetic pill on non-notched
    /// Macs). Used to reserve the center gap so the labels never
    /// overlap the hardware cutout.
    let notchWidth: CGFloat
    /// Height of the top strip. Matches `pillSize.height`.
    let notchHeight: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            Text(tokensLabel)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 10)

            // Reserve the exact notch width so the physical cutout is
            // never covered by text.
            Color.clear.frame(width: notchWidth)

            Text(sessionsLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 10)
        }
        .font(.system(size: 10, weight: .medium))
        .monospacedDigit()
        .foregroundStyle(.white.opacity(0.45))
        .frame(height: notchHeight)
        .allowsHitTesting(false)
    }

    // MARK: - Label formatting

    /// Rough tokens estimate with a leading `~` to make it clear the
    /// number is approximate (we derive it from PostToolUse events, not
    /// a real API metric).
    private var tokensLabel: String {
        let t = appState.dailyStats.estimatedTokens
        if t == 0 { return "— tokens" }
        if t < 1_000 { return "~\(t) tokens" }
        if t < 10_000 {
            return String(format: "~%.1fk tokens", Double(t) / 1_000)
        }
        if t < 1_000_000 { return "~\(t / 1_000)k tokens" }
        return String(format: "~%.1fM tokens", Double(t) / 1_000_000)
    }

    private var sessionsLabel: String {
        let n = appState.dailyStats.sessions
        if n == 0 { return "no sessions" }
        return n == 1 ? "1 session" : "\(n) sessions"
    }
}
