import Foundation

/// How aggressively an agent should keep the Mac awake while it's
/// running. Chosen by the user per-agent via the cup menu; drives
/// `SleepAssertionService`.
///
/// The design intentionally ties most modes to the agent's process
/// lifetime — if claude exits, there's rarely a reason to keep the
/// Mac awake forever. `gracePeriod` covers the most important user
/// concern ("I don't want my Mac to sleep the instant claude
/// finishes"); `untilStopped` is the escape hatch for long,
/// multi-session workflows where the user wants to handle it
/// manually.
enum KeepAwakeMode: Equatable, Hashable {
    /// No assertion contribution. Default.
    case off
    /// Assertion held only while the agent process is alive.
    /// Released the instant it disappears from `appState.agents`.
    case whileRunning
    /// Assertion held while the agent is alive, and for an additional
    /// `seconds` after the process exits. Covers the "let me review
    /// the output / queue another task before the Mac dozes off"
    /// case that plain `whileRunning` would miss.
    case gracePeriod(seconds: TimeInterval)
    /// Assertion held until the user explicitly turns it off, even
    /// if the agent process exits.
    case untilStopped

    /// Human-friendly label for the menu entry / tooltip.
    var label: String {
        switch self {
        case .off:                     return "Off"
        case .whileRunning:            return "While running"
        case .gracePeriod(let secs):
            if secs < 3600 {
                return "+\(Int(secs / 60)) min"
            }
            let hours = Int(secs / 3600)
            return hours == 1 ? "+1 hour" : "+\(hours) hours"
        case .untilStopped:            return "Until I stop"
        }
    }

    /// Whether the mode contributes to the power assertion. Used by
    /// the row to decide if the cup icon should be filled / tinted.
    var isActive: Bool {
        self != .off
    }
}
