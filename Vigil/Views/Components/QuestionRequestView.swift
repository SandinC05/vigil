import SwiftUI

/// Inline `AskUserQuestion` prompt shown in the expanded notch panel.
///
/// Layout (from the design mockup):
///
/// ```
///   💬 Claude asks
///   Which deployment target?
///   ┌──────────────────────┐
///   │ ⌘1  Production       │
///   │ ⌘2  Staging          │
///   │ ⌘3  Local only       │
///   └──────────────────────┘
/// ```
///
/// Keyboard shortcuts (⌘1..⌘9) fire the matching option; Escape
/// cancels the prompt (vigil-hook translates that into "User
/// cancelled" feedback for the model).
struct QuestionRequestView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var hoverController: NotchHoverController
    @EnvironmentObject private var loc: LocalizationService

    let request: QuestionRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            questionText
            optionList
        }
        .padding(.horizontal, PillPadding.horizontal)
        .padding(.top, PillPadding.topInner)
        .padding(.bottom, PillPadding.bottomInner)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 7) {
            Image(systemName: "bubble.left.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(headerTint)

            Text(request.header ?? loc.t(.question_defaultHeader))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(headerTint)

            Spacer()

            if appState.pendingQuestions.count > 1 {
                Text(loc.t(.question_queued, "\(appState.pendingQuestions.count)"))
                    .font(.system(size: 10, weight: .regular, design: .rounded))
                    .foregroundStyle(.white.opacity(0.42))
            }
        }
    }

    /// Same cyan we see in the design mockup — distinct from the
    /// amber dot used for permission requests so the two prompt
    /// types are instantly distinguishable at a glance.
    private var headerTint: Color {
        Color(red: 0.38, green: 0.78, blue: 0.92)
    }

    // MARK: - Question text

    private var questionText: some View {
        Text(request.question)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white.opacity(0.94))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Options

    private var optionList: some View {
        VStack(spacing: 6) {
            ForEach(Array(request.options.enumerated()), id: \.element.id) { index, option in
                optionRow(index: index, option: option)
            }
        }
    }

    private func optionRow(index: Int, option: QuestionOption) -> some View {
        Button {
            resolve(with: option.label)
        } label: {
            HStack(spacing: 10) {
                shortcutBadge(number: index + 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.94))
                    if let desc = option.description, !desc.isEmpty {
                        Text(desc)
                            .font(.system(size: 10.5, weight: .regular))
                            .foregroundStyle(.white.opacity(0.52))
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.06))
            )
        }
        .buttonStyle(.plain)
        // Bind ⌘1..⌘9. Anything past the 9th option is still
        // clickable but has no shortcut; AskUserQuestion is rarely
        // that long in practice.
        .keyboardShortcut(shortcutKey(for: index + 1), modifiers: .command)
    }

    /// Small dark-teal square with the ⌘N shortcut, mirroring the
    /// mockup. Uses monospaced digit so multi-digit indices don't
    /// jitter the row width.
    private func shortcutBadge(number: Int) -> some View {
        HStack(spacing: 1) {
            Image(systemName: "command")
                .font(.system(size: 8.5, weight: .bold))
                .foregroundStyle(Color(red: 0.55, green: 0.82, blue: 0.92))
            Text("\(number)")
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color(red: 0.55, green: 0.82, blue: 0.92))
        }
        .frame(width: 26, height: 22)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(red: 0.12, green: 0.28, blue: 0.34).opacity(0.9))
        )
    }

    /// Maps a 1-based option index to a `KeyEquivalent` for
    /// `.keyboardShortcut`. SwiftUI doesn't offer a built-in
    /// Int-to-KeyEquivalent converter, so we build it from the digit
    /// character. Falls back to `.return` for indices beyond 9 so
    /// the modifier is still well-formed (even if unreachable).
    private func shortcutKey(for number: Int) -> KeyEquivalent {
        guard (1...9).contains(number) else { return .return }
        return KeyEquivalent(Character("\(number)"))
    }

    // MARK: - Resolution

    private func resolve(with answer: String?) {
        PermissionResolver.shared.resolveQuestion(id: request.id, with: answer)

        // Force the island closed now, bypassing the cursor check.
        // The user just clicked an option inside the expanded panel,
        // so their cursor is very likely still over the expanded
        // area — the normal hover logic would read that as "keep
        // open" and the user would see the regular Vigil panel
        // appear once the question is removed from the queue.
        // `forceClose()` also suppresses hover-reopen for ~600ms
        // so the close animation actually completes.
        hoverController.forceClose()

        // Keep the question visible during the close animation so
        // the content-swap to the regular Vigil panel happens
        // behind the already-collapsed pill mask. Purge after the
        // 400ms close animation + a small grace.
        let questionId = request.id
        appState.activeQuestionResolution = ResolvedQuestion(
            questionId: questionId,
            answer: answer
        )
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            appState.pendingQuestions.removeAll { $0.id == questionId }
            appState.activeQuestionResolution = nil
        }
    }
}
