//
//  NotchWindowController.swift
//  Vigil
//
//  Visual design adapted from DynamicNotchKit by Kai Azim (MIT, © 2025).
//

import AppKit
import SwiftUI

/// Owns the borderless floating window that hosts the notch overlay UI.
///
/// ## Design — fixed-size window + dynamic click-through
///
/// Earlier revisions resized the NSPanel dynamically (small when
/// collapsed, big when expanded) and toggled `ignoresMouseEvents` in
/// lockstep. That approach was fragile on macOS 26: `NSHostingView`'s
/// automatic window-size synchronization collided with our explicit
/// `setFrame(...)` calls during SwiftUI's layout pass and occasionally
/// threw a layout-constraint NSException inside AppKit, killing the
/// app.
///
/// The current model keeps the window at a **single fixed size** that
/// comfortably contains the expanded panel plus the shadow halo. The
/// window never resizes — SwiftUI simply animates the visible
/// `NotchShape` mask inside it. To preserve the 24/7 "clicks pass
/// through everywhere the pill isn't visible" behaviour, the hover
/// controller polls the cursor and flips `ignoresMouseEvents` based on
/// whether the cursor is over the **visible pill rect**, not the
/// window rect. The result is: fluid SwiftUI animations (no AppKit
/// layout fight) plus selective click-through.
@MainActor
final class NotchWindowController {

    private let appState: AppState
    private let nowPlaying: NowPlayingService
    private var window: NotchPanel?
    private var hoverController: NotchHoverController?
    private var screenObserver: NSObjectProtocol?

    /// Fixed window dimensions. Chosen to fit the expanded panel
    /// (440pt wide × up to ~380pt tall when the permission panel
    /// shows a full 6-row diff) plus the `pillFlash` shadow halo
    /// (up to 18pt radius) with a comfortable safety margin. Content
    /// that's shorter than this simply renders with transparent
    /// area below the pill — the pill mask doesn't fill the window.
    private let windowWidth: CGFloat = 500
    private let windowHeight: CGFloat = 440

    /// Visible-content dimensions that drive the SwiftUI mask.
    private let expandedWidth: CGFloat = 440
    private let expandedDropDown: CGFloat = 240
    /// Width reserved on either side of the physical notch for the
    /// collapsed pill's content (mode dot + agent count on the left,
    /// album art on the right). A few extra pixels beyond the raw
    /// intrinsic width keep things from feeling jammed against the
    /// notch cutout.
    private let sideContentWidth: CGFloat = 36

    init(appState: AppState, nowPlaying: NowPlayingService) {
        self.appState = appState
        self.nowPlaying = nowPlaying
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    // MARK: - Public

    func show() {
        buildAndPresentWindow()
        subscribeToScreenChanges()
    }

    // MARK: - Build / teardown

    private func buildAndPresentWindow() {
        guard let metrics = NotchDetector.metrics() else { return }
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.frame
        let pillFrame = metrics.frame

        // Anchor the window to the top-center of the screen. It
        // straddles the notch so the pill shape at the top of the
        // window aligns with the physical cutout.
        let windowFrame = NSRect(
            x: screenFrame.midX - windowWidth / 2,
            y: screenFrame.maxY - windowHeight,
            width: windowWidth,
            height: windowHeight
        )

        let panel = NotchPanel(
            contentRect: windowFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        // Start click-through; the hover controller will flip this
        // on/off every frame based on cursor position over the pill.
        panel.ignoresMouseEvents = true
        panel.alphaValue = 0

        // Collapsed mask width — must fit top-corner flares + side
        // content (mode dot, count, music icon) + the physical notch
        // gap. Must match `NotchOverlayView.minWidth` for the closed
        // state so the hit-test rect aligns with what the user sees.
        let topCornerRadius: CGFloat = 6
        let collapsedWidth = topCornerRadius + sideContentWidth
            + pillFrame.width + sideContentWidth + topCornerRadius
        let expandedHeightTotal = pillFrame.height + expandedDropDown

        let controller = NotchHoverController(
            pillHeight: pillFrame.height,
            collapsedWidth: collapsedWidth,
            expandedWidth: expandedWidth,
            expandedHeight: expandedHeightTotal,
            screenFrame: screenFrame
        )
        self.hoverController = controller

        let rootView = NotchOverlayView(
            metrics: metrics,
            expandedWidth: expandedWidth,
            expandedDropDown: expandedDropDown
        )
        .environmentObject(appState)
        .environmentObject(controller)
        .environmentObject(nowPlaying)
        .environmentObject(LocalizationService.shared)

        let hosting = NSHostingView(rootView: rootView)
        // Disable NSHostingView's automatic window-size sync.
        // Without this, SwiftUI tries to animate the window frame
        // during layout and collides with our fixed-size model,
        // causing AppKit layout exceptions on macOS 26.
        hosting.sizingOptions = []
        panel.contentView = hosting
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        controller.startMonitoring(panel: panel)

        self.window = panel
    }

    private func teardownWindow() {
        hoverController?.stopMonitoring()
        hoverController = nil
        if let window {
            window.orderOut(nil)
            window.contentView = nil
        }
        window = nil
    }

    // MARK: - Screen change handling

    private func subscribeToScreenChanges() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.handleScreenChange()
            }
        }
    }

    private func handleScreenChange() {
        teardownWindow()
        buildAndPresentWindow()
    }
}

/// NSPanel subclass — `canBecomeKey = true` so buttons inside the
/// expanded panel can receive focus and clicks.
final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
