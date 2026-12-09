import Foundation

/// Installs and uninstalls the Vigil hooks in Claude Code's settings file.
///
/// Claude Code reads its configuration from `~/.claude/settings.json`. Hooks
/// live under `hooks.<EventName>`, which is an array of matcher objects.
/// Each matcher can fire one or more commands.
///
/// Vigil owns two entries, both tagged with `"name": "vigil"` so we can
/// find and replace them idempotently on upgrade or uninstall:
///
///   • `PreToolUse` → `vigil-hook`                 (permission gate)
///   • `Stop`       → `vigil-hook --event stop`    (finish chime)
///
/// All other user hooks are preserved untouched.
///
/// Layout written:
/// ```json
/// {
///   "hooks": {
///     "PreToolUse": [
///       { "matcher": "*", "name": "vigil",
///         "hooks": [ { "type": "command", "command": "/path/to/vigil-hook" } ] }
///     ],
///     "Stop": [
///       { "matcher": "*", "name": "vigil",
///         "hooks": [ { "type": "command", "command": "/path/to/vigil-hook --event stop" } ] }
///     ]
///   }
/// }
/// ```
enum ClaudeHookManager {

    /// Stable identifier we stamp on our hook entry so we can find it later.
    private static let hookName = "vigil"

    private static var settingsURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent(".claude/settings.json")
    }

    /// Self-heal: if the hooks are missing or point at a stale path
    /// (typical case: onboarding ran from a Debug build in DerivedData
    /// that has since been wiped, and Vigil is now running from a
    /// different bundle), rewrite them to point at the running bundle.
    /// No-op when the hooks already match.
    static func healIfNeeded() {
        guard let binaryPath = Bundle.main.path(
            forResource: "vigil-hook",
            ofType: nil,
            inDirectory: "Helpers"
        ) else { return }
        if isInstalled(binaryPath: binaryPath) { return }
        do {
            try install(binaryPath: binaryPath)
            NSLog("Vigil: re-wrote Claude hooks to \(binaryPath)")
        } catch {
            NSLog("Vigil: hook self-heal failed: \(error)")
        }
    }

    /// Ensure all three Vigil hooks (PreToolUse + PostToolUse + Stop)
    /// are present in `~/.claude/settings.json` and point at `binaryPath`.
    /// Creates the file if missing, merges with existing config if present.
    static func install(binaryPath: String) throws {
        var root = (try readSettings()) ?? [:]
        var hooks = (root["hooks"] as? [String: Any]) ?? [:]

        upsertHook(
            hooks: &hooks,
            event: "PreToolUse",
            command: binaryPath
        )
        upsertHook(
            hooks: &hooks,
            event: "PostToolUse",
            command: "\(binaryPath) --event posttool"
        )
        upsertHook(
            hooks: &hooks,
            event: "Stop",
            command: "\(binaryPath) --event stop"
        )

        root["hooks"] = hooks
        try writeSettings(root)
    }

    /// Remove all three Vigil hooks without touching the rest of the
    /// user's config.
    static func uninstall() throws {
        guard var root = (try readSettings()) else { return }
        guard var hooks = root["hooks"] as? [String: Any] else { return }

        removeHook(hooks: &hooks, event: "PreToolUse")
        removeHook(hooks: &hooks, event: "PostToolUse")
        removeHook(hooks: &hooks, event: "Stop")

        if hooks.isEmpty {
            root.removeValue(forKey: "hooks")
        } else {
            root["hooks"] = hooks
        }

        try writeSettings(root)
    }

    // MARK: - Hook mutation helpers

    /// Insert-or-replace the Vigil entry for a given event name.
    private static func upsertHook(
        hooks: inout [String: Any],
        event: String,
        command: String
    ) {
        var list = (hooks[event] as? [[String: Any]]) ?? []
        // Re-install is idempotent: drop any previous vigil entry first.
        // Match by `name` tag (current versions) OR by command path
        // referencing `vigil-hook` (legacy untagged entries + stale
        // DerivedData paths from earlier Debug builds).
        list.removeAll { isVigilEntry($0) }

        let entry: [String: Any] = [
            "matcher": "*",
            "name": hookName,
            "hooks": [
                [ "type": "command", "command": command ]
            ]
        ]
        list.append(entry)
        hooks[event] = list
    }

    private static func isVigilEntry(_ entry: [String: Any]) -> Bool {
        if (entry["name"] as? String) == hookName { return true }
        guard let inner = entry["hooks"] as? [[String: Any]] else { return false }
        return inner.contains { ($0["command"] as? String)?.contains("vigil-hook") == true }
    }

    private static func removeHook(hooks: inout [String: Any], event: String) {
        guard var list = hooks[event] as? [[String: Any]] else { return }
        list.removeAll { ($0["name"] as? String) == hookName }
        if list.isEmpty {
            hooks.removeValue(forKey: event)
        } else {
            hooks[event] = list
        }
    }

    /// True if all three Vigil hooks are installed and pointing at the
    /// expected commands for `binaryPath`.
    static func isInstalled(binaryPath: String) -> Bool {
        guard let root = try? readSettings(),
              let hooks = root["hooks"] as? [String: Any]
        else { return false }

        let preOK = hasVigilEntry(
            in: hooks["PreToolUse"] as? [[String: Any]],
            expectedCommand: binaryPath
        )
        let postOK = hasVigilEntry(
            in: hooks["PostToolUse"] as? [[String: Any]],
            expectedCommand: "\(binaryPath) --event posttool"
        )
        let stopOK = hasVigilEntry(
            in: hooks["Stop"] as? [[String: Any]],
            expectedCommand: "\(binaryPath) --event stop"
        )
        return preOK && postOK && stopOK
    }

    private static func hasVigilEntry(
        in list: [[String: Any]]?,
        expectedCommand: String
    ) -> Bool {
        guard let list else { return false }
        return list.contains { entry in
            guard (entry["name"] as? String) == hookName else { return false }
            guard let inner = entry["hooks"] as? [[String: Any]] else { return false }
            return inner.contains { ($0["command"] as? String) == expectedCommand }
        }
    }

    // MARK: - Read / write

    /// Reads `~/.claude/settings.json`. Returns nil if the file does not
    /// exist or does not contain a JSON object at the top level.
    private static func readSettings() throws -> [String: Any]? {
        let url = settingsURL
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        let obj = try JSONSerialization.jsonObject(with: data)
        return obj as? [String: Any]
    }

    private static func writeSettings(_ root: [String: Any]) throws {
        let url = settingsURL
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONSerialization.data(
            withJSONObject: root,
            options: [.prettyPrinted, .sortedKeys]
        )
        try data.write(to: url, options: .atomic)
    }
}
