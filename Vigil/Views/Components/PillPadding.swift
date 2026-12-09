import CoreGraphics

/// Single source of truth for all padding used inside the notch pill.
///
/// Keeping these values in one place guarantees that the *Permission
/// Request*, the *expanded island* (header + agent list + now playing),
/// and the *confirmation bar* all share the same visual rhythm — no
/// one view can drift out of spec by tweaking its own magic number.
///
/// The pill is **responsive by design**: width is capped at the
/// expanded maximum but shrinks to content; height is driven entirely
/// by the intrinsic size of whatever is currently rendered. Preserving
/// that behaviour is more important than any single value below — if
/// you tweak a number, tweak all three padding categories (horizontal,
/// topInner, bottomOuter/bottomInner) together so the rhythm stays
/// balanced.
///
/// ### Visual math
///
/// Horizontal gap (pill edge → content):
///   `topCornerRadius` (15pt, part of the pill shape) + `horizontal`
///   = **~45pt visible**.
///
/// Bottom gap (pill edge → content):
///   `bottomOuter` + `bottomInner` = **~30pt visible**.
///   The `bottomCornerRadius` (20pt) of the shape eats ~15pt visually,
///   so 30pt of padding reads as roughly the same breathing room as
///   the 45pt horizontal — that's why the two values differ.
enum PillPadding {
    /// Horizontal inset applied inside every sub-view (permission
    /// request, expanded header, agent row, now playing mini player,
    /// empty-state illustration, etc).
    static let horizontal: CGFloat = 30

    /// Top padding inside the per-view content wrapper. Combined with
    /// the outer `.padding(.top, pillSize.height)` that reserves the
    /// physical notch strip, this gives a small breathing gap before
    /// the first line of content.
    static let topInner: CGFloat = 12

    /// Outer bottom padding applied in `NotchOverlayView` around the
    /// expanded content. Paired with `bottomInner` in per-view
    /// wrappers to produce the full gap below the last element.
    static let bottomOuter: CGFloat = 18

    /// Inner bottom padding applied per-view (permission request,
    /// header block, etc). Works with `bottomOuter` above.
    static let bottomInner: CGFloat = 12

    /// Leading inset for the row divider in the agent list. Sits past
    /// the row icon + spacing so the divider aligns with the row's
    /// title text column rather than the icon.
    static let rowDividerLeading: CGFloat = 62

    /// Trailing inset for the row divider. Matches `horizontal` so
    /// the right end of the divider lines up with the right edge of
    /// content in neighbouring rows.
    static let rowDividerTrailing: CGFloat = 30
}
