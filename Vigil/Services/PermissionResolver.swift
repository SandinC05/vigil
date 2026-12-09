import Foundation

/// Bridges `SocketServer`'s synchronous hook handler to the UI's
/// asynchronous approve/deny click.
///
/// ## The problem
///
/// When the user runs the app in OFF mode, every tool call from
/// Claude Code should surface a permission prompt in Vigil's expanded
/// panel and *wait for a human answer* before responding to the
/// socket. That waiting is structurally awkward:
///
/// * The hook process (`vigil-hook`) holds a socket connection open
///   until we respond — it literally cannot proceed until it gets a
///   decision.
/// * Vigil's SwiftUI UI runs on the main actor and only updates the
///   panel when the user clicks something — that happens *later*, on
///   a different thread/stack from the one handling the socket.
///
/// ## The shape
///
/// `PermissionResolver` is a process-wide registry of resume callbacks
/// keyed by `PermissionRequest.id`. The socket server registers a
/// callback that signals its semaphore, enqueues the request into
/// `AppState.pendingRequests`, and blocks its IO thread. The UI calls
/// `resolve(id:with:)` when the user clicks; the callback fires, the
/// semaphore signals, and the socket handler sends the decision.
///
/// Accessing the store is guarded by an `NSLock` so it can be touched
/// from the socket's background queue *and* the main actor without
/// fighting Swift concurrency. The class is `@unchecked Sendable`
/// because the lock provides the synchronization manually.
final class PermissionResolver: @unchecked Sendable {
    static let shared = PermissionResolver()

    private let lock = NSLock()
    private var callbacks: [UUID: (PermissionDecision) -> Void] = [:]
    /// Parallel store for `AskUserQuestion` resolutions. The payload
    /// here is the chosen option label (or nil on cancel), not an
    /// allow/deny decision, so it can't share the permission map.
    private var questionCallbacks: [UUID: (String?) -> Void] = [:]

    private init() {}

    /// Register a callback to be invoked with the user's decision.
    /// Called by the socket server just before it blocks its IO
    /// thread on a semaphore. Named "Legacy" because the original
    /// sketch used CheckedContinuation; callback+semaphore turned out
    /// to be a cleaner fit for the synchronous GCD socket model.
    func registerLegacy(id: UUID, onResolve: @escaping (PermissionDecision) -> Void) {
        lock.lock()
        callbacks[id] = onResolve
        lock.unlock()
    }

    /// Resume the waiting handler with the user's choice. Called from
    /// the UI when the user clicks Allow/Deny.
    func resolve(id: UUID, with decision: PermissionDecision) {
        lock.lock()
        let callback = callbacks.removeValue(forKey: id)
        lock.unlock()
        callback?(decision)
    }

    /// Resume *all* pending handlers with `.deny`. Called on app
    /// shutdown so hook processes don't hang waiting for a Vigil
    /// that's gone. Deny is the safe default on shutdown — if the
    /// user quit mid-request, they likely didn't mean to approve.
    func denyAll() {
        lock.lock()
        let drained = callbacks
        let drainedQuestions = questionCallbacks
        callbacks.removeAll()
        questionCallbacks.removeAll()
        lock.unlock()
        for callback in drained.values {
            callback(.deny)
        }
        // Cancelled questions get nil — the hook translates that into
        // "User cancelled" feedback for the model.
        for callback in drainedQuestions.values {
            callback(nil)
        }
    }

    /// Register a callback to be invoked with the user's chosen
    /// option label (or nil on cancel) for an AskUserQuestion request.
    func registerQuestion(id: UUID, onResolve: @escaping (String?) -> Void) {
        lock.lock()
        questionCallbacks[id] = onResolve
        lock.unlock()
    }

    /// Resume the waiting question handler with the picked label,
    /// or nil to indicate the user cancelled/skipped.
    func resolveQuestion(id: UUID, with answer: String?) {
        lock.lock()
        let callback = questionCallbacks.removeValue(forKey: id)
        lock.unlock()
        callback?(answer)
    }

    /// For diagnostics: how many requests are currently suspended.
    var pendingCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return callbacks.count + questionCallbacks.count
    }
}
