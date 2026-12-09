import Foundation
import Darwin

/// Unix-domain socket server that speaks a tiny newline-delimited JSON
/// protocol with the `vigil-hook` CLI.
///
/// Protocol
/// --------
/// The client (vigil-hook) sends ONE JSON object followed by `\n`:
///
/// ```json
/// {"type":"permission","tool":"Bash","command":"rm -rf /","cwd":"/x","pid":123}
/// ```
///
/// The server replies with ONE JSON object followed by `\n`:
///
/// ```json
/// {"decision":"approve"}   // or "deny"
/// ```
///
/// The CLI then translates the decision into the exit code / JSON payload
/// Claude Code expects from a `PreToolUse` hook and closes the connection.
///
/// Implementation notes
/// --------------------
/// Network.framework's NWListener has awkward coverage for AF_UNIX on
/// macOS 13, so we use raw POSIX sockets with GCD dispatch sources. That
/// keeps the code boring and portable across the whole 13+ range.
final class SocketServer {

    /// Absolute path of the rendezvous socket.
    static var socketURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                             in: .userDomainMask).first!
        return base.appendingPathComponent("Vigil/vigil.sock")
    }

    private let appState: AppState
    private let evaluator = PermissionEvaluator()

    private var listenFD: Int32 = -1
    private var acceptSource: DispatchSourceRead?
    private let acceptQueue = DispatchQueue(label: "app.vigil.socket.accept")
    private let ioQueue = DispatchQueue(label: "app.vigil.socket.io",
                                         attributes: .concurrent)

    init(appState: AppState) {
        self.appState = appState
    }

    // MARK: - Lifecycle

    func start() throws {
        let url = Self.socketURL
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        // Remove any stale socket from a prior crash.
        unlink(url.path)

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw SocketError.create(errno: errno) }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = url.path.utf8CString
        withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: pathBytes.count) { dst in
                _ = pathBytes.withUnsafeBufferPointer { src in
                    memcpy(dst, src.baseAddress, min(src.count, 104))
                }
            }
        }

        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let bindResult = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, size)
            }
        }
        guard bindResult == 0 else {
            let err = errno
            close(fd)
            throw SocketError.bind(errno: err)
        }

        // chmod 600 — only the current user should be able to talk to us.
        chmod(url.path, 0o600)

        guard listen(fd, 8) == 0 else {
            let err = errno
            close(fd)
            throw SocketError.listen(errno: err)
        }

        self.listenFD = fd

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: acceptQueue)
        source.setEventHandler { [weak self] in self?.acceptOne() }
        source.setCancelHandler { close(fd) }
        source.resume()
        self.acceptSource = source
    }

    func stop() {
        acceptSource?.cancel()
        acceptSource = nil
        listenFD = -1
        unlink(Self.socketURL.path)
    }

    // MARK: - Accept loop

    private func acceptOne() {
        var clientAddr = sockaddr()
        var len = socklen_t(MemoryLayout<sockaddr>.size)
        let client = accept(listenFD, &clientAddr, &len)
        guard client >= 0 else { return }

        ioQueue.async { [weak self] in
            self?.handle(clientFD: client)
            close(client)
        }
    }

    // MARK: - Per-connection handler

    private func handle(clientFD: Int32) {
        guard let line = Self.readLine(from: clientFD) else { return }
        guard let data = line.data(using: .utf8) else { return }

        let decoder = JSONDecoder()
        guard let wire = try? decoder.decode(WireRequest.self, from: data) else {
            respondAck(clientFD)
            return
        }

        switch wire.type {
        case "stop":
            handleStop(wire: wire, clientFD: clientFD)
        case "posttool":
            handlePostTool(wire: wire, clientFD: clientFD)
        case "question":
            handleQuestion(wire: wire, clientFD: clientFD)
        default:
            handlePermission(wire: wire, clientFD: clientFD)
        }
    }

    // MARK: Question path (AskUserQuestion)

    /// Handles a `type:"question"` wire message. Enqueues a
    /// `QuestionRequest` in AppState, blocks the IO thread on a
    /// semaphore, and replies with `{"answer": "<label>"}` (or an
    /// empty/missing `answer` on cancel) once the user picks.
    private func handleQuestion(wire: WireRequest, clientFD: Int32) {
        // User can disable the question intercept entirely. Telling
        // the hook to pass through means Claude Code falls back to
        // its native AskUserQuestion prompt — useful if the user
        // doesn't want the "Hook denied" framing Claude Code shows
        // when we relay an answer via permissionDecisionReason.
        let intercept = DispatchQueue.main.sync { self.appState.interceptQuestions }
        guard intercept else {
            writeJSON(clientFD, ["passthrough": true])
            return
        }

        let options = (wire.questionOptions ?? []).map {
            QuestionOption(label: $0.label, description: $0.description)
        }
        guard !options.isEmpty, let questionText = wire.question else {
            // Nothing actionable to show — respond as cancel so the
            // hook falls back to letting Claude Code prompt natively.
            writeJSON(clientFD, ["passthrough": true])
            return
        }

        let request = QuestionRequest(
            header: wire.questionHeader,
            question: questionText,
            options: options,
            multiSelect: wire.questionMultiSelect ?? false,
            cwd: wire.cwd,
            pid: wire.pid
        )
        let timeoutSeconds = DispatchQueue.main.sync { self.appState.questionTimeoutSeconds }
        let outcome = awaitUserAnswer(for: request, timeoutSeconds: timeoutSeconds)

        switch outcome {
        case .answered(let answer) where !answer.isEmpty:
            writeJSON(clientFD, ["answer": answer])
        case .timedOut:
            // User didn't answer in time — let Claude Code's native
            // picker take over. Also tear down the orphaned UI entry
            // so the notch doesn't sit on a stale question.
            let questionId = request.id
            DispatchQueue.main.async { [weak self] in
                self?.appState.pendingQuestions.removeAll { $0.id == questionId }
            }
            writeJSON(clientFD, ["passthrough": true])
        default:
            // Explicit cancel from the UI.
            writeJSON(clientFD, ["answer": ""])
        }
    }

    /// What we got back from the user for a question prompt. Lets the
    /// caller distinguish a real cancel ("user clicked X") from a
    /// timeout ("they walked away"), since those need different hook
    /// responses.
    private enum QuestionOutcome {
        case answered(String)
        case cancelled
        case timedOut
    }

    private func awaitUserAnswer(
        for request: QuestionRequest,
        timeoutSeconds: Int
    ) -> QuestionOutcome {
        let semaphore = DispatchSemaphore(value: 0)
        var outcome: QuestionOutcome = .cancelled

        let id = request.id
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.appState.pendingQuestions.append(request)
        }
        PermissionResolver.shared.registerQuestion(id: id) { answer in
            if let answer, !answer.isEmpty {
                outcome = .answered(answer)
            } else {
                outcome = .cancelled
            }
            semaphore.signal()
        }

        // Bounded wait: prevents the hook from sitting on the socket
        // for the full Claude Code tool timeout when the user steps
        // away from the keyboard. If we time out, we synthesize a
        // resolve so the registry slot doesn't leak.
        let timeout: DispatchTime = .now() + .seconds(max(30, timeoutSeconds))
        let waitResult = semaphore.wait(timeout: timeout)
        if waitResult == .timedOut {
            outcome = .timedOut
            // Drop the registered callback so a stale Allow click
            // (e.g. the user finally answering after timeout) doesn't
            // crash trying to signal a deallocated semaphore.
            PermissionResolver.shared.resolveQuestion(id: id, with: nil)
        }
        return outcome
    }

    // MARK: PostTool path

    /// Updates the matching agent with the last tool name + arg so the
    /// row can show a "live activity" line. Bumps `lastActivity` so the
    /// elapsed time resets.
    private func handlePostTool(wire: WireRequest, clientFD: Int32) {
        let pid = wire.pid
        let tool = wire.tool
        let arg = wire.command
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let idx = self.appState.agents.firstIndex(where: { $0.pid == pid }) {
                self.appState.agents[idx].lastTool = tool
                self.appState.agents[idx].lastToolArg = arg
                self.appState.agents[idx].lastActivity = Date()
                self.appState.agents[idx].status = .working
            }
            // Feed the top-strip tokens estimate.
            self.appState.recordToolCall()
        }
        respondAck(clientFD)
    }

    // MARK: Permission path

    private func handlePermission(wire: WireRequest, clientFD: Int32) {
        let request = PermissionRequest(
            toolName: wire.tool ?? "Unknown",
            command: wire.command,
            cwd: wire.cwd,
            filePath: wire.filePath,
            oldString: wire.oldString,
            newString: wire.newString,
            contentPreview: wire.contentPreview,
            details: wire.details,
            pid: wire.pid
        )

        // Permission interception toggle. When disabled the active
        // mode is ignored and every tool call is approved — Vigil
        // is effectively a passive observer (still receives PostTool
        // and Stop events so the panel keeps tracking activity).
        let interceptEnabled = DispatchQueue.main.sync { self.appState.interceptPermissions }
        guard interceptEnabled else {
            respondDecision(clientFD, decision: .approve)
            return
        }

        // Snapshot the current mode on the main actor, then evaluate.
        let decision: PermissionDecision = DispatchQueue.main.sync {
            let mode = self.appState.mode
            let initial = self.evaluator.evaluate(mode: mode, request: request)
            self.appState.recentDecisions.insert(
                DecisionLogEntry(
                    agentKind: .claudeCode,
                    decision: initial,
                    summary: request.summary,
                    timestamp: Date()
                ),
                at: 0
            )
            if self.appState.recentDecisions.count > 20 {
                self.appState.recentDecisions.removeLast()
            }
            return initial
        }

        let resolved: PermissionDecision
        if decision == .ask {
            // OFF / manual mode — surface the request in the UI and
            // block this socket handler until the user clicks Allow
            // or Deny. Nothing gets sent back to the hook (and the
            // hook's stdin write therefore doesn't return) until
            // that resolution happens.
            resolved = awaitUserDecision(for: request)
        } else {
            resolved = decision
        }

        if resolved == .deny {
            DispatchQueue.main.async { [weak self] in
                NotificationService.shared.guardDidDeny(request: request)
                self?.appState.flashPill(.denied)
            }
        }

        respondDecision(clientFD, decision: resolved)
    }

    /// Suspend the current socket handler thread until the user
    /// resolves the prompt in the UI. Uses the app-wide
    /// `PermissionResolver` to bridge the continuation across threads.
    ///
    /// We intentionally use `DispatchSemaphore` to block the IO thread
    /// here rather than jumping into async/await — the SocketServer's
    /// GCD-based connection model is synchronous per connection, and
    /// mixing in Task-based awaits would require a larger refactor.
    /// A semaphore keeps the suspension local to this one handler.
    private func awaitUserDecision(for request: PermissionRequest) -> PermissionDecision {
        let semaphore = DispatchSemaphore(value: 0)
        var outcome: PermissionDecision = .deny

        // Enqueue the request on the main actor so the UI picks it up.
        // We DO NOT post a system banner here — the user explicitly
        // asked that the Dynamic Island be the only surface. The
        // pill-flash is enough of a cue; the auto-open flag makes the
        // island expand by itself so the prompt is immediately
        // visible without hover.
        let id = request.id
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.appState.pendingRequests.append(request)
            self.appState.flashPill(.denied)
        }
        PermissionResolver.shared.registerLegacy(id: id) { decision in
            outcome = decision
            semaphore.signal()
        }

        semaphore.wait()

        // Do NOT remove from pendingRequests here — the UI
        // (`PermissionRequestView`) handles the removal after showing
        // a brief "✓ Approved" / "✕ Denied" confirmation. Ripping the
        // item out of the queue on this thread would destroy the view
        // mid-animation.
        return outcome
    }

    // MARK: Stop path

    /// Handles a `type:"stop"` event from the Claude Code Stop hook.
    ///
    /// We try to attach the chime to an existing Agent entry based on the
    /// parent pid that `vigil-hook` reported, so the banner can name the
    /// right agent. If we can't find one, we still play the chime — the
    /// user's ears are the important signal.
    private func handleStop(wire: WireRequest, clientFD: Int32) {
        let pid = wire.pid
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            // Clear the stale "live activity" line on the matching
            // agent row and flip status back to idle. Without this,
            // the row keeps saying "Listing files" (or whatever the
            // last tool was) long after the agent has actually
            // finished. Also promotes the matched snapshot for the
            // toast / chime so the completion message still names
            // the right session.
            let agent: Agent
            if let idx = self.appState.agents.firstIndex(where: { $0.pid == pid }) {
                self.appState.agents[idx].status = .idle
                self.appState.agents[idx].lastTool = nil
                self.appState.agents[idx].lastToolArg = nil
                agent = self.appState.agents[idx]
            } else {
                agent = Agent(
                    kind: .claudeCode,
                    pid: pid ?? 0,
                    status: .finished,
                    title: "Claude Code"
                )
            }
            NotificationService.shared.agentDidFinish(agent: agent)
            self.appState.flashPill(.finished)
            // Count the completed session for the top-strip label.
            self.appState.recordSession()
        }
        respondAck(clientFD)
    }

    // MARK: Wire replies

    private func respondDecision(_ fd: Int32, decision: PermissionDecision) {
        writeJSON(fd, ["decision": decision.rawValue])
    }

    private func respondAck(_ fd: Int32) {
        writeJSON(fd, ["ok": true])
    }

    private func writeJSON(_ fd: Int32, _ dict: [String: Any]) {
        guard var data = try? JSONSerialization.data(withJSONObject: dict) else { return }
        data.append(0x0A) // newline
        data.withUnsafeBytes { buf in
            _ = Darwin.write(fd, buf.baseAddress, buf.count)
        }
    }

    // MARK: - IO helpers

    /// Read bytes until we hit a newline or the peer closes. Intentionally
    /// simple: we expect exactly one line per connection.
    private static func readLine(from fd: Int32, maxBytes: Int = 64 * 1024) -> String? {
        var buffer = [UInt8]()
        buffer.reserveCapacity(256)
        var byte: UInt8 = 0
        while buffer.count < maxBytes {
            let n = Darwin.read(fd, &byte, 1)
            if n <= 0 { break }
            if byte == 0x0A { break }
            buffer.append(byte)
        }
        return String(bytes: buffer, encoding: .utf8)
    }

    // MARK: - Wire types

    private struct WireRequest: Decodable {
        let type: String
        let tool: String?
        let command: String?
        let cwd: String?
        let pid: Int32?
        /// Target file for Edit / Write / Read tools.
        let filePath: String?
        /// Original / replacement strings for the Edit tool — feed the
        /// inline diff view.
        let oldString: String?
        let newString: String?
        /// Truncated preview of Write-tool contents.
        let contentPreview: String?
        /// Pretty-printed JSON fallback for tools without a dedicated
        /// column (Grep, Glob, WebFetch, TodoWrite, ...).
        let details: String?
        // MARK: AskUserQuestion fields (only populated on type:"question")
        let question: String?
        let questionHeader: String?
        let questionOptions: [QuestionOptionWire]?
        let questionMultiSelect: Bool?
    }

    private struct QuestionOptionWire: Decodable {
        let label: String
        let description: String?
    }

    // MARK: - Errors

    enum SocketError: Error {
        case create(errno: Int32)
        case bind(errno: Int32)
        case listen(errno: Int32)
    }
}
