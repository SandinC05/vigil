import Foundation

/// Pure decision engine — given a mode and an incoming permission request,
/// returns whether to approve, deny, or surface it to the user.
///
/// This type has zero state and zero side effects, so it is trivially unit
/// testable. The `SocketServer` injects it into each request handler.
struct PermissionEvaluator {

    /// Single tokens that flag a command as destructive. Matched on
    /// word boundaries (so `format-check` doesn't trip `format`).
    ///
    /// Kept intentionally conservative: better to prompt the user on
    /// an edge case than to silently auto-approve something nasty.
    ///
    /// Categories:
    ///   • File / disk destruction — rm family, dd, mkfs, shred, …
    ///   • Database destruction — drop, truncate, delete
    ///   • Privilege escalation — sudo (root is always worth a beat)
    ///   • Dynamic execution — eval
    ///   • System state — halt, reboot, shutdown, poweroff, killall
    ///   • Fork bombs — the classic `:(){ :|:& };:` prefix
    static let destructiveTokens: Set<String> = [
        "rm", "rmdir", "unlink",
        "delete",
        "drop",        // DROP TABLE …
        "truncate",
        "format",
        "mkfs",
        "dd",
        "shred",
        "sudo",
        "eval",
        "halt",
        "reboot",
        "shutdown",
        "poweroff",
        "killall",
        ":(){",        // classic fork bomb prefix
    ]

    /// Regex patterns for destructive constructs that span multiple
    /// tokens. Checked alongside `destructiveTokens` — if any match,
    /// GUARD escalates to a manual prompt.
    ///
    /// Entries here target:
    ///   • Pipe-to-shell (curl / wget piped into sh / bash / zsh) —
    ///     the #1 prompt-injection vector for coding agents.
    ///   • Git operations that destroy work or rewrite remote
    ///     history: push --force, reset --hard, clean -f, branch -D.
    ///
    /// Case-insensitive; the input is already lowercased before
    /// matching. Patterns use `\b` word boundaries where relevant
    /// so `gitopia` won't trip `git`.
    static let destructivePatterns: [String] = [
        // curl / wget piped into a shell. Allows arbitrary args and
        // whitespace between them and the pipe.
        #"\bcurl\b[^|]*\|\s*(sh|bash|zsh|fish)\b"#,
        #"\bwget\b[^|]*\|\s*(sh|bash|zsh|fish)\b"#,
        // Git work destruction.
        #"\bgit\s+push\s+(--force\b|-f\b)"#,
        #"\bgit\s+reset\s+--hard\b"#,
        #"\bgit\s+clean\s+-[a-z]*f"#,     // -f, -fd, -fdx, etc.
        #"\bgit\s+branch\s+-D\b"#,
    ]

    func evaluate(mode: VigilMode, request: PermissionRequest) -> PermissionDecision {
        switch mode {
        case .off:
            // Manual-approval flow: the socket handler suspends on a
            // `PermissionResolver` callback and surfaces the request
            // in Vigil's expanded panel. The user's Allow / Deny click
            // resumes the handler with a concrete decision.
            return .ask

        case .full:
            return .approve

        case .guardMode:
            // GUARD auto-approves normal commands and escalates
            // destructive-looking ones to a manual prompt — same
            // Allow/Deny UI as OFF mode, just scoped to the
            // suspicious cases. Silent deny was the old behavior
            // and it hid intent from the user (you'd see Claude
            // fail a step with no idea why).
            if Self.isDestructive(request: request) {
                return .ask
            }
            return .approve
        }
    }

    /// True when the request references any destructive construct.
    ///
    /// Runs three passes over `request.command`:
    ///   1. **Token split** — the usual case. Shell separators
    ///      (`|`, `;`, `&`, …) are treated as breaks so
    ///      `foo && rm -rf /` still catches `rm`.
    ///   2. **Word-boundary regex for single tokens** — catches
    ///      smushed / prefixed forms like `rm-rf` or `dd if=…`.
    ///   3. **Multi-token phrase patterns** — pipe-to-shell and git
    ///      force-destruction constructs defined in
    ///      `destructivePatterns`.
    ///
    /// We only inspect the `command` field. Claude Code's `Bash`
    /// tool is by far the most common vector; other tools surface
    /// their command-equivalent in the same field via the hook.
    static func isDestructive(request: PermissionRequest) -> Bool {
        guard let command = request.command?.lowercased(), !command.isEmpty else {
            return false
        }

        // Pass 1 — whole-token split.
        let separators = CharacterSet(charactersIn: " \t\n;|&()`'\"")
        let tokens = command
            .components(separatedBy: separators)
            .filter { !$0.isEmpty }

        for token in tokens {
            if destructiveTokens.contains(token) {
                return true
            }
        }

        // Pass 2 — word-boundary regex for single destructive tokens.
        for destructive in destructiveTokens {
            let pattern = "\\b\(NSRegularExpression.escapedPattern(for: destructive))\\b"
            if command.range(of: pattern, options: .regularExpression) != nil {
                return true
            }
        }

        // Pass 3 — phrase patterns (pipe-to-shell, git force-push, …).
        for pattern in destructivePatterns {
            if command.range(of: pattern, options: .regularExpression) != nil {
                return true
            }
        }

        return false
    }
}
