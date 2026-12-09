import Foundation
import Combine

/// Periodically scans the process list for running AI agents and keeps
/// `AppState.agents` in sync.
///
/// For the MVP we only need detection — no inter-process state. We shell out
/// to `/bin/ps` every `interval` seconds, parse the output, and diff against
/// the current agent list. Claude Code agents that are already known via the
/// socket server (with richer status) are preserved; only discovery and
/// cleanup happen here.
@MainActor
final class ProcessMonitor {

    private let appState: AppState
    private let interval: TimeInterval
    private var timer: Timer?
    /// Background queue for the `ps` / `lsof` / `ps -o lstart=` calls.
    /// Running these on the main actor was costing the better part of
    /// 14% CPU because each tick spawned three or four subprocesses
    /// synchronously on the run loop. Hopping to a utility queue keeps
    /// the UI thread idle between ticks.
    private let scanQueue = DispatchQueue(label: "app.vigil.process-monitor", qos: .utility)
    /// Drops overlapping ticks if a scan ever takes longer than the
    /// interval (shouldn't, but if `lsof` stalls on a frozen agent we
    /// don't want a back-pressure pileup).
    private var scanInFlight = false

    init(appState: AppState, interval: TimeInterval = 2.0) {
        self.appState = appState
        self.interval = interval
    }

    func start() {
        stop()
        // Fire once immediately so the panel populates on launch.
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            // Timer callback is on the main run loop; hop to MainActor explicitly.
            Task { @MainActor in self?.tick() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Scan

    private func tick() {
        guard !scanInFlight else { return }
        scanInFlight = true
        // Snapshot the currently known pids on the main actor before
        // we hop to the background queue. The scan uses this to skip
        // the expensive per-pid `lsof` and `ps -o lstart=` lookups
        // when the agent is already known — for an idle Vigil with a
        // handful of agents that drops the steady-state cost by an
        // order of magnitude.
        let knownPIDs = Set(appState.agents.map(\.pid))
        scanQueue.async { [weak self] in
            let discovered = Self.scan(knownPIDs: knownPIDs)
            Task { @MainActor in
                guard let self else { return }
                self.scanInFlight = false
                self.reconcile(with: discovered)
            }
        }
    }

    /// Merge freshly discovered agents into `appState.agents`.
    ///
    /// Rules:
    ///  • If a process in the new scan matches an existing agent by pid, we
    ///    keep the existing agent (its status may come from the hook flow).
    ///  • New pids are appended as `.working` (Claude Code) or `.idle`.
    ///  • Pids that disappeared are removed.
    private func reconcile(with discovered: [DiscoveredProcess]) {
        var next: [Agent] = []

        for proc in discovered {
            if let existing = appState.agents.first(where: { $0.pid == proc.pid }) {
                next.append(existing)
            } else {
                next.append(
                    Agent(
                        kind: proc.kind,
                        pid: proc.pid,
                        status: .working,
                        title: proc.title,
                        subtitle: proc.subtitle,
                        terminalHost: proc.terminalHost,
                        startedAt: proc.startedAt
                    )
                )
            }
        }

        // Only publish when something actually changed, otherwise we thrash
        // the @Published and redraw the panel on every tick.
        if next.map(\.pid) != appState.agents.map(\.pid) {
            appState.agents = next
            // Garbage-collect rename entries whose pid no longer
            // exists so a future pid reuse doesn't inherit a stale
            // name. The customTitles map is keyed by pid and only
            // meaningful while that pid is alive.
            let livePIDs = Set(next.map(\.pid))
            appState.customTitles = appState.customTitles.filter {
                livePIDs.contains($0.key)
            }
        }
    }

    // MARK: - ps parsing

    private struct DiscoveredProcess {
        let pid: Int32
        let kind: AgentKind
        let title: String
        let subtitle: String?
        let terminalHost: String?
        /// Kernel-reported process start date, pulled once at discovery
        /// via `ps -o lstart=`. nil when the lookup fails.
        let startedAt: Date?
    }

    private struct PSRow {
        let pid: Int32
        let ppid: Int32
        let command: String
    }

    /// Runs `ps -Ao pid=,ppid=,command=`, classifies each row, and collapses
    /// child processes into their classified ancestor.
    ///
    /// This is the fix for the "one card per tool call" bug: Claude Code
    /// spawns short-lived helper processes, and every helper used to show
    /// up as its own agent card. We now keep only the topmost classified
    /// process within any chain — so a single Claude Code session renders
    /// as a single card regardless of how many children it fans out.
    ///
    /// `knownPIDs` lets the caller skip the per-pid `lsof` (cwd lookup)
    /// and `ps -o lstart=` (start time lookup) for processes that are
    /// already in the agent list — `reconcile` will preserve those
    /// entries verbatim, so the extra subprocesses would be wasted
    /// work. New pids still get the full enrichment.
    private static func scan(knownPIDs: Set<Int32> = []) -> [DiscoveredProcess] {
        let rows = runPS()

        // First pass: classify every candidate and drop known noise.
        var classified: [(row: PSRow, kind: AgentKind)] = []
        for row in rows {
            if row.command.contains("vigil-hook") { continue }
            guard let kind = classify(command: row.command) else { continue }
            classified.append((row, kind))
        }

        // Second pass: collapse by parent. For every classified process,
        // if its direct parent is ALSO classified, we skip it — the parent
        // is the representative of that session.
        let classifiedPIDs = Set(classified.map(\.row.pid))
        let roots = classified.filter { entry in
            !classifiedPIDs.contains(entry.row.ppid)
        }

        // Third pass: dedupe siblings that share the same parent PID and
        // the same agent kind (e.g. multiple node workers under one shell).
        // Keep the oldest (lowest pid) of each group.
        var seenGroups: Set<String> = []
        let deduped = roots
            .sorted { $0.row.pid < $1.row.pid }
            .filter { entry in
                let key = "\(entry.row.ppid)/\(entry.kind.rawValue)"
                if seenGroups.contains(key) { return false }
                seenGroups.insert(key)
                return true
            }

        // Index by pid for cheap parent-chain lookup when finding the
        // terminal emulator that hosts each classified agent.
        let rowsByPID = Dictionary(uniqueKeysWithValues: rows.map { ($0.pid, $0) })

        return deduped.map { entry in
            // For pids reconcile() will preserve verbatim, skip the
            // two expensive subprocess lookups. The returned title /
            // host / startedAt are placeholders that reconcile()
            // ignores anyway because the existing Agent stays.
            if knownPIDs.contains(entry.row.pid) {
                return DiscoveredProcess(
                    pid: entry.row.pid,
                    kind: entry.kind,
                    title: entry.kind.displayName,
                    subtitle: nil,
                    terminalHost: nil,
                    startedAt: nil
                )
            }
            let cwd = workingDirectory(forPID: entry.row.pid)
            let title = cwd.map { ($0 as NSString).lastPathComponent } ?? entry.kind.displayName
            let host = findTerminalHost(
                startingFrom: entry.row.pid,
                in: rowsByPID
            )
            return DiscoveredProcess(
                pid: entry.row.pid,
                kind: entry.kind,
                title: title,
                subtitle: shortenCommand(entry.row.command),
                terminalHost: host,
                startedAt: processStartDate(forPID: entry.row.pid)
            )
        }
    }

    /// Fetches the kernel-reported start time of a process via
    /// `ps -p <pid> -o lstart=`. Returns nil if the lookup fails or
    /// the output can't be parsed.
    ///
    /// `LC_ALL=C` is set on the child so `ps` prints the date in the
    /// fixed English `lstart` format ("Thu Apr 17 18:35:11 2026")
    /// regardless of the user's system locale. Without it, a Spanish
    /// system produces "vie. 17 abr 19:10:32 2026" and the
    /// `en_US_POSIX` formatter can't parse it — every discovery ends
    /// up with `startedAt = nil` and the row's elapsed counter
    /// falls back to `lastActivity` (which is Vigil's last-seen
    /// timestamp, hence the "everything starts at 0" symptom).
    ///
    /// Called only in the discovery branch of `reconcile`, so the
    /// extra `ps` invocation runs at most once per agent over its
    /// lifetime — negligible cost next to the main scan.
    private static func processStartDate(forPID pid: Int32) -> Date? {
        let task = Process()
        task.launchPath = "/bin/ps"
        task.arguments = ["-p", "\(pid)", "-o", "lstart="]
        task.environment = ["LC_ALL": "C", "LANG": "C"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do { try task.run() } catch { return nil }
        task.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let raw = String(data: data, encoding: .utf8) else { return nil }
        // Collapse any run of whitespace to a single space. Single-
        // digit days are right-aligned with a leading space in `ps`
        // output ("Fri Apr  4 ...") — without this collapse the
        // formatter sees two spaces between month and day and
        // returns nil.
        let collapsed = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard !collapsed.isEmpty else { return nil }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "EEE MMM d HH:mm:ss yyyy"
        return fmt.date(from: collapsed)
    }

    // MARK: - Terminal host detection

    /// Walks the parent-process chain from `pid` upward, returning the
    /// friendly name of the first terminal emulator we recognize.
    ///
    /// We bail out at pid 1 (launchd) or if the chain has a cycle.
    private static func findTerminalHost(
        startingFrom pid: Int32,
        in rowsByPID: [Int32: PSRow]
    ) -> String? {
        var currentPID: Int32 = pid
        var visited = Set<Int32>()
        // Cap the walk depth defensively — we should never need more than
        // a dozen hops in practice (agent → node → shell → terminal).
        for _ in 0..<32 {
            guard let row = rowsByPID[currentPID] else { return nil }
            if let host = terminalName(from: row.command) {
                return host
            }
            if visited.contains(row.ppid) { return nil } // cycle guard
            visited.insert(row.ppid)
            if row.ppid <= 1 { return nil }
            currentPID = row.ppid
        }
        return nil
    }

    /// Map a raw command line to a known terminal emulator name.
    /// Kept loose (substring match) so we catch helper processes too.
    private static func terminalName(from command: String) -> String? {
        let lower = command.lowercased()
        if lower.contains("iterm") { return "iTerm" }
        if lower.contains("/ghostty") || lower.contains("ghostty.app") { return "Ghostty" }
        if lower.contains("wezterm") { return "WezTerm" }
        if lower.contains("/kitty") || lower.contains("kitty.app") { return "kitty" }
        if lower.contains("alacritty") { return "Alacritty" }
        if lower.contains("hyper.app") { return "Hyper" }
        if lower.contains("warp.app") || lower.contains("/warp") { return "Warp" }
        if lower.contains("tabby") { return "Tabby" }
        // Terminal.app — match cautiously to avoid false positives on
        // paths like "/terminal-foo".
        if lower.contains("/terminal.app/") || lower.hasSuffix("/terminal") {
            return "Terminal"
        }
        return nil
    }

    // MARK: - Working directory lookup

    /// Returns the working directory of a process via `lsof -p <pid> -a -d cwd -Fn`.
    /// Returns nil if the lookup fails (permission issues, dead process).
    private static func workingDirectory(forPID pid: Int32) -> String? {
        let task = Process()
        task.launchPath = "/usr/sbin/lsof"
        task.arguments = ["-p", "\(pid)", "-a", "-d", "cwd", "-Fn"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
        } catch {
            return nil
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard let output = String(data: data, encoding: .utf8) else { return nil }
        // `-Fn` marks name lines with a leading 'n'. We want the one that
        // corresponds to the cwd descriptor.
        for line in output.split(separator: "\n") {
            if line.hasPrefix("n") {
                return String(line.dropFirst())
            }
        }
        return nil
    }

    private static func classify(command: String) -> AgentKind? {
        // Exclude the Claude desktop app and its helper processes: those
        // live under /Applications/Claude.app/ and show up as "Claude" /
        // "Claude Helper" in ps. We only care about the CLI.
        if command.contains("/Applications/Claude.app/") { return nil }
        if command.contains("Claude Helper") { return nil }

        let lower = command.lowercased()
        let exe = (lower.split(separator: " ").first).map(String.init) ?? lower
        let basename = (exe as NSString).lastPathComponent

        // Claude Code CLI is usually invoked as `node .../claude-code/cli.js`
        // or as a direct `claude` symlink under an npm bin directory. We
        // check the whole command for the `claude-code` signature AND the
        // narrower `claude` basename (excluding the desktop app above).
        if lower.contains("claude-code") { return .claudeCode }
        if basename == "claude" { return .claudeCode }

        if basename == "codex" { return .codex }
        if basename == "gemini" { return .geminiCLI }
        return nil
    }

    /// Produce a short, user-friendly subtitle for an agent card.
    ///
    /// The raw `ps` command line is noisy (full paths to node, bundle
    /// directories, flags, etc). We try to extract the most useful hint:
    /// the first non-flag argument after the CLI entry point, otherwise
    /// fall back to the basename of the executable.
    private static func shortenCommand(_ command: String) -> String? {
        let tokens = command
            .split(separator: " ", omittingEmptySubsequences: true)
            .map(String.init)
        guard !tokens.isEmpty else { return nil }

        // If the first arg is a node path, the interesting part is the
        // script path right after it. Find it and shorten to its basename.
        if tokens.count >= 2 {
            let exe = (tokens[0] as NSString).lastPathComponent
            if exe == "node" {
                let script = (tokens[1] as NSString).lastPathComponent
                return script.isEmpty ? nil : script
            }
        }

        let exe = (tokens[0] as NSString).lastPathComponent
        if tokens.count == 1 { return exe }

        // Otherwise show exe + the first positional arg (if any).
        if let firstArg = tokens.dropFirst().first(where: { !$0.hasPrefix("-") }) {
            let hint = (firstArg as NSString).lastPathComponent
            return "\(exe) · \(hint)"
        }
        return exe
    }

    /// Runs `ps -Ao pid=,ppid=,command=` and parses the rows.
    /// The `=` after each column name suppresses the header line so we
    /// don't need to skip it.
    private static func runPS() -> [PSRow] {
        let task = Process()
        task.launchPath = "/bin/ps"
        task.arguments = ["-Ao", "pid=,ppid=,command="]

        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()

        do {
            try task.run()
        } catch {
            return []
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard let output = String(data: data, encoding: .utf8) else { return [] }

        var rows: [PSRow] = []
        for rawLine in output.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            // Split on whitespace into at most 3 chunks: pid, ppid, command.
            let parts = line.split(
                separator: " ",
                maxSplits: 2,
                omittingEmptySubsequences: true
            )
            guard parts.count == 3,
                  let pid = Int32(parts[0]),
                  let ppid = Int32(parts[1])
            else { continue }
            let command = String(parts[2])
            rows.append(PSRow(pid: pid, ppid: ppid, command: command))
        }
        return rows
    }
}
