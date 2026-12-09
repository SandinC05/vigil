import SwiftUI

/// Inline keep-awake mode picker shown in the expanded notch panel.
///
/// Layout mirrors the `PermissionRequestView` / `QuestionRequestView`
/// pattern: a header row, a prominent question line, and a stack of
/// selectable options. Picking a mode writes it to the agent and
/// clears the picker state; a "Cancel" row (and the close glyph on
/// the header) dismiss without changing anything.
///
/// Lives inside the panel rather than in an `NSPopover` because our
/// NSPanel is non-activating — native popovers on it lose focus the
/// instant the cursor moves and auto-dismiss, and the hover
/// controller collapses the pill behind them. Keeping the picker
/// inline sidesteps both problems.
struct KeepAwakePickerView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var loc: LocalizationService

    let agent: Agent

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            subtitle
            optionList
        }
        .padding(.horizontal, PillPadding.horizontal)
        .padding(.top, PillPadding.topInner)
        .padding(.bottom, PillPadding.bottomInner)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 7) {
            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)

            Text(loc.t(.keepAwake_title))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)

            Spacer()

            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(width: 18, height: 18)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                    )
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
        }
    }

    /// Warm amber — same color the cup icon uses when active, so
    /// picker header ↔ icon identity stays consistent.
    private var tint: Color {
        Color(red: 1.0, green: 0.78, blue: 0.35)
    }

    // MARK: - Subtitle

    private var subtitle: some View {
        Text(loc.t(.keepAwake_for, agent.title))
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white.opacity(0.94))
            .lineLimit(1)
            .truncationMode(.tail)
    }

    // MARK: - Options

    private var optionList: some View {
        VStack(spacing: 4) {
            row(mode: .off, label: loc.t(.keepAwake_off))
            row(mode: .whileRunning, label: loc.t(.keepAwake_whileRunning))
            row(mode: .gracePeriod(seconds: 15 * 60), label: loc.t(.keepAwake_plus15))
            row(mode: .gracePeriod(seconds: 30 * 60), label: loc.t(.keepAwake_plus30))
            row(mode: .gracePeriod(seconds: 60 * 60), label: loc.t(.keepAwake_plus60))
            row(mode: .gracePeriod(seconds: 2 * 60 * 60), label: loc.t(.keepAwake_plus120))
            row(mode: .untilStopped, label: loc.t(.keepAwake_untilStopped))
        }
    }

    private func row(mode: KeepAwakeMode, label: String) -> some View {
        let isSelected = agent.keepAwake == mode
        return Button {
            pick(mode)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(isSelected ? tint : .white.opacity(0.35))
                    .frame(width: 14)
                Text(label)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(.white.opacity(isSelected ? 0.95 : 0.78))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.white.opacity(isSelected ? 0.08 : 0.04))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actions

    private func pick(_ mode: KeepAwakeMode) {
        if let idx = appState.agents.firstIndex(where: { $0.pid == agent.pid }) {
            appState.agents[idx].keepAwake = mode
        }
        dismiss()
    }

    private func dismiss() {
        withAnimation(.smooth(duration: 0.25)) {
            appState.keepAwakePickerAgentID = nil
        }
    }
}
