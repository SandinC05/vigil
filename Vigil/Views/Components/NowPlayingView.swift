import SwiftUI

/// Compact mini player shown at the bottom of the expanded panel when
/// music is playing. Shows song title + artist and prev/play-pause/next
/// transport controls.
///
/// Layout:
/// ```
///  ♫  Song Title                    ◁   ❚❚   ▷
///     Artist Name
/// ```
struct NowPlayingView: View {
    @EnvironmentObject private var nowPlaying: NowPlayingService

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            artworkView

            VStack(alignment: .leading, spacing: 1) {
                Text(nowPlaying.title ?? "Not Playing")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.tail)

                if let artist = nowPlaying.artist, !artist.isEmpty {
                    Text(artist)
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(.white.opacity(0.42))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Spacer(minLength: 8)

            transportControls
        }
        .padding(.horizontal, PillPadding.horizontal)
        .padding(.vertical, 10)
    }

    /// Album art as a rounded square, or a pink music note fallback.
    @ViewBuilder
    private var artworkView: some View {
        if let art = nowPlaying.artwork {
            Image(nsImage: art)
                .resizable()
                .scaledToFill()
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: .black.opacity(0.4), radius: 4, y: 1)
        } else {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .frame(width: 32, height: 32)
                .overlay(
                    Image(systemName: "music.note")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.pink.opacity(0.85))
                )
        }
    }

    private var transportControls: some View {
        HStack(spacing: 16) {
            transportButton("backward.fill") {
                nowPlaying.previousTrack()
            }
            transportButton(
                nowPlaying.isPlaying ? "pause.fill" : "play.fill"
            ) {
                nowPlaying.togglePlayPause()
            }
            transportButton("forward.fill") {
                nowPlaying.nextTrack()
            }
        }
    }

    private func transportButton(
        _ symbol: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.72))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
