import Foundation
import Combine

/// App-wide observable state.
///
/// Every view that needs to react to runtime changes observes this object.
/// It is owned by `AppDelegate` and injected downward. Kept intentionally
/// small — domain logic lives in services, not here.
@MainActor
final class AppState: ObservableObject {

    /// Currently selected auto-approval mode. Persisted to UserDefaults so
    /// the choice survives relaunches.
    @Published var mode: VigilMode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: Keys.mode)
        }
    }

    /// True once the user has completed (or skipped) the first-run flow.
    /// Drives whether AppDelegate shows the onboarding window or the notch.
    @Published var hasCompletedOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(hasCompletedOnboarding, forKey: Keys.onboarding)
        }
    }

    /// Agents currently being tracked by the process monitor + hook server.
    @Published var agents: [Agent] = []

    /// Transient flash type used to decorate the pill when an important
    /// event fires (agent finished, GUARD denied a destructive command).
    /// `NotchOverlayView` observes this and pulses a colored halo on the
    /// pill; the value auto-clears after a short moment.
    @Published var pillFlash: PillFlash?

    /// Counters shown in the top-strip side labels (tokens & sessions).
    /// Rolled over at midnight so the day's work stays in-view.
    @Published var dailyStats: DailyStats = DailyStats()

    /// The most recent decisions made by the evaluator — shown as a short
    /// activity log in the expanded panel.
    @Published var recentDecisions: [DecisionLogEntry] = []

    /// Permission requests waiting for the user to approve or deny.
    ///
    /// Populated by `SocketServer` when the evaluator returns `.ask` (in
    /// OFF mode). The expanded notch panel shows the head of the queue
    /// with a diff preview and Allow/Deny buttons. When the user
    /// resolves it, `PermissionResolver` is called to resume the socket
    /// handler's continuation with the decision and pop the queue.
    @Published var pendingRequests: [PermissionRequest] = []

    /// Brief post-click confirmation state — "✓ Approved" / "✕ Denied"
    /// — shown after the user resolves a pending request and before
    /// the request is removed from the queue. The overlay renders a
    /// small compact pill when this is set, instead of the full
    /// expanded panel; keeping it at the app-state level (rather than
    /// a `@State` inside the request view) lets `NotchOverlayView`
    /// observe it and size the pill compactly.
    @Published var activeResolution: ResolvedDecision?

    /// AskUserQuestion prompts waiting for the user to pick an option.
    /// Populated by `SocketServer` when a `type:"question"` wire
    /// message arrives (vigil-hook intercepts `AskUserQuestion` at the
    /// PreToolUse hook). Head-of-queue drives the notch panel.
    @Published var pendingQuestions: [QuestionRequest] = []

    /// Mirrors `activeResolution` but for an answered question — the
    /// panel shows a compact "✓ <label>" confirmation for a beat
    /// before the question is removed from the queue.
    @Published var activeQuestionResolution: ResolvedQuestion?

    /// When set, the notch's expanded panel replaces the normal
    /// agent list with the keep-awake picker scoped to this agent.
    /// Rendered inline rather than in a SwiftUI `.popover` because
    /// our NSPanel is non-activating — popovers attached to it lose
    /// focus instantly and auto-dismiss, and the cursor moving to
    /// the popover collapses the pill underneath. Keeping the
    /// picker inside the panel sidesteps both problems and matches
    /// how permission / question prompts take over the panel.
    @Published var keepAwakePickerAgentID: UUID?

    /// A transient "agent finished" toast shown in the notch
    /// instead of a system notification banner. Clicking the toast
    /// jumps to the agent's terminal tab; auto-dismisses after ~7s.
    /// Lives in-notch (not as a UNUserNotification) because the
    /// system banner breaks the notch-only aesthetic.
    @Published var activeCompletion: AgentCompletion?

    /// User-supplied custom titles per agent pid. Lives here (not
    /// on the `Agent` struct) so renames survive any rebuild
    /// `ProcessMonitor.reconcile` might do — even if a transient
    /// scan miss evicts the agent and the next tick creates a
    /// fresh `Agent` with the default `cwd`-derived title, the
    /// rename stays because it's keyed by pid in this dict.
    /// Cleaned up whenever an agent's pid disappears from
    /// `agents` (see `pruneCustomTitles`).
    @Published var customTitles: [Int32: String] = [:]

    /// Mute the chiptune finish/deny jingles. Persisted so the
    /// preference survives relaunches.
    @Published var muteSounds: Bool {
        didSet { UserDefaults.standard.set(muteSounds, forKey: Keys.muteSounds) }
    }

    /// Whether the collapsed pill shows album art / track info
    /// when music is playing. Disabling this removes the
    /// NowPlaying subscriptions so we don't keep polling.
    @Published var showNowPlaying: Bool {
        didSet { UserDefaults.standard.set(showNowPlaying, forKey: Keys.showNowPlaying) }
    }

    /// Intercept Claude Code's `AskUserQuestion` and answer it in the
    /// notch instead of Claude Code's native picker. When false, the
    /// hook lets the tool pass through and Claude Code prompts the
    /// user itself — useful if the user finds the "Hook denied"
    /// framing distracting or wants to use Claude Code's UI.
    @Published var interceptQuestions: Bool {
        didSet { UserDefaults.standard.set(interceptQuestions, forKey: Keys.interceptQuestions) }
    }

    /// Intercept PreToolUse permission requests. When false, Vigil
    /// always approves (the active mode is ignored) so Claude Code
    /// runs with no Vigil-side gating — equivalent to disabling the
    /// app for permission flow without uninstalling the hook.
    @Published var interceptPermissions: Bool {
        didSet { UserDefaults.standard.set(interceptPermissions, forKey: Keys.interceptPermissions) }
    }

    /// Show the in-notch "✓ Agent · Completed" toast when an agent
    /// finishes a task. The chime still plays even when disabled
    /// (controlled separately by `muteSounds`).
    @Published var showCompletionToast: Bool {
        didSet { UserDefaults.standard.set(showCompletionToast, forKey: Keys.showCompletionToast) }
    }

    /// How long (in seconds) the question prompt waits for an answer
    /// before falling back to Claude Code's native picker. Without a
    /// ceiling the hook process can hang for the full Claude Code
    /// tool timeout, which surfaces as a confusing error in the
    /// terminal even when the user did eventually answer.
    @Published var questionTimeoutSeconds: Int {
        didSet { UserDefaults.standard.set(questionTimeoutSeconds, forKey: Keys.questionTimeoutSeconds) }
    }

    init() {
        // Default to GUARD rather than OFF: first-launch users shouldn't
        // get locked out of every tool call before they even open the
        // panel. GUARD auto-approves non-destructive commands, which is a
        // sensible starting point until we implement the real ask flow.
        let raw = UserDefaults.standard.string(forKey: Keys.mode) ?? VigilMode.guardMode.rawValue
        self.mode = VigilMode(rawValue: raw) ?? .guardMode
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Keys.onboarding)
        self.muteSounds = UserDefaults.standard.bool(forKey: Keys.muteSounds)
        // Default true: new installs get the music integration. Read
        // via object-nil check so the first-launch default isn't false.
        let nowPlayingSetting = UserDefaults.standard.object(forKey: Keys.showNowPlaying) as? Bool
        self.showNowPlaying = nowPlayingSetting ?? true
        let questionSetting = UserDefaults.standard.object(forKey: Keys.interceptQuestions) as? Bool
        self.interceptQuestions = questionSetting ?? true
        let permissionSetting = UserDefaults.standard.object(forKey: Keys.interceptPermissions) as? Bool
        self.interceptPermissions = permissionSetting ?? true
        let toastSetting = UserDefaults.standard.object(forKey: Keys.showCompletionToast) as? Bool
        self.showCompletionToast = toastSetting ?? true
        let storedTimeout = UserDefaults.standard.object(forKey: Keys.questionTimeoutSeconds) as? Int
        // 240s ≈ 4 minutes — well under Claude Code's default tool
        // timeout so the hook bails out before the agent does.
        self.questionTimeoutSeconds = storedTimeout ?? 240
    }

    // MARK: - Daily stats

    /// Call whenever a PostToolUse hook fires. Increments the tool call
    /// counter (which drives the tokens estimate) after rolling the
    /// day over if needed.
    func recordToolCall() {
        rolloverIfNeeded()
        dailyStats.toolCalls += 1
    }

    /// Call whenever a Stop hook fires — i.e. an agent finished a task.
    func recordSession() {
        rolloverIfNeeded()
        dailyStats.sessions += 1
    }

    /// Resets the counters at the start of a new calendar day. We only
    /// keep "today", not a rolling window — simpler and matches how
    /// the user reads the labels ("24k tokens today").
    private func rolloverIfNeeded() {
        if !Calendar.current.isDateInToday(dailyStats.date) {
            dailyStats = DailyStats()
        }
    }

    /// Trigger a transient pill flash that clears itself after ~1.4s.
    /// Safe to call from the main actor only — services hop to main
    /// before calling this.
    func flashPill(_ kind: PillFlash) {
        pillFlash = kind
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            guard let self else { return }
            if self.pillFlash == kind {
                self.pillFlash = nil
            }
        }
    }

    private enum Keys {
        static let mode = "vigil.mode"
        static let onboarding = "vigil.onboardingCompleted"
        static let muteSounds = "vigil.muteSounds"
        static let showNowPlaying = "vigil.showNowPlaying"
        static let interceptQuestions = "vigil.interceptQuestions"
        static let interceptPermissions = "vigil.interceptPermissions"
        static let showCompletionToast = "vigil.showCompletionToast"
        static let questionTimeoutSeconds = "vigil.questionTimeoutSeconds"
    }
}

/// Transient post-click confirmation state. Carries the `requestId`
/// so the overlay can match it against the current pending request,
/// and the `decision` so the label/color reflects what the user
/// chose. Cleared after the ~900ms confirmation window elapses.
struct ResolvedDecision: Equatable {
    let requestId: UUID
    let decision: PermissionDecision
}

/// Transient post-pick confirmation for an AskUserQuestion. Carries
/// the picked label (nil = cancelled) so the panel can render a brief
/// "✓ Production" / "✕ Cancelled" pill before the question is popped.
struct ResolvedQuestion: Equatable {
    let questionId: UUID
    let answer: String?
}

/// A "this agent just finished" toast. Held in `AppState` so the
/// notch overlay can render a compact bar with the agent's name +
/// "Completed" and re-use the existing jump-to-terminal code on
/// click. Replaces the system banner we used to post.
struct AgentCompletion: Equatable, Identifiable {
    let id: UUID
    let agentTitle: String
    let agentKind: AgentKind
    let pid: Int32
    let terminalHost: String?

    init(
        id: UUID = UUID(),
        agentTitle: String,
        agentKind: AgentKind,
        pid: Int32,
        terminalHost: String?
    ) {
        self.id = id
        self.agentTitle = agentTitle
        self.agentKind = agentKind
        self.pid = pid
        self.terminalHost = terminalHost
    }
}

/// A lightweight record of a decision the evaluator made, shown in the UI.
struct DecisionLogEntry: Identifiable, Equatable {
    let id = UUID()
    let agentKind: AgentKind
    let decision: PermissionDecision
    let summary: String
    let timestamp: Date
}

/// Discrete flash variants the pill can play on system events.
enum PillFlash: Equatable {
    case finished   // agent finished a task (emerald halo)
    case denied     // GUARD blocked something (red halo)
}

/// Counters displayed on the expanded pill's top-strip side labels.
///
/// Token count is an estimate — Claude Code's hooks don't expose a
/// direct token number, so we approximate from PostToolUse events
/// (each call averages roughly 1500 tokens of combined context +
/// response). The UI shows the value with a leading `~` to make the
/// estimate explicit.
struct DailyStats: Equatable {
    var toolCalls: Int = 0
    var sessions: Int = 0
    var date: Date = Date()

    /// Rough token estimate. 1500 tokens / tool call is a mid-range
    /// guess; it will be off for very short or very long turns but
    /// tracks order-of-magnitude usage fine for a heads-up display.
    var estimatedTokens: Int {
        toolCalls * 1500
    }
}
