import SwiftUI

/// Segmented control for the three Vigil modes.
///
/// Compact styling — the active segment gets a subtle tinted fill and a
/// soft border, no glow. Sits quietly at the bottom of the panel so it
/// never competes with the agent list for attention.
///
/// A single `matchedGeometryEffect` capsule slides between segments on
/// change, matching the native feel of iOS/macOS segmented pickers.
struct ModeToggleView: View {
    @EnvironmentObject private var appState: AppState
    @Namespace private var selectionNamespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(VigilMode.allCases) { mode in
                segment(for: mode)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
    }

    @ViewBuilder
    private func segment(for mode: VigilMode) -> some View {
        let isActive = appState.mode == mode

        Button {
            withAnimation(.snappy(duration: 0.35)) {
                appState.mode = mode
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(mode.tint)
                    .frame(width: 5, height: 5)
                    .shadow(color: mode.tint.opacity(isActive ? 0.75 : 0.0),
                            radius: isActive ? 3 : 0)

                Text(mode.title)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(isActive ? .white : .white.opacity(0.50))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background {
                if isActive {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.white.opacity(0.07))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.09), lineWidth: 0.5)
                        )
                        .matchedGeometryEffect(id: "activeModePill", in: selectionNamespace)
                }
            }
        }
        .buttonStyle(.plain)
        .help(mode.summary)
    }
}
