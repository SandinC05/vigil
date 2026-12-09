import SwiftUI

/// Compact inline mode chip that lives next to the Vigil wordmark in
/// the panel header, replacing the footer segmented control.
///
/// Soft native look — a small colored dot, the mode name in natural
/// case, and a quiet capsule background. No uppercase tracking, no
/// colored border, no loud glow. Click cycles off → guard → full.
struct ModeChipView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var loc: LocalizationService

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.28)) {
                appState.mode = appState.mode.next
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(appState.mode.tint)
                    .frame(width: 6, height: 6)

                Text(loc.t(appState.mode.localizationKey))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .contentTransition(.opacity)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(Color.white.opacity(0.06))
            )
        }
        .buttonStyle(.plain)
        .help(loc.t(appState.mode.next.localizationKey))
    }
}
