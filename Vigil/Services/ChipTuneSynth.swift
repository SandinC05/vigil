import Foundation
import AVFoundation

/// Tiny programmatic chiptune generator — no external audio assets.
///
/// We pre-render short square-wave jingles into `AVAudioPCMBuffer`s and
/// schedule them through a shared `AVAudioPlayerNode`. A square wave gives
/// the NES/Game Boy bite that matches Vigil's visual personality.
///
/// Jingles are intentionally short (≈250 ms) so they feel like a system
/// notification, not a fanfare. Each note has a tiny attack/release ramp
/// to avoid the click you get from hard-edged PCM on/off.
@MainActor
final class ChipTuneSynth {

    static let shared = ChipTuneSynth()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var isSetup = false

    private let sampleRate: Double = 44_100

    private init() {}

    // MARK: - Public API

    /// "Quest complete" style rising triad — used when an agent finishes.
    func playFinishJingle() {
        let notes: [Note] = [
            Note(frequency: 1046.50, duration: 0.07), // C6
            Note(frequency: 1318.51, duration: 0.07), // E6
            Note(frequency: 1567.98, duration: 0.14), // G6
        ]
        schedule(notes: notes, volume: 0.22)
    }

    /// Low two-tone buzzer — used when GUARD denies a destructive command.
    func playDenyBuzz() {
        let notes: [Note] = [
            Note(frequency: 220.0, duration: 0.08), // A3
            Note(frequency: 164.81, duration: 0.14), // E3
        ]
        schedule(notes: notes, volume: 0.28)
    }

    // MARK: - Engine

    private func setupIfNeeded() {
        guard !isSetup else { return }
        engine.attach(player)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.connect(player, to: engine.mainMixerNode, format: format)

        do {
            try engine.start()
            isSetup = true
        } catch {
            NSLog("Vigil: ChipTuneSynth engine failed to start: \(error)")
        }
    }

    private func schedule(notes: [Note], volume: Float) {
        setupIfNeeded()
        guard isSetup else { return }

        guard let buffer = renderBuffer(notes: notes, volume: volume) else { return }

        player.scheduleBuffer(buffer, completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    // MARK: - Rendering

    private struct Note {
        let frequency: Double  // Hz
        let duration: Double   // seconds
    }

    /// Renders a sequence of square-wave notes into a mono PCM buffer.
    ///
    /// Envelope: 4 ms linear attack, 12 ms linear release per note. This is
    /// enough to kill DC clicks without softening the 8-bit character.
    private func renderBuffer(notes: [Note], volume: Float) -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!

        let totalDuration = notes.reduce(0.0) { $0 + $1.duration }
        let totalFrames = AVAudioFrameCount(totalDuration * sampleRate)
        guard totalFrames > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: totalFrames)
        else { return nil }

        buffer.frameLength = totalFrames
        let channel = buffer.floatChannelData![0]

        let attackFrames = Int(0.004 * sampleRate)
        let releaseFrames = Int(0.012 * sampleRate)

        var writeIndex = 0
        for note in notes {
            let noteFrames = Int(note.duration * sampleRate)
            let period = sampleRate / note.frequency

            for i in 0..<noteFrames {
                // Square wave: first half of the period is +1, second is -1.
                let phase = Double(i).truncatingRemainder(dividingBy: period)
                var sample: Float = phase < (period / 2) ? 1.0 : -1.0

                // Linear attack
                if i < attackFrames {
                    sample *= Float(i) / Float(attackFrames)
                }
                // Linear release
                let remaining = noteFrames - i
                if remaining < releaseFrames {
                    sample *= Float(remaining) / Float(releaseFrames)
                }

                channel[writeIndex] = sample * volume
                writeIndex += 1
            }
        }

        return buffer
    }
}
