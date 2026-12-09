import AppKit

/// Describes the on-screen pill that Vigil renders at the top of the main
/// display. On notched MacBooks this pill matches the physical notch
/// exactly; on non-notched Macs it is a synthetic 200-pt wide pill
/// centered at the top of the menu bar.
struct PillMetrics: Equatable {
    /// True iff the current main screen has a physical notch.
    let hasPhysicalNotch: Bool
    /// Frame of the pill in *global* screen coordinates (AppKit's
    /// origin-at-bottom-left convention).
    let frame: NSRect
    /// The vertical distance from the top of the pill to the first line
    /// of expanded-panel content. Equals the pill height (= the strip
    /// that must be reserved for the notch) plus an 8-pt breathing gap
    /// so the header never hugs the notch curvature.
    let contentTopPadding: CGFloat
}

/// Detects whether the current Mac has a physical notch and computes the
/// runtime `PillMetrics` for the overlay.
///
/// Width on notched Macs is derived from
/// `auxiliaryTopLeftArea` / `auxiliaryTopRightArea` — these rects describe
/// the menu-bar strips on either side of the notch, so the gap between
/// them is the notch width. Height comes from `safeAreaInsets.top`.
///
/// On non-notched Macs we fall back to a synthetic pill whose height
/// equals the system menu bar thickness.
enum NotchDetector {

    /// Convenience boolean — retained so other code can branch without
    /// building a full `PillMetrics`.
    static var hasNotch: Bool {
        (NSScreen.main?.safeAreaInsets.top ?? 0) > 0
    }

    /// Synthesized pill width used when there is no physical notch.
    static let fallbackPillWidth: CGFloat = 200

    /// Breathing room between the bottom of the physical notch and the
    /// first line of panel content. The user-facing spec is "8–12 pt"; we
    /// pick 10 as the mid-point.
    static let contentBreathingRoom: CGFloat = 10

    /// Compute the current pill metrics for the main screen.
    /// Returns nil only if there is no main screen at all (headless).
    static func metrics() -> PillMetrics? {
        guard let screen = NSScreen.main else { return nil }
        let fullFrame = screen.frame

        let notchHeight = screen.safeAreaInsets.top
        let hasPhysicalNotch = notchHeight > 0

        if hasPhysicalNotch {
            // Derive the real notch width from the auxiliary top areas.
            // leftAux.maxX  = right edge of the left menu-bar strip
            //               = left edge of the notch
            // rightAux.minX = left edge of the right menu-bar strip
            //               = right edge of the notch
            let leftAuxMaxX: CGFloat = screen.auxiliaryTopLeftArea?.maxX
                ?? (fullFrame.midX - fallbackPillWidth / 2)
            let rightAuxMinX: CGFloat = screen.auxiliaryTopRightArea?.minX
                ?? (fullFrame.midX + fallbackPillWidth / 2)

            let notchWidth = max(0, rightAuxMinX - leftAuxMaxX)
            // If the aux areas are missing (can happen on some virtual
            // displays), fall back to a sensible width centered on screen.
            let pillWidth = notchWidth > 0 ? notchWidth : fallbackPillWidth

            let frame = NSRect(
                x: fullFrame.midX - pillWidth / 2,
                y: fullFrame.maxY - notchHeight,
                width: pillWidth,
                height: notchHeight
            )

            return PillMetrics(
                hasPhysicalNotch: true,
                frame: frame,
                contentTopPadding: notchHeight + contentBreathingRoom
            )
        } else {
            // No physical notch: synthesize a pill over the menu bar.
            let menuBarHeight = NSStatusBar.system.thickness
            let frame = NSRect(
                x: fullFrame.midX - fallbackPillWidth / 2,
                y: fullFrame.maxY - menuBarHeight,
                width: fallbackPillWidth,
                height: menuBarHeight
            )
            return PillMetrics(
                hasPhysicalNotch: false,
                frame: frame,
                contentTopPadding: menuBarHeight + contentBreathingRoom
            )
        }
    }
}
