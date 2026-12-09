import Foundation
import IOKit
import IOKit.pwr_mgt

/// Holds an IOKit PreventSystemSleep assertion as long as at least
/// one tracked agent has an active `KeepAwakeMode`, plus any ghost
/// grace periods outliving dead agents. Same mechanism Amphetamine
/// and `caffeinate -s` use — confirmed to work on Apple Silicon
/// (M3 Pro) with the lid closed on battery.
///
/// ## Model
///
/// Each reason represents one active "hold", keyed by the agent's
/// UUID. A reason carries:
///   • `mode` — the user's pick (whileRunning, gracePeriod, …).
///   • `ghostDeadline` — set when the agent disappears from the
///     live list. nil while the agent is alive; populated at death
///     so the assertion can survive the user's claude exiting.
///
/// Keying by agent UUID (not pid) means a reason survives the agent
/// being reconstructed by `ProcessMonitor`'s reconciliation —
/// relevant because the UUID stays stable across ticks while pid
/// stays the same as well, but UUIDs are the source of truth for
/// our in-process state.
///
/// ## Lifecycle per mode
///
///   • `whileRunning` — reason exists until the agent is removed.
///     Then: reason dropped immediately. No grace.
///   • `gracePeriod(N)` — reason exists while alive; on removal,
///     ghostDeadline is set to `now + N`. A one-shot timer fires
///     at that moment to re-sweep and release.
///   • `untilStopped` — reason persists forever (even after agent
///     death) until the user explicitly picks `.off` again.
///
/// ## Pitfall avoided
///
/// Every call into `sync(with:)` recomputes reasons from scratch
/// based on (a) the live agent list and (b) the previous reasons
/// map. This is idempotent — the timer firing calls `sweep()`,
/// which is just `sync(with: lastKnownAgents)`. No drift.
@MainActor
final class SleepAssertionService {
    static let shared = SleepAssertionService()

    private struct Reason {
        let mode: KeepAwakeMode
        var ghostDeadline: Date?
    }

    private var reasons: [UUID: Reason] = [:]
    private var assertionID: IOPMAssertionID = IOPMAssertionID(0)
    private var isActive: Bool = false
    private var sweepTimer: Timer?
    private var lastAgents: [Agent] = []

    private init() {}

    /// Called whenever `AppState.agents` changes (via the
    /// AppDelegate Combine sink) and whenever a grace-period
    /// deadline elapses (via `sweepTimer`).
    func sync(with agents: [Agent]) {
        lastAgents = agents
        let now = Date()
        var liveIDs: Set<UUID> = []

        // Step 1: refresh reasons for alive agents.
        for agent in agents {
            liveIDs.insert(agent.id)
            switch agent.keepAwake {
            case .off:
                // User turned it off. Any existing reason — even a
                // ghost one from an earlier grace countdown — gets
                // removed. `.off` is the unambiguous "no thanks".
                reasons.removeValue(forKey: agent.id)
            default:
                // Fresh entry (or mode changed): upsert with no
                // ghost deadline. The agent is alive; deadlines
                // only kick in on death.
                if reasons[agent.id]?.mode != agent.keepAwake {
                    reasons[agent.id] = Reason(mode: agent.keepAwake, ghostDeadline: nil)
                } else if var existing = reasons[agent.id] {
                    // Same mode as before — but the agent is alive
                    // again, so clear any ghost deadline that may
                    // have been set in a previous sweep.
                    existing.ghostDeadline = nil
                    reasons[agent.id] = existing
                }
            }
        }

        // Step 2: for reasons whose agent is not in the live list,
        // decide what to do based on their mode.
        for (id, reason) in reasons where !liveIDs.contains(id) {
            switch reason.mode {
            case .off:
                // Shouldn't exist, but defensive.
                reasons.removeValue(forKey: id)
            case .whileRunning:
                // No grace. Release now.
                reasons.removeValue(forKey: id)
            case .gracePeriod(let seconds):
                if let deadline = reason.ghostDeadline {
                    // Deadline already set by a prior sync — check
                    // if it's elapsed.
                    if deadline <= now {
                        reasons.removeValue(forKey: id)
                    }
                } else {
                    // Just died: start the countdown.
                    var updated = reason
                    updated.ghostDeadline = now.addingTimeInterval(seconds)
                    reasons[id] = updated
                }
            case .untilStopped:
                // Hold forever. User must flip to .off on the
                // (now-dead) agent to release — which is awkward
                // because the agent is gone from the UI. Long-term
                // we may want a global "clear all" affordance, but
                // for MVP the behavior matches the contract.
                break
            }
        }

        // Step 3: reconcile the assertion with the current reasons.
        if reasons.isEmpty {
            release()
        } else {
            acquire()
        }

        // Step 4: schedule the next sweep for the earliest ghost
        // deadline, if any.
        scheduleNextSweep(from: now)
    }

    /// True when an IOKit power assertion is currently held.
    var isHoldingAssertion: Bool { isActive }

    // MARK: - Private

    private func acquire() {
        guard !isActive else { return }
        var id: IOPMAssertionID = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Vigil: agent session active" as CFString,
            &id
        )
        guard result == kIOReturnSuccess else {
            NSLog("Vigil: failed to create power assertion: \(result)")
            return
        }
        assertionID = id
        isActive = true
    }

    private func release() {
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = IOPMAssertionID(0)
        isActive = false
    }

    /// Set a single-shot timer to re-run `sync` when the soonest
    /// ghost deadline fires. Invalidates any previously-scheduled
    /// sweep so we don't pile up timers as the user toggles modes.
    private func scheduleNextSweep(from now: Date) {
        sweepTimer?.invalidate()
        sweepTimer = nil

        let deadlines = reasons.values.compactMap(\.ghostDeadline)
        guard let earliest = deadlines.min() else { return }
        let delay = max(0.1, earliest.timeIntervalSince(now))

        let timer = Timer(
            timeInterval: delay,
            repeats: false
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.sync(with: self.lastAgents)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        sweepTimer = timer
    }
}
