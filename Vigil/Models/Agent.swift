import Foundation

/// A single AI agent process that Vigil is tracking.
///
/// For the MVP Vigil tracks three kinds of agents. Only Claude Code
/// participates in the permission flow (via hooks); the others are detected
/// purely by scanning the process list so the user can see at a glance what
/// is running.
struct Agent: Identifiable, Equatable {
    let id: UUID
    let kind: AgentKind
    let pid: Int32
    var status: AgentStatus
    var lastActivity: Date
    /// Primary row title. In the MVP this is the basename of the agent's
    /// working directory (e.g. "Vigil", "my-project"), which is our best
    /// approximation of a "session name" without hooking into the agent
    /// for real task titles.
    var title: String
    /// Secondary row text — the shortened command line, path, or other
    /// hint. Rendered small and gray beneath the title.
    var subtitle: String?
    /// Name of the terminal emulator that hosts this agent
    /// (e.g. "iTerm", "Terminal", "Ghostty", "WezTerm", "kitty").
    /// Detected by walking the parent-process chain.
    var terminalHost: String?
    /// Last tool the agent ran, reported by the Claude Code PostToolUse
    /// hook. Used to draw the "live activity" line in the agent row.
    var lastTool: String?
    /// The most salient argument for the last tool (e.g. the file path
    /// for Write / Edit / Read, the first word of a Bash command, etc).
    var lastToolArg: String?
    /// Kernel-reported start time of the underlying process. Populated
    /// once when the agent is first discovered and never updated
    /// afterwards — it's what drives the session-age counter in the
    /// agent row ("how long has this claude been running?"). Optional
    /// because the `ps` lookup can fail on zombie / permission-denied
    /// processes; the row falls back to `lastActivity` in that case.
    var startedAt: Date?
    /// How this agent contributes to the IOKit PreventSystemSleep
    /// assertion held by `SleepAssertionService`. Different from a
    /// plain bool because the user picks a grace period — "keep
    /// awake while running, plus 30 minutes after it exits" — so
    /// the Mac doesn't doze off the instant claude finishes its
    /// last task.
    var keepAwake: KeepAwakeMode = .off

    init(
        id: UUID = UUID(),
        kind: AgentKind,
        pid: Int32,
        status: AgentStatus = .idle,
        lastActivity: Date = Date(),
        title: String,
        subtitle: String? = nil,
        terminalHost: String? = nil,
        lastTool: String? = nil,
        lastToolArg: String? = nil,
        startedAt: Date? = nil,
        keepAwake: KeepAwakeMode = .off
    ) {
        self.id = id
        self.kind = kind
        self.pid = pid
        self.status = status
        self.lastActivity = lastActivity
        self.title = title
        self.subtitle = subtitle
        self.terminalHost = terminalHost
        self.lastTool = lastTool
        self.lastToolArg = lastToolArg
        self.startedAt = startedAt
        self.keepAwake = keepAwake
    }

    /// Human-readable "live activity" string built from the last tool
    /// name and arg. Returns nil when there's nothing recent to show.
    ///
    /// The mapping covers the tools we see most often in real Claude
    /// Code sessions. Anything unrecognized falls through to a
    /// prettified CamelCase split (`ToolSearch` → "Tool search") so
    /// even brand-new tool names render as something a human can
    /// parse instead of raw identifiers.
    var liveActivityText: String? {
        guard let tool = lastTool else { return nil }
        let arg = lastToolArg ?? ""
        switch tool {
        // File / shell
        case "Bash":
            return arg.isEmpty ? "Running command" : "Running \(firstWord(of: arg))"
        case "Write":       return arg.isEmpty ? "Writing" : "Writing \(basename(arg))"
        case "Edit":        return arg.isEmpty ? "Editing" : "Editing \(basename(arg))"
        case "MultiEdit":   return arg.isEmpty ? "Editing" : "Editing \(basename(arg))"
        case "Read":        return arg.isEmpty ? "Reading" : "Reading \(basename(arg))"
        case "NotebookEdit": return "Editing notebook"
        // Search
        case "Grep":        return "Searching"
        case "Glob":        return "Listing files"
        case "ToolSearch":  return "Loading tool"
        // Web
        case "WebFetch", "WebSearch":
            return "Fetching web"
        // Planning / tasks / subagents
        case "TaskCreate", "TaskUpdate", "TaskList",
             "TaskGet", "TaskOutput", "TaskStop":
            return "Planning"
        case "ExitPlanMode", "EnterPlanMode":
            return "Planning"
        case "Agent":
            return "Spawning agent"
        case "SendMessage":
            return "Messaging agent"
        // Scheduling / automation
        case "CronCreate", "CronDelete", "CronList",
             "ScheduleWakeup", "RemoteTrigger":
            return "Scheduling"
        // User interaction (these usually go through the question
        // flow so rarely show up here, but handle it just in case)
        case "AskUserQuestion":
            return "Asking you"
        default:
            return Self.prettify(toolName: tool)
        }
    }

    /// Convert a `CamelCase` tool identifier into a human-readable
    /// phrase ("ToolSearch" → "Tool search"). Fallback for tools we
    /// haven't explicitly mapped — better than surfacing raw
    /// identifiers in the UI. MCP tools (prefixed `mcp__server__tool`)
    /// get their leaf name only so "mcp__github__create_pr" reads as
    /// "Create pr" instead of the full namespace.
    private static func prettify(toolName: String) -> String {
        var name = toolName
        // MCP convention: mcp__<server>__<tool>. Keep the tool part.
        if name.hasPrefix("mcp__"), let last = name.split(separator: "_").last {
            name = String(last)
        }
        // CamelCase / snake_case → spaced lower-case (first letter
        // capitalized).
        var result = ""
        for (i, char) in name.enumerated() {
            if char == "_" {
                result.append(" ")
            } else if char.isUppercase, i > 0, !result.hasSuffix(" ") {
                result.append(" ")
                result.append(Character(char.lowercased()))
            } else {
                result.append(char)
            }
        }
        // Capitalize the first character so "tool search" → "Tool search".
        return result.prefix(1).uppercased() + result.dropFirst()
    }

    private func firstWord(of command: String) -> String {
        command.split(separator: " ").first.map(String.init) ?? command
    }
    private func basename(_ path: String) -> String {
        (path as NSString).lastPathComponent
    }
}

enum AgentKind: String, Codable, CaseIterable {
    case claudeCode
    case codex
    case geminiCLI

    var displayName: String {
        switch self {
        case .claudeCode: return "Claude Code"
        case .codex:      return "Codex"
        case .geminiCLI:  return "Gemini CLI"
        }
    }

    /// Short label for pill-style badges in the agent card.
    var shortLabel: String {
        switch self {
        case .claudeCode: return "Claude"
        case .codex:      return "Codex"
        case .geminiCLI:  return "Gemini"
        }
    }

    /// SF Symbol used in the agent row.
    var symbol: String {
        switch self {
        case .claudeCode: return "sparkles"
        case .codex:      return "chevron.left.forwardslash.chevron.right"
        case .geminiCLI:  return "diamond"
        }
    }
}

enum AgentStatus: Equatable {
    case idle
    case working
    case awaitingApproval(request: PermissionRequest)
    case finished

    var label: String {
        switch self {
        case .idle:                return "Idle"
        case .working:             return "Working…"
        case .awaitingApproval:    return "Needs approval"
        case .finished:            return "Finished"
        }
    }
}
