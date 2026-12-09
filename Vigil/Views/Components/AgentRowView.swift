import SwiftUI
import AppKit

/// A single agent rendered as an inline row in the expanded panel.
///
/// Layout (two-line when there's live activity, one-line otherwise):
/// ```
///  ┌──┐  Title  ✏                    [Claude] [Terminal]  27s
///  │▣ │  Writing middleware.ts ▸                                     (live line)
///  └──┘
/// ```
///
/// Interaction:
///  • **Click row** → activates the terminal emulator that hosts this
///    agent, so the user can jump back to the session in one tap.
///  • **Pencil button** (visible on hover) → inline rename. The
///    auto-derived title is just the basename of the cwd; users often
///    want a friendlier label. The edit persists in-memory as long as
///    the agent's pid is alive — `ProcessMonitor.reconcile` preserves
///    existing agents by pid across its 2s scan tick.
struct AgentRowView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var loc: LocalizationService

    let agent: Agent

    @State private var now: Date = Date()
    @State private var isHovering: Bool = false
    @State private var isEditingTitle: Bool = false
    @State private var editedTitle: String = ""
    @FocusState private var titleFieldFocused: Bool
    private let elapsedTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            iconBadge
            titleBlock
            Spacer(minLength: 8)
            pills
            elapsedView
        }
        .padding(.horizontal, PillPadding.horizontal)
        .padding(.vertical, hasLiveActivity ? 8 : 9)
        .background(rowBackground)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
        // Tap anywhere on the row jumps to the terminal. The pencil
        // Button inside the row handles its own click and won't
        // trigger this — SwiftUI buttons consume their tap.
        .onTapGesture {
            guard !isEditingTitle else { return }
            focusTerminal()
        }
        .onReceive(elapsedTimer) { now = $0 }
    }

    // MARK: - Icon

    /// Per-kind glyph, tinted with the kind's accent color. No
    /// background box — the glyph sits directly on the panel so the
    /// row reads like a notification, not a chrome-y dashboard cell.
    @ViewBuilder
    private var iconBadge: some View {
        glyph
            .frame(width: 20, height: 20)
            .foregroundStyle(accentColor)
    }

    @ViewBuilder
    private var glyph: some View {
        switch agent.kind {
        case .claudeCode:
            InvaderGlyph(color: accentColor)
        case .codex:
            Image(systemName: "chevron.left.forwardslash.chevron.right")
                .font(.system(size: 13, weight: .bold))
                .symbolRenderingMode(.hierarchical)
        case .geminiCLI:
            Image(systemName: "sparkle")
                .font(.system(size: 15, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
        }
    }

    // MARK: - Title + live activity

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                if isEditingTitle {
                    TextField("", text: $editedTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .focused($titleFieldFocused)
                        .onSubmit(commitEdit)
                        .onChange(of: titleFieldFocused) { focused in
                            // Commit on blur so clicking away doesn't
                            // silently drop the user's edit.
                            if !focused { commitEdit() }
                        }
                        .onExitCommand(perform: cancelEdit)
                } else {
                    Text(displayTitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                if !isEditingTitle {
                    // Keep-awake is always visible when an active
                    // mode is set (so the user doesn't forget it's
                    // draining power) and only on hover when .off.
                    if agent.keepAwake.isActive || isHovering {
                        keepAwakeMenu
                    }
                    if isHovering {
                        renameButton
                    }
                }
            }

            if let activity = agent.liveActivityText {
                HStack(spacing: 4) {
                    Text(activity)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(liveActivityColor)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if isWorking {
                        LiveCaret(color: liveActivityColor)
                    }
                }
            }
        }
    }

    /// Small pencil button revealed on row hover. Kept inside the
    /// title HStack so it sits right after the current title text —
    /// feels like "edit this" rather than "row-level action".
    private var renameButton: some View {
        Button(action: startEdit) {
            Image(systemName: "pencil")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
                .frame(width: 16, height: 16)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
        .help(loc.t(.agent_rename_tooltip))
    }

    /// Cup button that opens the inline keep-awake picker. The
    /// picker itself takes over the whole expanded panel (see
    /// `KeepAwakePickerView`), which avoids the NSPopover + non-
    /// activating-panel trap where a native popover auto-dismisses
    /// the instant the cursor crosses into its own window.
    private var keepAwakeMenu: some View {
        Button {
            withAnimation(.smooth(duration: 0.28)) {
                appState.keepAwakePickerAgentID = agent.id
            }
        } label: {
            Image(systemName: agent.keepAwake.isActive
                  ? "cup.and.saucer.fill"
                  : "cup.and.saucer")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(agent.keepAwake.isActive
                                 ? keepAwakeActiveColor
                                 : .white.opacity(0.55))
                .frame(width: 16, height: 16)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(agent.keepAwake.isActive
                              ? keepAwakeActiveColor.opacity(0.18)
                              : Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
        .help(agent.keepAwake.isActive
              ? loc.t(.keepAwake_tooltip_on, agent.keepAwake.label)
              : loc.t(.keepAwake_tooltip_off))
    }

    private var keepAwakeActiveColor: Color {
        Color(red: 1.0, green: 0.78, blue: 0.35)
    }

    private var hasLiveActivity: Bool {
        agent.liveActivityText != nil
    }

    // MARK: - Pills

    /// Single-pill identity tag. Showing the terminal host ("Terminal",
    /// "iTerm", "Ghostty", ...) alongside the kind is noise — these
    /// agents only ever run in a terminal, so the extra pill was
    /// telling the user something already implied. `terminalHost`
    /// stays on the `Agent` model because the click-to-jump flow
    /// still needs it to find the right app.
    private var pills: some View {
        Pill(text: agent.kind.displayName)
    }

    // MARK: - Elapsed

    /// Elapsed time in a muted trailing label. When the agent is working,
    /// just tint the text in the live color instead of wrapping it in
    /// a capsule — the pulsing caret on the live activity line already
    /// does the heavy lifting for "this is live".
    private var elapsedView: some View {
        Text(elapsedText)
            .font(.system(size: 11, weight: .regular))
            .monospacedDigit()
            .foregroundStyle(
                isWorking ? liveActivityColor.opacity(0.85) : .white.opacity(0.38)
            )
            .frame(width: 36, alignment: .trailing)
    }

    // MARK: - Row background (hover)

    /// Soft hover fill — no stroke, no border. Just a quiet whisper
    /// of light behind the row to signal interactivity.
    private var rowBackground: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Color.white.opacity(isHovering ? 0.05 : 0))
            .padding(.horizontal, 2)
    }

    // MARK: - Derived

    private var isWorking: Bool {
        if case .working = agent.status { return true }
        return false
    }

    /// One color per agent kind. Tintes picked to read clearly on the
    /// pure-black pill while staying within each vendor's visual family.
    private var accentColor: Color {
        switch agent.kind {
        case .claudeCode: return Color(red: 0.98, green: 0.58, blue: 0.32) // Anthropic orange
        case .codex:      return Color(red: 0.38, green: 0.88, blue: 0.58) // OpenAI green
        case .geminiCLI:  return Color(red: 0.55, green: 0.72, blue: 1.00) // Google blue
        }
    }

    private var liveActivityColor: Color {
        Color(red: 0.40, green: 0.80, blue: 1.00)
    }

    /// Session age: how long this agent's process has been running.
    /// Falls back to `lastActivity` only when the kernel start time
    /// was unreachable (zombie, permission-denied), so for every
    /// normal case the label reads as "this terminal tab started N
    /// minutes ago" — the number the user actually wants.
    private var elapsedText: String {
        let reference = agent.startedAt ?? agent.lastActivity
        let delta = max(0, now.timeIntervalSince(reference))
        if delta < 60 { return "\(Int(delta))s" }
        if delta < 3600 { return "\(Int(delta / 60))m" }
        if delta < 86400 { return "\(Int(delta / 3600))h" }
        return "\(Int(delta / 86400))d"
    }

    // MARK: - Actions

    /// Effective display name for this agent. Reads from the
    /// app-wide `customTitles` dict (keyed by pid) so user renames
    /// survive any `ProcessMonitor.reconcile` pass that might
    /// otherwise evict the Agent struct and recreate it with the
    /// default cwd-derived title.
    private var displayTitle: String {
        appState.customTitles[agent.pid] ?? agent.title
    }

    private func startEdit() {
        editedTitle = displayTitle
        isEditingTitle = true
        // Schedule focus on the next runloop turn so the TextField
        // has been inserted into the view tree before it's asked to
        // become first responder.
        DispatchQueue.main.async {
            titleFieldFocused = true
        }
    }

    private func commitEdit() {
        guard isEditingTitle else { return }
        let trimmed = editedTitle.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            // Write to the pid-keyed custom title dict and, for
            // belt-and-suspenders, also the Agent struct so other
            // places that still read `agent.title` directly see
            // the same value.
            appState.customTitles[agent.pid] = trimmed
            if let idx = appState.agents.firstIndex(where: { $0.pid == agent.pid }) {
                appState.agents[idx].title = trimmed
            }
        }
        isEditingTitle = false
    }

    private func cancelEdit() {
        isEditingTitle = false
    }

    /// Bring the terminal emulator that hosts this agent to the
    /// foreground — and if the emulator has scripting support, go
    /// one level deeper and select the exact tab/session running
    /// this agent. Without the tab-focus step the user just gets
    /// dumped onto whichever tab was last active, which with 3+
    /// claude sessions open is rarely the one they wanted.
    ///
    /// The tab lookup works by matching the agent's controlling
    /// TTY (from `ps -o tty=`) against the TTY property Terminal
    /// and iTerm expose on each tab/session. Everything else falls
    /// back to plain app activation.
    private func focusTerminal() {
        guard let host = agent.terminalHost else { return }
        // Step 1: activate the app first. This avoids a flash where
        // AppleScript selects a tab but the app isn't frontmost yet.
        let running = NSWorkspace.shared.runningApplications
        let match = running.first { $0.localizedName == host }
            ?? running.first { ($0.localizedName ?? "").lowercased().contains(host.lowercased()) }
        match?.activate(options: [.activateIgnoringOtherApps])

        // Step 2: try to jump to the agent's specific tab. Runs off
        // the main thread — `osascript` is a child process and we
        // don't want to block the UI on IPC.
        TerminalTabFocus.jumpToTab(forPID: agent.pid, host: host)
    }
}

/// Cross-emulator helper that maps `(pid, host)` to a specific
/// terminal tab and brings it to front via AppleScript. Kept out
/// of `AgentRowView` so the view itself stays declarative.
///
/// Supported hosts:
///   • Terminal — native `tabs` collection with a `tty` property.
///   • iTerm / iTerm2 — sessions within tabs within windows, each
///     with their own `tty`.
///
/// Every other emulator (Ghostty, Warp, WezTerm, kitty, etc.) hits
/// the `default` branch and the helper is a no-op: the earlier
/// `NSRunningApplication.activate` call is the best we can do
/// without per-emulator remote-control APIs.
enum TerminalTabFocus {
    static func jumpToTab(forPID pid: Int32, host: String) {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let tty = controllingTTY(forPID: pid) else { return }
            let script: String?
            switch host {
            case "Terminal":
                script = terminalScript(tty: tty)
            case "iTerm", "iTerm2":
                script = iTermScript(tty: tty)
            default:
                script = nil
            }
            guard let script else { return }
            runAppleScript(script)
        }
    }

    /// `ps -o tty=` returns the short tty name (e.g. `ttys003`);
    /// Terminal / iTerm's AppleScript expose it as the full device
    /// path (`/dev/ttys003`), so we prepend `/dev/` here.
    private static func controllingTTY(forPID pid: Int32) -> String? {
        let task = Process()
        task.launchPath = "/bin/ps"
        task.arguments = ["-o", "tty=", "-p", "\(pid)"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
        } catch {
            return nil
        }
        task.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let raw = String(data: data, encoding: .utf8) else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "??" else { return nil }
        return "/dev/\(trimmed)"
    }

    /// Terminal.app's AppleScript: find the matching tab, select
    /// it, and bring its window forward. `set frontmost of w to
    /// true` promotes the window without disturbing tab order.
    private static func terminalScript(tty: String) -> String {
        """
        tell application "Terminal"
            activate
            repeat with w in windows
                repeat with t in tabs of w
                    if tty of t is "\(tty)" then
                        set selected of t to true
                        set frontmost of w to true
                        return
                    end if
                end repeat
            end repeat
        end tell
        """
    }

    /// iTerm2's AppleScript is nested one level deeper (sessions
    /// live inside tabs). `select` on a session switches both the
    /// session within its tab and its tab within its window.
    private static func iTermScript(tty: String) -> String {
        """
        tell application "iTerm"
            activate
            repeat with w in windows
                repeat with t in tabs of w
                    repeat with s in sessions of t
                        if tty of s is "\(tty)" then
                            select s
                            return
                        end if
                    end repeat
                end repeat
            end repeat
        end tell
        """
    }

    /// Shell out to `osascript` rather than using `NSAppleScript`.
    /// `NSAppleScript.executeAndReturnError` blocks the main thread
    /// for the full duration of the script (including any app
    /// launches AppleScript triggers), which stalls the notch
    /// animation noticeably on cold Terminal launches. `Process`
    /// runs in its own child and this call already lives on a
    /// background queue.
    private static func runAppleScript(_ source: String) {
        let task = Process()
        task.launchPath = "/usr/bin/osascript"
        task.arguments = ["-e", source]
        task.standardOutput = Pipe()
        task.standardError = Pipe()
        try? task.run()
        task.waitUntilExit()
    }
}

/// A blinking 1×7pt caret used at the end of the live activity line.
/// Gives the row a subtle "the agent is typing right now" pulse.
private struct LiveCaret: View {
    let color: Color
    @State private var visible = true

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(width: 1.5, height: 9)
            .opacity(visible ? 1 : 0)
            .onAppear {
                withAnimation(
                    .easeInOut(duration: 0.55).repeatForever(autoreverses: true)
                ) {
                    visible = false
                }
            }
    }
}

/// Neutral capsule tag used for the kind / host labels on an agent row.
/// Natural case, medium weight, no uppercase tracking — reads as part
/// of the row content, not a branded chip.
struct Pill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.white.opacity(0.65))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule().fill(Color.white.opacity(0.07))
            )
    }
}
