//
//  NotchOverlayView.swift
//  Vigil
//
//  Visual design adapted from DynamicNotchKit by Kai Azim (MIT, © 2025).
//  https://github.com/MrKai77/DynamicNotchKit
//

import SwiftUI

/// Root SwiftUI view for the notch overlay.
///
/// Renders the pill using DynamicNotchKit's mask-based approach:
///
///   1. Draw an oversized `Rectangle` (black, padded by -50pt on every
///      side) that bleeds past the mask on all edges. This guarantees
///      the shape never shows a hairline of background color during
///      spring overshoot or animation stutter.
///   2. Mask the rectangle with `NotchShape` at the current radii /
///      frame. The mask drives the visible pill shape.
///   3. Overlay the content on top, with the physical notch height
///      reserved as a top safe-area inset and 15pt gutters elsewhere.
///   4. Apply a shadow whose color and radius change with state.
struct NotchOverlayView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var hoverController: NotchHoverController
    @EnvironmentObject private var nowPlaying: NowPlayingService
    @EnvironmentObject private var loc: LocalizationService

    let metrics: PillMetrics
    let expandedWidth: CGFloat
    let expandedDropDown: CGFloat

    /// Auto-dismiss countdown for the completion toast. Lives here
    /// (not in `NotificationService`) so it can call
    /// `hoverController.forceClose()` right before clearing
    /// `activeCompletion` — otherwise the panel renders the normal
    /// Vigil content for the full close animation after the toast
    /// is gone, which the user sees as a ~1-second flash.
    @State private var completionDismissTask: Task<Void, Never>?

    /// Set to true while the 7s timer (or a click) is winding the
    /// toast down. Keeps `activeCompletion` alive for the close
    /// animation so the content doesn't swap back to the regular
    /// Vigil panel — but releases `hasPendingPrompt` so the hover
    /// controller can actually collapse the pill. Without this,
    /// `forceClose()` is fought every tick by `isForcedOpen = true`
    /// (which re-opens while `activeCompletion` is still set).
    @State private var isDismissingCompletion: Bool = false

    private var status: NotchPillStatus { hoverController.status }

    /// True when any user-facing prompt is queued. Drives the
    /// auto-open behavior so the panel expands itself without hover
    /// whenever Claude needs an answer.
    ///
    /// A question that's in the middle of being dismissed
    /// (`activeQuestionResolution` set, still in the queue for the
    /// duration of the close animation) is explicitly excluded so
    /// the pill actually starts collapsing — without this, the
    /// island would stay force-open for the full 450ms dismiss
    /// window and the user would see a delayed, lurching close.
    private var hasPendingPrompt: Bool {
        if !appState.pendingRequests.isEmpty { return true }
        // Pin the island open while the inline keep-awake picker
        // is showing — same UX contract as a pending prompt.
        if appState.keepAwakePickerAgentID != nil { return true }
        // Completion toast — hold the island visible for its full
        // ~7s window so the user can actually read it and click to
        // jump. When dismissal starts (`isDismissingCompletion`
        // flipped by the dismiss task) we release force-open so
        // `forceClose()` can actually collapse the pill, even
        // though `activeCompletion` is still set (kept around so
        // the toast stays rendered during the close animation).
        if appState.activeCompletion != nil && !isDismissingCompletion {
            return true
        }
        if appState.pendingQuestions.isEmpty { return false }
        // Are all pending questions currently being dismissed?
        let resolvingId = appState.activeQuestionResolution?.questionId
        return appState.pendingQuestions.contains { $0.id != resolvingId }
    }
    private var pillSize: CGSize { metrics.frame.size }

    // MARK: - Radii (DynamicNotchKit values)

    private var topCornerRadius: CGFloat {
        switch status {
        case .closed:  return 6
        case .popping: return 8
        case .opened:  return 15
        }
    }

    private var bottomCornerRadius: CGFloat {
        switch status {
        case .closed:  return 14
        case .popping: return 16
        case .opened:  return 20
        }
    }

    /// Minimum width of the collapsed pill. Must fit:
    ///   topCornerRadius + leftContent + notchWidth + rightContent + topCornerRadius
    ///
    /// `sideContentWidth` gives each side enough room for a small dot,
    /// a digit, or a music icon without overlapping the hardware notch
    /// — with a few extra pixels beyond the raw intrinsic content so
    /// the elements don't read as jammed against the cutout. Must
    /// stay in sync with `NotchWindowController.sideContentWidth`
    /// since both derive the closed pill's total width.
    private var sideContentWidth: CGFloat { 36 }

    private var minWidth: CGFloat {
        topCornerRadius + sideContentWidth + pillSize.width + sideContentWidth + topCornerRadius
    }

    // MARK: - Size of the masked shape

    private var currentWidth: CGFloat {
        switch status {
        case .closed:  return minWidth
        case .popping: return minWidth + 8
        case .opened:  return expandedWidth
        }
    }

    private var currentHeight: CGFloat {
        switch status {
        case .closed:  return pillSize.height
        case .popping: return pillSize.height + 3
        case .opened:  return pillSize.height + expandedDropDown
        }
    }

    // MARK: - Shadow (DNK values)

    private var shadowOpacity: CGFloat {
        switch status {
        case .closed:  return 0.0
        case .popping: return 0.3
        case .opened:  return 0.5
        }
    }

    private var shadowRadius: CGFloat {
        status == .closed ? 0 : 10
    }

    // MARK: - Constants

    /// Inner gutter around expanded content (DNK value).
    private let safeAreaInset: CGFloat = 15

    // MARK: - Body

    /// Note: the state-driven animations (bouncy open, smooth close,
    /// snappy popping) live in `NotchHoverController` as `withAnimation`
    /// blocks wrapping the status assignments — DNK's architecture.
    /// This view just reads the computed properties; SwiftUI picks up
    /// the current animation context from those blocks.
    var body: some View {
        VStack(spacing: 0) {
            pill

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Auto-open the notch as long as there's *any* pending
        // prompt — permission request or AskUserQuestion. Released
        // when both queues drain, after which the hover controller
        // returns to normal cursor-driven behavior.
        //
        // Uses the single-argument `.onChange(of:perform:)` so the code
        // compiles on the older macOS deployment target the project
        // declares. The newer two-argument variant requires macOS 14+.
        .onChange(of: hasPendingPrompt) { hasPrompt in
            hoverController.isForcedOpen = hasPrompt
        }
        .onAppear {
            // Handle the case where a prompt is already queued by
            // the time the overlay mounts.
            hoverController.isForcedOpen = hasPendingPrompt
            syncCompactHeight()
        }
        // Keep the hover hit-test height in sync with whatever
        // content is currently rendering. A bare completion toast
        // wants a tight rect so the surrounding dead space stays
        // click-through; anything else wants the normal
        // status-driven rect.
        .onChange(of: appState.activeCompletion?.id) { _ in syncCompactHeight() }
        .onChange(of: appState.pendingRequests.isEmpty) { _ in syncCompactHeight() }
        .onChange(of: appState.pendingQuestions.isEmpty) { _ in syncCompactHeight() }
        .onChange(of: appState.keepAwakePickerAgentID) { _ in syncCompactHeight() }
        // Arm / re-arm the 7s auto-dismiss every time a new
        // completion arrives. Cancels any prior task so a burst of
        // finishes doesn't leave a stale timer firing after the
        // user has already seen a newer one.
        .onChange(of: appState.activeCompletion?.id) { newID in
            completionDismissTask?.cancel()
            if newID != nil {
                // Fresh toast — reset the dismissing flag so
                // isForcedOpen kicks in for this one.
                isDismissingCompletion = false
            }
            guard newID != nil else { return }
            completionDismissTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 7_000_000_000)
                if Task.isCancelled { return }
                // Three-phase dismiss:
                //   1. flip `isDismissingCompletion` — drops
                //      `hasPendingPrompt`, releases isForcedOpen so
                //      the hover controller stops fighting.
                //   2. forceClose animates the pill shut. Toast
                //      remains rendered behind the shrinking mask
                //      because `activeCompletion` is still set.
                //   3. After the close animation settles, clear
                //      `activeCompletion` and reset the flag.
                isDismissingCompletion = true
                hoverController.forceClose()
                try? await Task.sleep(nanoseconds: 450_000_000)
                if Task.isCancelled { return }
                if appState.activeCompletion?.id == newID {
                    appState.activeCompletion = nil
                }
                isDismissingCompletion = false
            }
        }
        // Measured pill height → hover controller. Generalizes the
        // "don't eat clicks in dead space" fix to every content
        // type (permission prompt, question, picker, completion
        // toast, regular agent list). Only applied when the pill
        // is open; `.closed` already uses a tight collapsed rect.
        .onPreferenceChange(PillHeightPreferenceKey.self) { height in
            if status == .opened {
                hoverController.compactContentHeight = height
            } else {
                hoverController.compactContentHeight = nil
            }
        }
    }

    /// The pill itself — oversized black rectangle masked by NotchShape
    /// with the current content layered on top. A second `.shadow`
    /// layer is driven by `appState.pillFlash` so notification events
    /// pulse the pill with a colored halo.
    ///
    /// ### Sizing
    ///
    /// Width is explicit (`currentWidth`) per state so the pill has
    /// predictable horizontal bounds. **Height is content-driven**
    /// when opened — whatever the expanded content needs, subject to
    /// a minimum of the physical notch height. This is DNK's trick:
    /// the mask shape has no explicit height, so it inherits the
    /// content's intrinsic size, and the pill grows/shrinks with the
    /// actual panel it's showing (tall agent list vs. short
    /// permission prompt). Eliminates the dead black space we'd see
    /// when the expanded content was smaller than a hard-coded frame.
    private var pill: some View {
        content
            // Report the rendered content's height up so the hover
            // controller can size its click-capture rect to the
            // actual visible pill — not the fixed expanded bounds.
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: PillHeightPreferenceKey.self,
                        value: proxy.size.height
                    )
                }
            )
            // Width: capped at `currentWidth` but allowed to shrink
            // to content. Child views with `maxWidth: .infinity`
            // (the full request panel, agent list) expand to the cap;
            // intrinsic-sized content (the compact "Approved" bar)
            // stays at its natural smaller width so the pill visibly
            // contracts around it.
            //
            // Height: always driven by content via
            // `.fixedSize(vertical: true)`. Without this, flexible
            // backgrounds (LinearGradient ambient highlights, ZStacks
            // with a flexible layer) expand to fill the window and
            // leave a big empty black area below the real content.
            .frame(maxWidth: currentWidth, alignment: .top)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minWidth: minWidth, minHeight: pillSize.height, alignment: .top)
            .background {
                Rectangle()
                    .foregroundStyle(.black)
                    .padding(-50)
            }
            // Claim an arrow cursor rect over the whole pill content.
            // Without this SwiftUI registers no cursor rects and macOS
            // inherits whatever the window underneath uses — which for
            // a terminal is the I-beam. Layering this behind the mask
            // keeps the rect confined to the visible pill area.
            .background(ArrowCursorRectView())
            .mask {
                NotchShape(
                    topCornerRadius: topCornerRadius,
                    bottomCornerRadius: bottomCornerRadius
                )
                .padding(.horizontal, 0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .shadow(
                color: .black.opacity(shadowOpacity),
                radius: shadowRadius
            )
            // Event flash halo — overlays a colored shadow whenever an
            // agent finishes or GUARD denies something. Fades itself out
            // via AppState.flashPill()'s async timer.
            .shadow(
                color: flashColor.opacity(appState.pillFlash == nil ? 0 : 0.85),
                radius: appState.pillFlash == nil ? 0 : 18
            )
            .animation(.easeOut(duration: 0.6), value: appState.pillFlash)
            .foregroundStyle(.white)
    }

    /// "Agent · Completed" toast. Intentionally intrinsic-sized so
    /// the pill shrinks to the actual content width — otherwise the
    /// island stays as wide as the full expanded panel and the click-
    /// capture rect blocks mouse events on apps below over a ~440pt
    /// strip while the toast is visible. The tap target is the whole
    /// visible toast (its `contentShape(Rectangle())` covers the text
    /// + check icon area), which is large enough to confirm quickly
    /// without trapping clicks in surrounding dead space.
    private func completionToast(for completion: AgentCompletion) -> some View {
        let tint = Color(red: 0.38, green: 0.82, blue: 0.52)
        return HStack(spacing: 6) {
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(tint)
            Text(completion.agentTitle)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.94))
                .lineLimit(1)
                .truncationMode(.tail)
            Text("·")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(.white.opacity(0.40))
            Text(loc.t(.toast_completed))
                .font(.system(size: 12, weight: .regular, design: .rounded))
                .foregroundStyle(.white.opacity(0.78))
        }
        .padding(.top, pillSize.height + 4)
        .padding(.bottom, 10)
        .padding(.horizontal, 20)
        // Cap the agent-title width so a very long title doesn't
        // grow the toast past the expanded pill width.
        .frame(maxWidth: expandedWidth)
        .fixedSize(horizontal: true, vertical: true)
        .contentShape(Rectangle())
        .onTapGesture {
            jumpToCompletion(completion)
        }
    }

    /// Kept as a no-op shim so the onChange handlers can still
    /// call it unconditionally. The actual hit-test height now
    /// comes from `PillHeightPreferenceKey` measured by a
    /// GeometryReader behind the pill content, which captures the
    /// real rendered height of whatever is showing (completion
    /// toast, permission prompt, picker, regular panel) instead
    /// of us having to hand-code a height per content type.
    private func syncCompactHeight() {}

    /// Activate the agent's terminal tab and collapse the pill.
    /// Same two-phase dismiss as the 7s auto-dismiss above: force-
    /// close first, then clear the toast *after* the animation
    /// settles, so the user never sees a flash of the normal
    /// Vigil panel between the toast disappearing and the pill
    /// finishing its collapse.
    private func jumpToCompletion(_ completion: AgentCompletion) {
        if let host = completion.terminalHost {
            let running = NSWorkspace.shared.runningApplications
            let match = running.first { $0.localizedName == host }
                ?? running.first { ($0.localizedName ?? "").lowercased().contains(host.lowercased()) }
            match?.activate(options: [.activateIgnoringOtherApps])
            TerminalTabFocus.jumpToTab(forPID: completion.pid, host: host)
        }

        completionDismissTask?.cancel()
        // Same three-phase dismiss as the auto-path so a manual
        // click doesn't flash the normal panel either.
        isDismissingCompletion = true
        hoverController.forceClose()
        let completionID = completion.id
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            if appState.activeCompletion?.id == completionID {
                appState.activeCompletion = nil
            }
            isDismissingCompletion = false
        }
    }

    /// Compact "✓ Approved" / "✕ Denied" bar shown briefly after the
    /// user clicks Allow or Deny. Intentionally intrinsic-sized so
    /// the pill shrinks to fit (not the full 440pt expanded width).
    /// The top padding reserves the physical-notch strip; horizontal
    /// padding is enough for the text plus a touch of breathing room
    /// against the pill's curved sides.
    private func confirmationBar(for resolution: ResolvedDecision) -> some View {
        let approved = resolution.decision == .approve
        let color: Color = approved
            ? Color(red: 0.38, green: 0.82, blue: 0.52)
            : Color(red: 0.95, green: 0.48, blue: 0.48)
        return HStack(spacing: 6) {
            Image(systemName: approved ? "checkmark" : "xmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(color)
            Text(loc.t(approved ? .toast_approved : .toast_denied))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
        }
        .padding(.top, pillSize.height + 4)
        .padding(.bottom, 10)
        .padding(.horizontal, 20)
    }

    /// Color of the flash halo based on the current `pillFlash` type.
    /// Defaults to `.clear` when no flash is active.
    private var flashColor: Color {
        switch appState.pillFlash {
        case .finished: return Color(red: 0.42, green: 0.92, blue: 0.58)
        case .denied:   return Color(red: 1.00, green: 0.38, blue: 0.38)
        case .none:     return .clear
        }
    }

    // MARK: - Content layers

    @ViewBuilder
    private var content: some View {
        ZStack(alignment: .top) {
            if let resolution = appState.activeResolution {
                // Compact post-click confirmation. Rendered directly
                // here (NOT via NotchExpandedView) so the pill can
                // shrink to intrinsic size instead of filling the
                // full 440pt expanded width.
                confirmationBar(for: resolution)
                    .transition(
                        .opacity.combined(with: .dnkScale(y: 0.85, anchor: .top))
                    )
            } else if let completion = appState.activeCompletion {
                // Agent-finished toast — "<name> · Completed".
                // Compact bar like the permission confirmation; click
                // jumps to the terminal tab and dismisses.
                completionToast(for: completion)
                    .transition(
                        .opacity.combined(with: .dnkScale(y: 0.85, anchor: .top))
                    )
            } else if status == .opened {
                NotchExpandedView()
                    // Padding instead of safeAreaInset — padding has
                    // predictable sizing semantics (outer size = child
                    // + padding) while safeAreaInset's behavior varies
                    // and was causing the pill to expand to window
                    // height instead of content height.
                    //
                    // 14pt bottom — the previous 28pt read as "too
                    // airy" once the window was tall enough to avoid
                    // clipping. Paired with a reduced inner bottom
                    // padding inside PermissionRequestView so the
                    // total gap below the buttons is roughly half of
                    // the earlier value.
                    //
                    // Horizontal padding here is 0 so the left/right
                    // gap matches the bottom gap (per user feedback:
                    // "mismo ancho de izquierda y derecha que de
                    // abajo"). The pill shape's `topCornerRadius`
                    // still contributes ~15pt of content padding at
                    // the content level, which is enough to keep
                    // content clear of the flared corners.
                    .padding(.top, pillSize.height)
                    .padding(.bottom, PillPadding.bottomOuter)
                    .frame(minWidth: pillSize.width)
                    // Belt-and-suspenders: force the content to its
                    // intrinsic vertical size so ambient-gradient
                    // backgrounds inside `NotchExpandedView` don't
                    // trick the outer pill into growing beyond the
                    // real content.
                    .fixedSize(horizontal: false, vertical: true)
                    // DNK's exact reveal: blur 10 → 0, y-scale 0.6 → 1
                    // from top anchor (drops DOWN like a drawer, keeps
                    // full width), and opacity 0 → 1 together.
                    .transition(
                        .blur(radius: 10)
                        .combined(with: .dnkScale(y: 0.6, anchor: .top))
                        .combined(with: .opacity)
                    )
            } else {
                NotchCollapsedView(notchWidth: pillSize.width)
                    .frame(height: pillSize.height)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, topCornerRadius)
    }
}

/// PreferenceKey used by `pill`'s GeometryReader to report the
/// rendered content height up to `NotchOverlayView`, which passes
/// it to the hover controller as the hit-test height. Reducing
/// via `max` so any nested publishers don't cancel each other
/// out — the largest measurement wins.
private struct PillHeightPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Transparent NSView that registers an arrow cursor rect over its
/// entire bounds. Placed behind the masked pill content so hovering
/// any part of the island shows the arrow cursor instead of
/// inheriting the I-beam from a terminal window underneath.
///
/// `resetCursorRects()` is called by AppKit whenever it needs to
/// recompute the window's cursor rectangles — e.g. on resize or when
/// cursor management is invalidated. Re-registering the full-bounds
/// rect on every call keeps the cursor stable across animation-driven
/// size changes of the pill.
private struct ArrowCursorRectView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { CursorRectNSView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class CursorRectNSView: NSView {
        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .arrow)
        }
    }
}
