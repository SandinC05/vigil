import AppKit
import SwiftUI

/// Discrete hover states of the notch pill.
///
/// `.popping` is retained only for `NotchOverlayView` read-paths that
/// still reference it; the new hover model transitions directly
/// between `.closed` and `.opened` with a dwell/grace timer.
enum NotchPillStatus: Equatable {
    case closed
    case popping
    case opened
}

/// Owns the pill's hover state via cursor-position hit testing against
/// the **visible pill shape**, not the window frame.
///
/// ## How this works
///
/// The window is a fixed-size transparent NSPanel (see
/// `NotchWindowController`). Inside it, SwiftUI paints the pill via a
/// `NotchShape` mask that grows/shrinks with the state. The window
/// itself never changes size.
///
/// Every mouse-position check compares the cursor (in screen coords)
/// against the current pill's bounding rect in screen coords:
///
/// - If the cursor is **over the visible pill** →
///   `ignoresMouseEvents = false` so buttons/chip clicks work.
/// - Otherwise → `ignoresMouseEvents = true` so clicks in the
///   transparent window area pass through to whatever is underneath.
///
/// This gives Vigil DNK-style fluidity (SwiftUI is the sole driver of
/// visible size and shape) while preserving the 24/7 click-through
/// behaviour a menu-bar app needs.
///
/// ## Why two event sources
///
/// * A `Timer` in `.common` run-loop mode polls at 60Hz. `.common`
///   ensures the timer keeps firing during SwiftUI animations and
///   event tracking, which `.default` mode timers don't.
/// * A global + local `NSEvent.mouseMoved` monitor provides
///   event-driven updates the instant the cursor moves, so the
///   response is never polling-bound.
@MainActor
final class NotchHoverController: ObservableObject {

    @Published private(set) var status: NotchPillStatus = .closed

    /// When true, the notch stays open regardless of cursor position.
    /// Flipped on by `NotchOverlayView` whenever there's a pending
    /// permission request — the prompt demands the user's attention
    /// until they click Allow or Deny, so we don't collapse it even
    /// if the cursor drifts away. Releasing returns to the normal
    /// cursor-driven behavior.
    var isForcedOpen: Bool = false {
        didSet {
            guard isForcedOpen != oldValue else { return }
            if isForcedOpen {
                // Jump straight to opened. Cancel any pending close
                // that might otherwise fire underneath us.
                cancelCloseWorkItem()
                cancelOpenWorkItem()
                if status != .opened {
                    withAnimation(.bouncy(duration: 0.4)) {
                        status = .opened
                    }
                }
                panel?.ignoresMouseEvents = false
            } else {
                // Re-evaluate on the next tick. If the cursor is no
                // longer over the pill, `update()` will schedule the
                // normal grace-close.
                update()
            }
        }
    }

    /// Visible pill dimensions per state. Exposed so the overlay can
    /// read them too (kept the `Public` suffix for source compat).
    var collapsedPillSizePublic: CGSize {
        CGSize(width: collapsedWidth, height: pillHeight)
    }
    var expandedPillSizePublic: CGSize {
        CGSize(width: expandedWidth, height: expandedHeight)
    }

    let pillHeight: CGFloat
    let collapsedWidth: CGFloat
    let expandedWidth: CGFloat
    let expandedHeight: CGFloat

    private let screenFrame: NSRect
    private weak var panel: NotchPanel?

    private var mouseTimer: Timer?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var openWorkItem: DispatchWorkItem?
    private var closeWorkItem: DispatchWorkItem?

    /// Dwell before committing to open — avoids opening on quick
    /// cursor flicks that just pass through the pill area.
    private let openDwell: TimeInterval = 0.06
    /// Grace before closing — tolerates brief exits (e.g. cursor
    /// overshooting while reaching for a button inside the panel).
    private let closeGrace: TimeInterval = 0.05

    /// Timestamp until which hover-to-open is ignored. Set by
    /// `forceClose()` so the island actually collapses after the
    /// user answers a prompt — otherwise their cursor (still over
    /// the expanded panel because they just clicked an option) would
    /// keep the island open and reveal the regular Vigil content
    /// underneath. Cleared automatically once the deadline passes.
    private var hoverSuppressedUntil: Date?

    /// When non-nil, overrides the hit-test rect's height while the
    /// pill is open. Used for compact content (completion toast)
    /// that doesn't fill the expanded panel — without this override,
    /// the dead space around the toast captures clicks that should
    /// pass through to whatever's beneath the notch. The overlay
    /// sets this based on what's currently rendering.
    var compactContentHeight: CGFloat?

    init(
        pillHeight: CGFloat,
        collapsedWidth: CGFloat,
        expandedWidth: CGFloat,
        expandedHeight: CGFloat,
        screenFrame: NSRect
    ) {
        self.pillHeight = pillHeight
        self.collapsedWidth = collapsedWidth
        self.expandedWidth = expandedWidth
        self.expandedHeight = expandedHeight
        self.screenFrame = screenFrame
    }

    // MARK: - Lifecycle

    func startMonitoring(panel: NotchPanel) {
        self.panel = panel

        // 30Hz poll in .common mode so it fires during SwiftUI
        // animations. The old `.scheduledTimer(...)` API registers in
        // `.default` only, which stops firing during tracking — that's
        // why exits used to feel seconds late.
        //
        // The polling tick exists only as a backstop for the
        // `mouseMoved` event monitors below — those fire on every
        // cursor pixel of motion, so the timer doesn't need to be
        // tight to feel responsive. Dropping from 60Hz to 30Hz halves
        // the steady-state cost without any perceptible latency.
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.mouseTimer = timer

        // Global monitor: fires when the cursor moves over other
        // apps. Our poll also catches it, but the monitor is
        // event-driven so it has zero latency.
        globalMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved]
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        // Local monitor: fires when the cursor is over our own
        // window. `addLocalMonitorForEvents` requires returning the
        // event so normal delivery continues.
        localMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.mouseMoved]
        ) { [weak self] event in
            MainActor.assumeIsolated { self?.update() }
            return event
        }

        update()
    }

    func stopMonitoring() {
        mouseTimer?.invalidate()
        mouseTimer = nil
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        globalMonitor = nil
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        localMonitor = nil
        cancelOpenWorkItem()
        cancelCloseWorkItem()
    }

    // MARK: - Hit testing

    /// Screen-coord rect of the currently-visible pill. Used both for
    /// the hover state machine AND the `ignoresMouseEvents` toggle so
    /// they always agree on "is the cursor over the pill."
    ///
    /// Top stays flush with `screenFrame.maxY` so cursor movement up
    /// into the menu bar / notch area always reads as "inside." A
    /// small inset on the sides and bottom prevents twitchy
    /// false-positives from the rounded corners being outside the
    /// rectangular bounds.
    private var currentPillRect: NSRect {
        let w: CGFloat
        let baseHeight: CGFloat
        switch status {
        case .opened:
            w = expandedWidth
            baseHeight = expandedHeight
        case .closed, .popping:
            w = collapsedWidth
            baseHeight = pillHeight
        }
        // Compact-content override clamps the hit-test height to
        // what's actually visible (e.g. the completion toast). The
        // dead space below goes back to click-through.
        let h = min(compactContentHeight ?? baseHeight, baseHeight)
        let horizontalInset: CGFloat = 4
        let bottomInset: CGFloat = 6
        return NSRect(
            x: screenFrame.midX - w / 2 + horizontalInset,
            y: screenFrame.maxY - h + bottomInset,
            width: w - 2 * horizontalInset,
            height: h - bottomInset
        )
    }

    /// Smaller rect used for deciding `ignoresMouseEvents` (click
    /// capture). Same as `currentPillRect` but with the very top
    /// strip — the height of the physical notch itself — carved
    /// out so **clicks on the menu bar pass through**.
    ///
    /// Reason: when the pill is open or just slightly-wider-than-
    /// notch, the top edge of the pill sits exactly on top of
    /// macOS's menu bar items (File, Edit, View, Window, Help, …).
    /// Capturing clicks there meant hitting menu items near the
    /// center was impossible whenever Vigil was visible. The carved
    /// strip has no interactive UI of our own — every Vigil
    /// control lives *below* the notch strip in every content
    /// variant (expanded panel, completion toast, confirmation bar,
    /// permission prompt, etc.), so dropping click capture there
    /// is safe.
    ///
    /// Hover detection still uses the FULL `currentPillRect`, so
    /// moving the cursor up to the notch area still triggers the
    /// open animation — only the click event is surrendered.
    private var clickCaptureRect: NSRect {
        let rect = currentPillRect
        let menuBarStrip = pillHeight
        let newHeight = max(0, rect.height - menuBarStrip)
        return NSRect(
            x: rect.origin.x,
            y: rect.origin.y,
            width: rect.width,
            height: newHeight
        )
    }

    /// Force the island closed immediately and block hover-reopen
    /// for a brief window. Called after a pending prompt resolves
    /// (e.g. the user picks an AskUserQuestion option) so the
    /// island collapses even though their cursor is still hovering
    /// over the expanded area. Without the suppression window,
    /// the hover controller's next `update()` would see cursor-in-
    /// pill and re-open immediately — the user would momentarily
    /// see the regular Vigil panel behind the question.
    func forceClose() {
        cancelOpenWorkItem()
        cancelCloseWorkItem()
        // 600ms is long enough for the 400ms close animation to
        // settle and for the user to naturally move their cursor
        // off the collapsed pill area.
        hoverSuppressedUntil = Date().addingTimeInterval(0.6)
        panel?.ignoresMouseEvents = true
        if status != .closed {
            withAnimation(.smooth(duration: 0.4)) {
                status = .closed
            }
        }
    }

    private func update() {
        let mouse = NSEvent.mouseLocation
        let isOverPill = currentPillRect.contains(mouse)
        let isOverClickable = clickCaptureRect.contains(mouse)

        // Click-through: capture events only when the cursor is
        // inside the *clickable* sub-rect (excludes the top
        // menu-bar strip) so clicks on File/Edit/Window/Help and
        // friends still reach the menu bar underneath. Hover
        // detection below continues to use the full pill rect so
        // the top strip still triggers open on cursor entry.
        panel?.ignoresMouseEvents = !isOverClickable

        // Forced-open: keep status at .opened regardless of cursor
        // position. The hit-test above still handles click-through
        // correctly so we don't eat stray clicks outside the actual
        // content rect.
        if isForcedOpen {
            if status != .opened {
                withAnimation(.bouncy(duration: 0.4)) {
                    status = .opened
                }
            }
            return
        }

        // Hover is suppressed briefly after a prompt dismiss so the
        // island can close despite the cursor still being over its
        // expanded bounds. Treated as "cursor not over pill" for the
        // duration.
        if let until = hoverSuppressedUntil {
            if Date() < until {
                return
            }
            hoverSuppressedUntil = nil
        }

        switch (status, isOverPill) {
        case (.closed, true), (.popping, true):
            cancelCloseWorkItem()
            scheduleOpenIfNeeded()
        case (.closed, false), (.popping, false):
            cancelOpenWorkItem()
        case (.opened, false):
            cancelOpenWorkItem()
            scheduleCloseIfNeeded()
        case (.opened, true):
            cancelCloseWorkItem()
        }
    }

    // MARK: - Transitions

    private func scheduleOpenIfNeeded() {
        guard openWorkItem == nil, status != .opened else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.openWorkItem = nil
                guard self.status != .opened else { return }
                // DNK's opening curve: bouncy spring for the organic
                // "drop and settle" morph of the shape.
                withAnimation(.bouncy(duration: 0.4)) {
                    self.status = .opened
                }
            }
        }
        openWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + openDwell, execute: work)
    }

    private func scheduleCloseIfNeeded() {
        guard closeWorkItem == nil, status == .opened else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.closeWorkItem = nil
                guard self.status == .opened else { return }
                // DNK's closing curve: smooth, no overshoot.
                withAnimation(.smooth(duration: 0.4)) {
                    self.status = .closed
                }
            }
        }
        closeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + closeGrace, execute: work)
    }

    private func cancelOpenWorkItem() {
        openWorkItem?.cancel()
        openWorkItem = nil
    }

    private func cancelCloseWorkItem() {
        closeWorkItem?.cancel()
        closeWorkItem = nil
    }
}
