import SwiftUI

/// Placeholder logo — a rounded-square "eye" glyph in Vigil's palette.
/// Once real brand assets exist, swap this out for an Image from the asset
/// catalog; the rest of the UI references this view by name.
struct VigilLogoView: View {
    var size: CGFloat = 96

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.10, green: 0.11, blue: 0.14),
                                 Color(red: 0.18, green: 0.20, blue: 0.26)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: .black.opacity(0.5), radius: size * 0.08, y: size * 0.04)

            Image(systemName: "eye.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, .white.opacity(0.7)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .padding(size * 0.26)
        }
        .frame(width: size, height: size)
    }
}
