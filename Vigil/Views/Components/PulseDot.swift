import SwiftUI

/// Animated "ping" indicator — a solid dot with a halo that expands and
/// fades on a loop. Used to signal liveness (working agents, active mode).
///
/// Heavy inspiration from the classic Apple Maps "current location" dot
/// and the Messages typing indicator — small, restrained, and just
/// noticeable enough that the eye knows the system is alive.
struct PulseDot: View {
    let color: Color
    var size: CGFloat = 8

    @State private var animating = false

    var body: some View {
        ZStack {
            // Outer expanding halo. Resets to scale 1 / opacity 1 and
            // animates to scale 2.6 / opacity 0 forever.
            Circle()
                .fill(color.opacity(0.55))
                .scaleEffect(animating ? 2.6 : 1.0)
                .opacity(animating ? 0 : 0.7)

            // Core dot with a tight glow.
            Circle()
                .fill(color)
                .shadow(color: color.opacity(0.9), radius: 3)
        }
        .frame(width: size, height: size)
        .onAppear {
            // A single long, slow pulse looks more alive than a fast one.
            // `.repeatForever(autoreverses: false)` gives the ping feel.
            withAnimation(
                .easeOut(duration: 1.6)
                .repeatForever(autoreverses: false)
            ) {
                animating = true
            }
        }
    }
}
