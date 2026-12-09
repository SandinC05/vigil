import Foundation

/// A permission request raised by Claude Code through the PreToolUse hook.
///
/// The JSON payload Claude Code sends to hooks is richer than this; for the
/// MVP we keep only the fields the evaluator needs to make a decision and the
/// fields the UI needs to display it.
struct PermissionRequest: Equatable, Identifiable {
    let id: UUID
    let toolName: String
    /// The raw command or input the agent wants to run, if applicable
    /// (e.g. the `command` field of a Bash tool call).
    let command: String?
    /// Agent cwd at the moment the hook fired — useful context for the user.
    let cwd: String?
    /// Target file path for Edit / Write / Read tools.
    let filePath: String?
    /// For Edit tool: the text being replaced. Drives the "-" lines in
    /// the rendered diff.
    let oldString: String?
    /// For Edit tool: the replacement text. Drives the "+" lines.
    let newString: String?
    /// For Write tool: a preview of the file contents (first ~4KB).
    let contentPreview: String?
    /// Pretty-printed JSON of any tool_input fields the hook
    /// couldn't slot into a dedicated column. Used as a universal
    /// fallback rendering for tools that don't fit the Bash / Edit /
    /// Write / Read templates (Grep, Glob, WebFetch, TodoWrite, …).
    let details: String?
    /// PID of the Claude Code process that sent the hook. The UI
    /// cross-references `AppState.agents` by this to show terminal
    /// host and agent kind badges.
    let pid: Int32?
    let receivedAt: Date

    init(
        id: UUID = UUID(),
        toolName: String,
        command: String?,
        cwd: String?,
        filePath: String? = nil,
        oldString: String? = nil,
        newString: String? = nil,
        contentPreview: String? = nil,
        details: String? = nil,
        pid: Int32? = nil,
        receivedAt: Date = Date()
    ) {
        self.id = id
        self.toolName = toolName
        self.command = command
        self.cwd = cwd
        self.filePath = filePath
        self.oldString = oldString
        self.newString = newString
        self.contentPreview = contentPreview
        self.details = details
        self.pid = pid
        self.receivedAt = receivedAt
    }

    /// Basename of `cwd` — "Vigil" from "/Users/sandin/Development/Vigil".
    /// Best-guess project label when the hook doesn't carry one.
    var projectName: String? {
        guard let cwd, !cwd.isEmpty else { return nil }
        return (cwd as NSString).lastPathComponent
    }

    /// True when this request carries enough info to render a diff view.
    var hasDiff: Bool {
        oldString != nil && newString != nil
    }

    /// Human-readable summary shown in the log and panel title.
    var summary: String {
        if let filePath, !filePath.isEmpty { return filePath }
        if let command, !command.isEmpty { return command }
        return toolName
    }
}

/// The outcome the evaluator returns to the hook helper.
enum PermissionDecision: String, Codable {
    case approve
    case deny
    case ask  // surface in UI and wait for the user
}
