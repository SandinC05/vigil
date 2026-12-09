import Foundation

/// A multiple-choice question raised by Claude Code via the
/// `AskUserQuestion` tool. Delivered to Vigil through a `PreToolUse`
/// hook intercept in `vigil-hook`, routed as `type: "question"` on the
/// socket instead of the normal permission flow.
///
/// Unlike `PermissionRequest` the answer is not allow/deny — it's one
/// of the option labels (or nil if the user cancels). The socket
/// handler blocks until the user picks, then the hook emits
/// `permissionDecision: "deny"` with a `permissionDecisionReason` of
/// the form "User selected: <label>" so the model reads the answer as
/// tool-result feedback.
struct QuestionRequest: Equatable, Identifiable {
    let id: UUID
    /// Short header shown above the question (e.g. "Claude asks").
    /// Optional because Claude may or may not supply one.
    let header: String?
    /// The actual question text shown to the user.
    let question: String
    /// The choices the user can pick between.
    let options: [QuestionOption]
    /// Whether the tool was invoked in multi-select mode. Stored for
    /// future use; the current UI only supports single-select picks.
    let multiSelect: Bool
    let cwd: String?
    let pid: Int32?
    let receivedAt: Date

    init(
        id: UUID = UUID(),
        header: String? = nil,
        question: String,
        options: [QuestionOption],
        multiSelect: Bool = false,
        cwd: String? = nil,
        pid: Int32? = nil,
        receivedAt: Date = Date()
    ) {
        self.id = id
        self.header = header
        self.question = question
        self.options = options
        self.multiSelect = multiSelect
        self.cwd = cwd
        self.pid = pid
        self.receivedAt = receivedAt
    }

    var projectName: String? {
        guard let cwd, !cwd.isEmpty else { return nil }
        return (cwd as NSString).lastPathComponent
    }
}

/// One selectable option in a `QuestionRequest`.
struct QuestionOption: Equatable, Identifiable {
    let id: UUID
    /// Short label (e.g. "Production"). Shown as the primary text.
    let label: String
    /// Optional longer description. Shown as subtitle if present.
    let description: String?

    init(id: UUID = UUID(), label: String, description: String? = nil) {
        self.id = id
        self.label = label
        self.description = description
    }
}
