import Foundation
import Darwin

// MARK: - vigil-hook
//
// Tiny command-line helper invoked by Claude Code as a hook.
//
// Two modes, selected by CLI flag:
//
//   (default)         → PreToolUse hook. Reads a JSON payload from stdin,
//                       forwards it to Vigil, and exits 0 (approve) or
//                       2 (deny) based on the response.
//
//   --event stop      → Stop hook. Sends a compact stop event to Vigil so
//                       it can play the "agent finished" chime. Always
//                       exits 0 — we never want to block Claude's
//                       termination.
//
// Claude Code hook contract (relevant subset for PreToolUse):
//   • stdin receives a JSON blob describing the pending tool invocation.
//   • exit code 0 alone just means "don't block" — Claude Code still
//     runs its normal permission check (which re-prompts the user).
//   • To have Vigil's decision skip the native prompt, we emit a JSON
//     object on stdout with `hookSpecificOutput.permissionDecision =
//     "allow" | "deny"` before exiting 0. That tells Claude Code to
//     bypass its built-in policy and honor Vigil's choice outright.
//   • exit code 2 works as a fallback deny — stderr is surfaced to
//     the model, but some versions still re-prompt, so we prefer the
//     JSON path.
//
// If the socket is unreachable (Vigil not running), we exit 0 without
// any JSON so we never block the user's agent — Claude Code will fall
// back to its own prompt, which is acceptable when Vigil is offline.

// MARK: - Helpers

func readAllStdin() -> Data {
    var data = Data()
    let handle = FileHandle.standardInput
    while true {
        let chunk = handle.availableData
        if chunk.isEmpty { break }
        data.append(chunk)
    }
    return data
}

func socketPath() -> String {
    let home = ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory()
    return "\(home)/Library/Application Support/Vigil/vigil.sock"
}

func connectToVigil() -> Int32? {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { return nil }

    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    let path = socketPath()
    let bytes = path.utf8CString
    withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
        ptr.withMemoryRebound(to: CChar.self, capacity: bytes.count) { dst in
            _ = bytes.withUnsafeBufferPointer { src in
                memcpy(dst, src.baseAddress, min(src.count, 104))
            }
        }
    }

    let size = socklen_t(MemoryLayout<sockaddr_un>.size)
    let result = withUnsafePointer(to: &addr) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            Darwin.connect(fd, $0, size)
        }
    }
    if result != 0 {
        close(fd)
        return nil
    }
    return fd
}

func sendLine(fd: Int32, data: Data) {
    var payload = data
    payload.append(0x0A)
    payload.withUnsafeBytes { buf in
        _ = Darwin.write(fd, buf.baseAddress, buf.count)
    }
}

func readLine(fd: Int32, maxBytes: Int = 4096) -> String? {
    var buffer = [UInt8]()
    var byte: UInt8 = 0
    while buffer.count < maxBytes {
        let n = Darwin.read(fd, &byte, 1)
        if n <= 0 { break }
        if byte == 0x0A { break }
        buffer.append(byte)
    }
    return String(bytes: buffer, encoding: .utf8)
}

/// `readLine` with an upper bound on how long we wait for the first
/// byte. Uses `select(2)` so we don't pull in higher-level frameworks
/// in the CLI binary. Returns nil on timeout, error, or EOF before any
/// newline. Used for the AskUserQuestion flow where Vigil may take a
/// long time (the user has to physically click) — without a ceiling
/// the hook hangs for the full Claude Code tool timeout and the
/// user's terminal shows a confusing error.
func readLineWithTimeout(fd: Int32, seconds: Int, maxBytes: Int = 16 * 1024) -> String? {
    var buffer = [UInt8]()
    var byte: UInt8 = 0
    let deadline = Date().addingTimeInterval(TimeInterval(seconds))
    while buffer.count < maxBytes {
        let remaining = deadline.timeIntervalSinceNow
        if remaining <= 0 { return nil }
        var readSet = fd_set()
        fdZero(&readSet)
        fdSet(fd, set: &readSet)
        var timeout = timeval(
            tv_sec: __darwin_time_t(Int(remaining)),
            tv_usec: __darwin_suseconds_t(Int((remaining - floor(remaining)) * 1_000_000))
        )
        let ready = select(fd + 1, &readSet, nil, nil, &timeout)
        if ready <= 0 { return nil }
        let n = Darwin.read(fd, &byte, 1)
        if n <= 0 { break }
        if byte == 0x0A { break }
        buffer.append(byte)
    }
    return String(bytes: buffer, encoding: .utf8)
}

/// Minimal fd_set helpers. `FD_ZERO` / `FD_SET` are macros in C and
/// aren't directly callable from Swift, so we replicate them by
/// zeroing the struct and OR-ing the right bit.
private func fdZero(_ set: inout fd_set) {
    set = fd_set()
}

private func fdSet(_ fd: Int32, set: inout fd_set) {
    let intOffset = Int(fd / 32)
    let bitOffset = Int(fd % 32)
    let mask = Int32(1 << bitOffset)
    withUnsafeMutablePointer(to: &set.fds_bits) { ptr in
        ptr.withMemoryRebound(to: Int32.self, capacity: 32) { intPtr in
            intPtr[intOffset] |= mask
        }
    }
}

// MARK: - Hook payload shapes

struct HookInput: Decodable {
    // Claude Code sends many fields; we only care about the tool name and
    // the command-ish input. Extra fields are ignored by JSONDecoder.
    let tool_name: String?
    let tool_input: ToolInput?
    let cwd: String?

    struct ToolInput: Decodable {
        // Bash tool puts the shell invocation here.
        let command: String?
        // Write / Edit / Read put the target path here.
        let file_path: String?
        // Edit tool — pre/post content so Vigil can render a diff.
        let old_string: String?
        let new_string: String?
        // Write tool — full new file contents. We truncate client-side
        // since a whole-file write can be huge.
        let content: String?
    }
}

struct WireRequest: Encodable {
    let type: String
    let tool: String?
    let command: String?
    let cwd: String?
    let pid: Int32?
    /// File path for Edit / Write / Read tools.
    let filePath: String?
    /// Original string for Edit tool (so the UI can show a diff).
    let oldString: String?
    /// Replacement string for Edit tool.
    let newString: String?
    /// First ~4KB of new file contents for Write tool — enough to
    /// review the gist without flooding the socket.
    let contentPreview: String?
    /// Pretty-printed JSON of any remaining tool_input fields that
    /// don't have a dedicated column above. Lets tools like Grep /
    /// Glob / WebFetch / TodoWrite surface their params to the user.
    let details: String?
    // MARK: AskUserQuestion fields (only populated on `type:"question"`)
    let question: String?
    let questionHeader: String?
    let questionOptions: [QuestionOptionWire]?
    let questionMultiSelect: Bool?
}

struct QuestionOptionWire: Encodable {
    let label: String
    let description: String?
}

struct WireResponse: Decodable {
    let decision: String?
    let ok: Bool?
    /// For question responses: the user's picked option label. nil
    /// here (or missing field) means the user cancelled.
    let answer: String?
    /// When true, Vigil is asking us to let the tool run through
    /// Claude Code's native UI instead of relaying a Vigil-side
    /// decision. Set when the user disabled the matching intercept
    /// in Settings, or when a question prompt timed out.
    let passthrough: Bool?
}

// MARK: - CLI flag parsing

/// Returns the value for `--event <value>`, or nil if absent.
func flagValue(_ name: String) -> String? {
    let args = CommandLine.arguments
    guard let idx = args.firstIndex(of: name), idx + 1 < args.count else { return nil }
    return args[idx + 1]
}

let eventKind = flagValue("--event") ?? "permission"

// MARK: - Main

// Always drain stdin so Claude Code does not block writing to us, even if
// we don't need the payload for this event type.
let stdinData = readAllStdin()

switch eventKind {
case "stop":
    runStop(stdinData: stdinData)
case "posttool":
    runPostTool(stdinData: stdinData)
default:
    // PreToolUse path. AskUserQuestion gets its own sub-flow because
    // the answer is an option label, not allow/deny. Everything else
    // goes through the normal permission evaluator.
    if let toolName = peekToolName(stdinData: stdinData), toolName == "AskUserQuestion" {
        runQuestion(stdinData: stdinData)
    } else {
        runPermission(stdinData: stdinData)
    }
}

/// Cheap pre-read of `tool_name` so the dispatcher can branch without
/// fully decoding the `HookInput` struct (which omits AskUserQuestion's
/// `questions[]` field anyway).
func peekToolName(stdinData: Data) -> String? {
    guard let raw = try? JSONSerialization.jsonObject(with: stdinData) as? [String: Any] else {
        return nil
    }
    return raw["tool_name"] as? String
}

// MARK: - Permission flow (PreToolUse)

func runPermission(stdinData: Data) {
    let hook = (try? JSONDecoder().decode(HookInput.self, from: stdinData)) ?? HookInput(
        tool_name: nil, tool_input: nil, cwd: nil
    )

    // Cap the Write-tool content preview to something reasonable —
    // whole-file writes can be megabytes and we don't need more than a
    // few screens' worth to decide.
    let contentPreview: String? = hook.tool_input?.content.map {
        String($0.prefix(4096))
    }

    // Fallback "details" — the full tool_input as pretty-printed
    // JSON. Vigil renders this when no dedicated field (command,
    // diff, contentPreview) is populated so tools like Grep, Glob,
    // WebFetch, TodoWrite, etc. show SOMETHING meaningful instead of
    // just the tool name with nothing under it.
    let details: String? = {
        guard
            let raw = try? JSONSerialization.jsonObject(with: stdinData) as? [String: Any],
            let inputObj = raw["tool_input"] as? [String: Any],
            !inputObj.isEmpty
        else { return nil }
        // Strip fields we already surface on their own so we don't
        // double-render them.
        var filtered = inputObj
        for key in ["command", "file_path", "old_string", "new_string", "content"] {
            filtered.removeValue(forKey: key)
        }
        guard !filtered.isEmpty else { return nil }
        guard let data = try? JSONSerialization.data(
            withJSONObject: filtered,
            options: [.prettyPrinted, .sortedKeys]
        ) else { return nil }
        let text = String(data: data, encoding: .utf8)
        // Cap at 4KB to match contentPreview's guardrail.
        return text.map { String($0.prefix(4096)) }
    }()

    let request = WireRequest(
        type: "permission",
        tool: hook.tool_name ?? "Unknown",
        command: hook.tool_input?.command,
        cwd: hook.cwd,
        pid: getppid(),
        filePath: hook.tool_input?.file_path,
        oldString: hook.tool_input?.old_string,
        newString: hook.tool_input?.new_string,
        contentPreview: contentPreview,
        details: details,
        question: nil,
        questionHeader: nil,
        questionOptions: nil,
        questionMultiSelect: nil
    )

    guard let fd = connectToVigil() else {
        // Vigil not running — fall back to "allow" so we never block the user.
        FileHandle.standardError.write(
            "vigil-hook: Vigil app not running, allowing by default\n".data(using: .utf8)!
        )
        exit(0)
    }

    guard let payload = try? JSONEncoder().encode(request) else {
        close(fd)
        exit(0)
    }

    sendLine(fd: fd, data: payload)

    guard
        let line = readLine(fd: fd),
        let respData = line.data(using: .utf8),
        let resp = try? JSONDecoder().decode(WireResponse.self, from: respData)
    else {
        close(fd)
        exit(0)
    }
    close(fd)

    // Passthrough: user disabled permission interception in Vigil's
    // settings. Exit 0 without a hookSpecificOutput so Claude Code
    // runs its own prompt as if no hook had been registered.
    if resp.passthrough == true {
        exit(0)
    }

    switch resp.decision {
    case "deny":
        emitPreToolDecision(allow: false, reason: "Denied via Vigil")
        exit(0)
    default:
        emitPreToolDecision(allow: true, reason: "Approved via Vigil")
        exit(0)
    }
}

/// Write the Claude Code `hookSpecificOutput` envelope on stdout so
/// the native prompt is suppressed. Without this, exit 0 alone only
/// means "don't block", and Claude Code still shows its own
/// permission prompt to the user (the "double prompt" bug).
func emitPreToolDecision(allow: Bool, reason: String) {
    let decision = allow ? "allow" : "deny"
    let payload: [String: Any] = [
        "hookSpecificOutput": [
            "hookEventName": "PreToolUse",
            "permissionDecision": decision,
            "permissionDecisionReason": reason,
        ]
    ]
    guard let data = try? JSONSerialization.data(withJSONObject: payload) else {
        return
    }
    FileHandle.standardOutput.write(data)
    FileHandle.standardOutput.write(Data([0x0A]))
}

// MARK: - Stop flow

// MARK: - Post-tool flow (live activity)

/// Fire-and-forget "I just ran a tool" event. Feeds the live activity
/// subtitle on the agent row in Vigil's panel. Always exits 0.
func runPostTool(stdinData: Data) {
    guard let fd = connectToVigil() else { exit(0) }

    let hook = (try? JSONDecoder().decode(HookInput.self, from: stdinData))
        ?? HookInput(tool_name: nil, tool_input: nil, cwd: nil)

    // Pick the most useful arg per tool kind. Bash → command, Write/Edit/
    // Read → file path, everything else → nil and the UI shows tool name.
    let arg: String? = {
        if let cmd = hook.tool_input?.command, !cmd.isEmpty { return cmd }
        if let path = hook.tool_input?.file_path, !path.isEmpty { return path }
        return nil
    }()

    let request = WireRequest(
        type: "posttool",
        tool: hook.tool_name,
        command: arg,
        cwd: hook.cwd,
        pid: getppid(),
        filePath: nil,
        oldString: nil,
        newString: nil,
        contentPreview: nil,
        details: nil,
        question: nil,
        questionHeader: nil,
        questionOptions: nil,
        questionMultiSelect: nil
    )

    if let payload = try? JSONEncoder().encode(request) {
        sendLine(fd: fd, data: payload)
        _ = readLine(fd: fd)
    }
    close(fd)
    exit(0)
}

/// Fire-and-forget stop event. We open the socket, send a single line, and
/// exit immediately — we never want to delay Claude's termination, and the
/// sound can play a beat after the session ends without anyone noticing.
func runStop(stdinData: Data) {
    guard let fd = connectToVigil() else { exit(0) }

    let request = WireRequest(
        type: "stop",
        tool: nil,
        command: nil,
        cwd: nil,
        pid: getppid(),
        filePath: nil,
        oldString: nil,
        newString: nil,
        contentPreview: nil,
        details: nil,
        question: nil,
        questionHeader: nil,
        questionOptions: nil,
        questionMultiSelect: nil
    )

    if let payload = try? JSONEncoder().encode(request) {
        sendLine(fd: fd, data: payload)
        // Best-effort: try to read the ack so the server flushes its side
        // cleanly, but do not fail if we don't get one.
        _ = readLine(fd: fd)
    }
    close(fd)
    exit(0)
}

// MARK: - Question flow (AskUserQuestion tool)
//
// Claude Code's `AskUserQuestion` tool ships with the following shape
// in `tool_input`:
//
// ```json
// {
//   "questions": [
//     {
//       "header": "short header",
//       "question": "the actual prompt",
//       "multiSelect": false,
//       "options": [
//         { "label": "Production", "description": "..." },
//         ...
//       ]
//     }
//   ]
// }
// ```
//
// For MVP we handle only the first entry. We relay it to Vigil, block
// for the user's pick, and then emit a PreToolUse `deny` whose reason
// is "User selected: <label>" so Claude Code reads the user's answer
// as synthesized tool feedback. This sidesteps Claude Code's own
// built-in AskUserQuestion UI — otherwise the user would get prompted
// in two places at once.
func runQuestion(stdinData: Data) {
    guard
        let raw = try? JSONSerialization.jsonObject(with: stdinData) as? [String: Any],
        let toolInput = raw["tool_input"] as? [String: Any],
        let questions = toolInput["questions"] as? [[String: Any]],
        let first = questions.first,
        let questionText = first["question"] as? String
    else {
        // Malformed payload — let Claude Code fall back to its native
        // prompt by allowing the tool through.
        emitPreToolDecision(allow: true, reason: "Vigil: could not parse AskUserQuestion payload")
        exit(0)
    }

    let header = first["header"] as? String
    let multiSelect = first["multiSelect"] as? Bool ?? false
    let cwd = raw["cwd"] as? String

    let optionDicts = first["options"] as? [[String: Any]] ?? []
    let options: [QuestionOptionWire] = optionDicts.compactMap { dict in
        guard let label = dict["label"] as? String else { return nil }
        let desc = dict["description"] as? String
        return QuestionOptionWire(label: label, description: desc)
    }

    guard !options.isEmpty else {
        emitPreToolDecision(allow: true, reason: "Vigil: AskUserQuestion had no options")
        exit(0)
    }

    let request = WireRequest(
        type: "question",
        tool: "AskUserQuestion",
        command: nil,
        cwd: cwd,
        pid: getppid(),
        filePath: nil,
        oldString: nil,
        newString: nil,
        contentPreview: nil,
        details: nil,
        question: questionText,
        questionHeader: header,
        questionOptions: options,
        questionMultiSelect: multiSelect
    )

    guard let fd = connectToVigil() else {
        // Vigil is down — let Claude Code's native prompt take over.
        FileHandle.standardError.write(
            "vigil-hook: Vigil app not running, passing AskUserQuestion through\n"
                .data(using: .utf8)!
        )
        exit(0)
    }

    guard let payload = try? JSONEncoder().encode(request) else {
        close(fd)
        exit(0)
    }

    sendLine(fd: fd, data: payload)

    // Bounded read so the hook process doesn't sit forever if Vigil
    // hangs or the user walks away. The Vigil server has its own
    // per-question timeout (default 240s) so a slightly longer
    // ceiling here lets the server respond with its
    // `{"passthrough": true}` fallback first.
    guard
        let line = readLineWithTimeout(fd: fd, seconds: 300),
        let respData = line.data(using: .utf8),
        let resp = try? JSONDecoder().decode(WireResponse.self, from: respData)
    else {
        close(fd)
        // No response within the deadline — let Claude Code prompt
        // natively so the user isn't stuck.
        exit(0)
    }
    close(fd)

    // Passthrough wins over `answer`: Vigil tells us to let Claude
    // Code's native AskUserQuestion picker take over instead of us
    // relaying a "User selected: …" hook denial (which Claude Code
    // surfaces as a red error message in the terminal even when
    // the user picked successfully).
    if resp.passthrough == true {
        exit(0)
    }

    if let answer = resp.answer, !answer.isEmpty {
        emitPreToolDecision(allow: false, reason: "User selected: \(answer)")
    } else {
        // Cancelled by the user (clicked X in the notch). No
        // passthrough — surface the cancel to the model so it knows
        // the question was actively dismissed rather than ignored.
        emitPreToolDecision(allow: false, reason: "User cancelled the question")
    }
    exit(0)
}
