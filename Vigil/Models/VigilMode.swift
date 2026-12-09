import SwiftUI

/// The three auto-approval modes the user can toggle from the panel.
///
/// The mode is the single source of truth that the `PermissionEvaluator`
/// consults whenever Claude Code asks for permission via a hook.
enum VigilMode: String, CaseIterable, Identifiable, Codable {
    /// Nothing is auto-approved — every permission request surfaces in the UI.
    case off

    /// Everything is auto-approved EXCEPT destructive commands
    /// (rm, delete, drop, format, …).
    case guardMode

    /// Absolutely everything is auto-approved.
    case full

    var id: String { rawValue }

    /// Short user-facing label shown on the panel toggle.
    var title: String {
        switch self {
        case .off:        return "VIGIL OFF"
        case .guardMode:  return "VIGIL GUARD"
        case .full:       return "VIGIL FULL"
        }
    }

    /// Natural-case one-word label used by the inline header chip.
    /// Reads like a regular macOS control instead of a branded toggle.
    /// Fallback only — localized call sites should go through
    /// `localizationKey` + `LocalizationService.t`.
    var shortTitle: String {
        switch self {
        case .off:        return "Off"
        case .guardMode:  return "Guard"
        case .full:       return "Full"
        }
    }

    /// Localization key for the mode's short label — used by views
    /// that have access to `LocalizationService` to pick the
    /// user-language version.
    var localizationKey: L {
        switch self {
        case .off:        return .mode_off_short
        case .guardMode:  return .mode_guard_short
        case .full:       return .mode_full_short
        }
    }

    var summaryKey: L {
        switch self {
        case .off:        return .mode_off_summary
        case .guardMode:  return .mode_guard_summary
        case .full:       return .mode_full_summary
        }
    }

    /// Emoji-style indicator used in the collapsed notch view.
    var indicator: String {
        switch self {
        case .off:        return "🔴"
        case .guardMode:  return "🟡"
        case .full:       return "🟢"
        }
    }

    /// Accent color used by SwiftUI views to theme the mode pill.
    var tint: Color {
        switch self {
        case .off:        return .red
        case .guardMode:  return .yellow
        case .full:       return .green
        }
    }

    /// One-line explanation for tooltips / accessibility.
    var summary: String {
        switch self {
        case .off:       return "Manual approval for everything."
        case .guardMode: return "Auto-approve except destructive commands."
        case .full:      return "Auto-approve absolutely everything."
        }
    }

    /// Next mode in the cycle, used by the inline header chip's click
    /// handler so the user can rotate off → guard → full → off → …
    var next: VigilMode {
        switch self {
        case .off:       return .guardMode
        case .guardMode: return .full
        case .full:      return .off
        }
    }
}
