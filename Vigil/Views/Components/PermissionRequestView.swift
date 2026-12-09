import SwiftUI

/// Inline permission prompt shown in the expanded notch panel.
///
/// Mirrors the mockup from the design spec:
///
/// ```
///   ● Permission Request
///   ⚠ Edit src/auth/middleware.ts
///   ┌────────────────────────────┐
///   │ 12  const verify = (token)│
///   │ 13- jwt.verify(token);    │
///   │ 13+ if (!token) throw new │
///   │ +3 -1                     │
///   └────────────────────────────┘
///   [ Deny ⌘N ]   [ Allow ⌘Y ]
/// ```
///
/// Keyboard shortcuts (⌘Y / ⌘N) are installed via `.keyboardShortcut`
/// on the buttons, so they fire whenever the panel is the key window.
struct PermissionRequestView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var loc: LocalizationService

    let request: PermissionRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            contextRow
            toolSummary

            if request.hasDiff {
                diffView
            } else if let command = request.command, !command.isEmpty {
                commandBlock(command)
            } else if let content = request.contentPreview, !content.isEmpty {
                commandBlock(content)
            } else if let details = request.details, !details.isEmpty {
                // Fallback for tools without a dedicated column
                // (Grep, Glob, WebFetch, TodoWrite, etc.) — the hook
                // passes their tool_input as pretty JSON so the user
                // at least sees the pattern / url / options.
                commandBlock(details)
            }

            actionRow
        }
        // Padding pulled from `PillPadding` so this view stays in
        // lockstep with the expanded island (header, agent list,
        // now playing). Any future tweak lands in one place.
        .padding(.horizontal, PillPadding.horizontal)
        .padding(.top, PillPadding.topInner)
        .padding(.bottom, PillPadding.bottomInner)
    }

    /// Agent that originated the request, looked up by PID. May be
    /// nil if the hook fired faster than `ProcessMonitor` indexed the
    /// process, or on synthetic/test requests without a live PID.
    private var originAgent: Agent? {
        guard let pid = request.pid else { return nil }
        return appState.agents.first { $0.pid == pid }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Color(red: 1.0, green: 0.78, blue: 0.35))
                .frame(width: 6, height: 6)

            Text(loc.t(.permission_title))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))

            Spacer()

            if appState.pendingRequests.count > 1 {
                Text(loc.t(.permission_queued, "\(appState.pendingRequests.count)"))
                    .font(.system(size: 10, weight: .regular, design: .rounded))
                    .foregroundStyle(.white.opacity(0.42))
            }
        }
    }

    /// "Who / Where" row — compact pills showing the agent kind, the
    /// project folder, and the terminal host that launched it. Mirrors
    /// the badge row from the mockup (Claude · iTerm · 28m).
    private var contextRow: some View {
        HStack(spacing: 6) {
            if let kind = originAgent?.kind {
                badgePill(
                    label: kind.shortLabel,
                    icon: kindSymbol(kind),
                    tint: kindTint(kind)
                )
            }

            if let project = request.projectName {
                badgePill(
                    label: project,
                    icon: "folder.fill",
                    tint: Color.white.opacity(0.55)
                )
            }

            if let terminal = originAgent?.terminalHost {
                badgePill(
                    label: terminal,
                    icon: "terminal.fill",
                    tint: Color.white.opacity(0.55)
                )
            }

            Spacer(minLength: 0)
        }
    }

    private func badgePill(label: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(tint)
            Text(label)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.88))
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(Color.white.opacity(0.08))
        )
    }

    private func kindSymbol(_ kind: AgentKind) -> String {
        // Claude uses our pixel-invader elsewhere, but SF Symbols in
        // an inline badge keep visual weight consistent across the
        // three pills. The shape is incidental; the color carries the
        // identity.
        switch kind {
        case .claudeCode: return "bolt.fill"
        case .codex:      return "chevron.left.forwardslash.chevron.right"
        case .geminiCLI:  return "diamond.fill"
        }
    }

    private func kindTint(_ kind: AgentKind) -> Color {
        switch kind {
        case .claudeCode: return Color(red: 0.98, green: 0.58, blue: 0.32)
        case .codex:      return Color(red: 0.38, green: 0.88, blue: 0.58)
        case .geminiCLI:  return Color(red: 0.55, green: 0.72, blue: 1.0)
        }
    }

    // MARK: - Tool summary row

    private var toolSummary: some View {
        HStack(spacing: 6) {
            Image(systemName: toolIcon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(toolTint)

            Text(request.toolName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))

            if let path = request.filePath, !path.isEmpty {
                Text(shortPath(path))
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.68))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 0)
        }
    }

    /// SF Symbol that represents the kind of tool being requested.
    private var toolIcon: String {
        switch request.toolName {
        case "Edit", "MultiEdit": return "pencil"
        case "Write":             return "square.and.pencil"
        case "Read":              return "doc.text"
        case "Bash":              return "terminal"
        default:                  return "exclamationmark.triangle"
        }
    }

    private var toolTint: Color {
        switch request.toolName {
        case "Edit", "MultiEdit", "Write": return Color(red: 0.98, green: 0.70, blue: 0.32)
        case "Bash":                        return Color(red: 0.55, green: 0.78, blue: 0.98)
        default:                            return .yellow
        }
    }

    /// Shorten a long absolute path by showing the last two segments.
    /// Full path would wrap the 440pt panel.
    private func shortPath(_ path: String) -> String {
        let parts = path.split(separator: "/")
        if parts.count <= 2 { return path }
        return parts.suffix(2).joined(separator: "/")
    }

    // MARK: - Diff

    private var diffView: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(diffLines.enumerated()), id: \.offset) { _, line in
                diffRow(line)
            }

            HStack(spacing: 8) {
                Text("+\(addedCount)")
                    .foregroundStyle(Color(red: 0.38, green: 0.82, blue: 0.52))
                Text("-\(removedCount)")
                    .foregroundStyle(Color(red: 0.95, green: 0.48, blue: 0.48))
            }
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 10)
            .padding(.top, 6)
            .padding(.bottom, 6)
        }
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
    }

    private func diffRow(_ line: DiffLine) -> some View {
        HStack(spacing: 8) {
            Text(line.sign)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .frame(width: 10)
                .foregroundStyle(line.signColor)

            Text(line.text)
                .font(.system(size: 11, weight: .regular, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(line.textColor)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 2)
        .background(line.rowBackground)
    }

    /// First 6 diff lines are rendered — the panel is compact and the
    /// user just needs a gist. For bigger changes they should fall
    /// back to the terminal.
    private var diffLines: [DiffLine] {
        guard let oldStr = request.oldString, let newStr = request.newString else {
            return []
        }
        var lines: [DiffLine] = []
        for line in oldStr.split(separator: "\n", omittingEmptySubsequences: false).prefix(3) {
            lines.append(DiffLine(sign: "-", text: String(line), kind: .removed))
        }
        for line in newStr.split(separator: "\n", omittingEmptySubsequences: false).prefix(3) {
            lines.append(DiffLine(sign: "+", text: String(line), kind: .added))
        }
        return lines
    }

    private var addedCount: Int {
        request.newString?.split(separator: "\n").count ?? 0
    }
    private var removedCount: Int {
        request.oldString?.split(separator: "\n").count ?? 0
    }

    // MARK: - Command block (Bash and friends)

    /// Plain-text block for Bash commands and Write-tool previews.
    ///
    /// No more `ScrollView` + `maxHeight: 110` — that combo reserved
    /// 110pt even when the command was 3 lines long, producing a big
    /// empty area inside the block that read as "too much space below
    /// the content" relative to the Edit/diff layout. Instead, the
    /// Text sizes to its intrinsic height with `lineLimit(6)` as the
    /// safety valve for genuinely long commands.
    private func commandBlock(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .regular, design: .monospaced))
            .foregroundStyle(.white.opacity(0.86))
            .lineLimit(6)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.04))
            )
    }

    // MARK: - Actions

    private var actionRow: some View {
        HStack(spacing: 8) {
            Button {
                resolve(.deny)
            } label: {
                Label(loc.t(.permission_deny), systemImage: "xmark")
                    .labelStyle(.titleOnly)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                    )
                    .overlay(shortcutBadge("⌘N"), alignment: .trailing)
            }
            .buttonStyle(.plain)
            .keyboardShortcut("n", modifiers: .command)

            Button {
                resolve(.approve)
            } label: {
                Label(loc.t(.permission_allow), systemImage: "checkmark")
                    .labelStyle(.titleOnly)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.black.opacity(0.92))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(0.95))
                    )
                    .overlay(shortcutBadge("⌘Y", dark: true), alignment: .trailing)
            }
            .buttonStyle(.plain)
            .keyboardShortcut("y", modifiers: .command)
        }
    }

    /// Subtle trailing ⌘-key hint inside each action button.
    private func shortcutBadge(_ text: String, dark: Bool = false) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold, design: .rounded))
            .foregroundStyle(
                dark ? Color.black.opacity(0.45) : Color.white.opacity(0.38)
            )
            .padding(.trailing, 10)
    }

    // MARK: - Actions plumbing

    private func resolve(_ decision: PermissionDecision) {
        // Unblock the socket handler immediately — the agent shouldn't
        // wait for the confirmation animation.
        PermissionResolver.shared.resolve(id: request.id, with: decision)
        // Publish the confirmation at the app-state level so the
        // overlay can render a *compact* pill (not the full 440pt
        // expanded panel we used for the request). Keeping this on
        // AppState rather than a local @State lets `NotchOverlayView`
        // switch its content/sizing atomically with the click.
        let requestId = request.id
        withAnimation(.smooth(duration: 0.25)) {
            appState.activeResolution = ResolvedDecision(
                requestId: requestId,
                decision: decision
            )
        }
        // After a short display window, clear the confirmation and
        // remove the request from the queue. `isForcedOpen` flips off
        // when the queue is empty and the pill collapses via its
        // normal cursor-driven logic.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            withAnimation(.smooth(duration: 0.3)) {
                appState.activeResolution = nil
                appState.pendingRequests.removeAll { $0.id == requestId }
            }
        }
    }
}

/// One rendered row of the inline diff preview.
private struct DiffLine {
    enum Kind {
        case added, removed
    }
    let sign: String
    let text: String
    let kind: Kind

    var signColor: Color {
        switch kind {
        case .added:   return Color(red: 0.38, green: 0.82, blue: 0.52)
        case .removed: return Color(red: 0.95, green: 0.48, blue: 0.48)
        }
    }

    var textColor: Color {
        switch kind {
        case .added:   return .white.opacity(0.92)
        case .removed: return .white.opacity(0.62)
        }
    }

    var rowBackground: Color {
        switch kind {
        case .added:   return Color(red: 0.20, green: 0.55, blue: 0.35).opacity(0.18)
        case .removed: return Color(red: 0.60, green: 0.22, blue: 0.22).opacity(0.18)
        }
    }
}
