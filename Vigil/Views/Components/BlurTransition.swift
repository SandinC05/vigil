import SwiftUI

/// A custom `AnyTransition` that interpolates a Gaussian blur radius in
/// and out, so a view can "emerge" from a blurred state instead of
/// popping into place.
///
/// Ported from DynamicNotchKit's BlurModifier trick — combining this
/// with `.dnkScale(y: 0.6, anchor: .top)` and `.opacity` is what gives
/// their expanded panel content the liquid, native-feeling reveal.
/// We use the same compound transition on Vigil's expanded card.
struct BlurTransitionModifier: ViewModifier {
    let radius: CGFloat

    func body(content: Content) -> some View {
        content.blur(radius: radius)
    }
}

/// Non-uniform scale transition modifier. SwiftUI's built-in
/// `.scale(scale:anchor:)` scales uniformly on both axes, but DNK's
/// expanded content reveal uses `y: 0.6, x: 1.0` — it grows
/// vertically from the top like a drawer dropping down, without
/// squashing horizontally. This is a straight port of DNK's
/// `ScaleModifier` / `AnyTransition.scale(x:y:anchor:)`.
struct AxisScaleModifier: ViewModifier {
    let xScale: CGFloat
    let yScale: CGFloat
    let anchor: UnitPoint

    func body(content: Content) -> some View {
        content.scaleEffect(x: xScale, y: yScale, anchor: anchor)
    }
}

extension AnyTransition {
    /// Transition that blurs `radius` points on insertion/removal,
    /// clearing to zero blur at identity.
    static func blur(radius: CGFloat) -> AnyTransition {
        .modifier(
            active: BlurTransitionModifier(radius: radius),
            identity: BlurTransitionModifier(radius: 0)
        )
    }

    /// Non-uniform scale transition. `x` and `y` can differ, so you
    /// can drop the view in vertically (`y: 0.6`) without collapsing
    /// its width. Ported from DynamicNotchKit.
    static func dnkScale(
        x: CGFloat = 1,
        y: CGFloat = 1,
        anchor: UnitPoint = .center
    ) -> AnyTransition {
        .modifier(
            active: AxisScaleModifier(xScale: x, yScale: y, anchor: anchor),
            identity: AxisScaleModifier(xScale: 1, yScale: 1, anchor: anchor)
        )
    }
}
