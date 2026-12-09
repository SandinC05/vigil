import Foundation
import AppKit

/// Polls the currently playing track from Spotify or Apple Music.
///
/// Uses `/usr/bin/osascript` via `Process` (NOT `NSAppleScript` which
/// is main-thread-only and blocks the run loop — that was causing the
/// hover controller's mouse-polling timer to stall for ~3s per tick).
///
/// Queries are batched into as few subprocess calls as possible:
///   1. One call to check if the app is running (System Events).
///   2. One call to get state + title + artist + artwork in one go.
@MainActor
final class NowPlayingService: ObservableObject {

    @Published var title: String?
    @Published var artist: String?
    @Published var isPlaying: Bool = false
    @Published var artwork: NSImage?

    var hasNowPlaying: Bool {
        isPlaying && title != nil && !(title?.isEmpty ?? true)
    }

    private var timer: Timer?
    private var currentArtworkURL: String?
    private var currentApp: String?
    private var spotifyObserver: NSObjectProtocol?
    private var musicObserver: NSObjectProtocol?

    // MARK: - Lifecycle

    func start() {
        poll()

        // Spotify and Apple Music broadcast distributed notifications
        // the moment track/state changes. Subscribing gives us instant
        // updates instead of waiting up to 4s for the next poll tick.
        // We still keep a timer as a fallback for:
        //   - initial state when the app first launches
        //   - detecting when Spotify/Music quits (no notification sent)
        //   - catching edge cases where the userInfo isn't delivered
        let center = DistributedNotificationCenter.default()

        spotifyObserver = center.addObserver(
            forName: Notification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }

        musicObserver = center.addObserver(
            forName: Notification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }

        // Fallback poll every 15s. Distributed notifications cover the
        // common case (track change, play/pause) with zero latency, so
        // the timer only exists to catch app launch/quit and dropped
        // notifications. A tighter cadence was burning CPU on every
        // osascript spawn for no perceptible UX win.
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        let center = DistributedNotificationCenter.default()
        if let spotifyObserver {
            center.removeObserver(spotifyObserver)
        }
        spotifyObserver = nil
        if let musicObserver {
            center.removeObserver(musicObserver)
        }
        musicObserver = nil
    }

    // MARK: - Commands

    func togglePlayPause() {
        let app = currentApp ?? "Spotify"
        Task.detached { Self.osascript("tell application \"\(app)\" to playpause") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.poll() }
    }

    func nextTrack() {
        let app = currentApp ?? "Spotify"
        Task.detached { Self.osascript("tell application \"\(app)\" to next track") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.poll() }
    }

    func previousTrack() {
        let app = currentApp ?? "Spotify"
        Task.detached { Self.osascript("tell application \"\(app)\" to previous track") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.poll() }
    }

    // MARK: - Polling

    private func poll() {
        Task.detached { [weak self] in
            let result = Self.queryNowPlaying()
            await MainActor.run {
                guard let self else { return }
                if let result {
                    let trackChanged = self.title != result.title || self.artist != result.artist
                    self.title = result.title
                    self.artist = result.artist
                    self.isPlaying = true
                    self.currentApp = result.app
                    if (trackChanged || self.artwork == nil),
                       let url = result.artworkURL, url != self.currentArtworkURL {
                        self.currentArtworkURL = url
                        self.downloadArtwork(from: url)
                    }
                } else if self.isPlaying {
                    self.title = nil
                    self.artist = nil
                    self.isPlaying = false
                    self.artwork = nil
                    self.currentArtworkURL = nil
                    self.currentApp = nil
                }
            }
        }
    }

    // MARK: - Query (runs off main thread)

    private struct NowPlayingResult {
        let app: String
        let title: String
        let artist: String?
        let artworkURL: String?
    }

    private nonisolated static func queryNowPlaying() -> NowPlayingResult? {
        if let r = queryApp("Spotify", hasArtwork: true) { return r }
        if let r = queryApp("Music", hasArtwork: false) { return r }
        return nil
    }

    /// Checks if the app is running, then batches state + track info
    /// into a single osascript call. Two subprocess spawns total.
    private nonisolated static func queryApp(
        _ name: String,
        hasArtwork: Bool
    ) -> NowPlayingResult? {
        // 1. Is the app running? (don't launch it)
        guard let running = osascript(
            "tell application \"System Events\" to (name of processes) contains \"\(name)\""
        ), running == "true" else {
            return nil
        }

        // 2. Batch: state + title + artist (+ artwork url for Spotify)
        //    Delimited by "|||" so we parse in one shot.
        var batchScript = """
        tell application "\(name)"
            set s to player state as string
            set t to name of current track
            set a to artist of current track
        """
        if hasArtwork {
            batchScript += """

                set u to artwork url of current track
                return s & "|||" & t & "|||" & a & "|||" & u
            """
        } else {
            batchScript += """

                return s & "|||" & t & "|||" & a
            """
        }
        batchScript += "\nend tell"

        guard let raw = osascript(batchScript) else { return nil }
        let parts = raw.components(separatedBy: "|||")
        guard parts.count >= 3 else { return nil }

        let state = parts[0].trimmingCharacters(in: .whitespaces)
        guard state == "playing" else { return nil }

        let title = parts[1].trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return nil }

        let artist = parts[2].trimmingCharacters(in: .whitespaces)
        let artworkURL: String? = parts.count >= 4
            ? parts[3].trimmingCharacters(in: .whitespaces)
            : nil

        return NowPlayingResult(
            app: name,
            title: title,
            artist: artist.isEmpty ? nil : artist,
            artworkURL: artworkURL
        )
    }

    // MARK: - osascript via Process (thread-safe)

    /// Runs an AppleScript snippet via `/usr/bin/osascript` in a child
    /// process. Thread-safe — unlike `NSAppleScript` which is main-
    /// thread-only and was blocking the hover timer.
    @discardableResult
    private nonisolated static func osascript(_ source: String) -> String? {
        let task = Process()
        task.launchPath = "/usr/bin/osascript"
        task.arguments = ["-e", source]

        let out = Pipe()
        task.standardOutput = out
        task.standardError = Pipe()

        do { try task.run() } catch { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { return nil }
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Artwork download

    private func downloadArtwork(from urlString: String) {
        guard let url = URL(string: urlString) else {
            artwork = nil
            return
        }
        Task.detached {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                let image = NSImage(data: data)
                await MainActor.run { [weak self] in
                    self?.artwork = image
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.artwork = nil
                }
            }
        }
    }
}
