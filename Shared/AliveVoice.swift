// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// What her voice is saying, for her drawn body (docs/briefs/voice-motion.md). A player makes one call at each point
// (a line waits, starts, is over, Stop, a pause) and every face on screen reads it once a frame (AliveDirectorBox). The
// rules are AmikaCore's VoiceLines and LineFollower, tested on Linux. Measuring a line reads its whole audio: it runs
// off the main thread and never holds the audio; a line that begins first is followed from the moment it is measured.
// Only the iPhone's players call it. On the Watch and the Mac nobody does, so she moves there as before.
import Foundation
import AmikaCore

@MainActor
final class AliveVoice {
    static let shared = AliveVoice()

    private(set) var lines = VoiceLines()

    /// Kokoro made `text`'s audio (24 kHz, 16-bit, one channel): its own timings, better than the spelling's.
    func made(_ text: String, tokens: [String], durations: [Int], pcm: Data) {
        measure(text, again: true) {
            SpokenLine(text: text, tokens: tokens, durations: durations, samples: PCM16.samples(pcm), rate: Self.sampleRate)
        }
    }

    /// A sentence waits for the one before it, with its audio or for the system voice at `rate`.
    func waits(_ text: String, pcm: Data, owner: AnyObject) {
        measure(text, pcm)
        lines.waits(text, owner: ObjectIdentifier(owner))
    }

    func waits(_ text: String, rate: Float, owner: AnyObject) {
        measure(text, rate)
        lines.waits(text, owner: ObjectIdentifier(owner))
    }

    /// `text`'s audio starts now.
    func starts(_ text: String, pcm: Data, owner: AnyObject) {
        measure(text, pcm)
        lines.began(text, owner: ObjectIdentifier(owner), timed: true, at: Self.heard)
    }

    /// The system voice is asked for `text` now; `heard` says when it begins.
    func starts(_ text: String, rate: Float, owner: AnyObject) {
        measure(text, rate)
        lines.began(text, owner: ObjectIdentifier(owner), timed: false, at: Self.heard)
    }

    /// The system voice began `text` (VoiceMouth.wordsStarted).
    func heard(_ text: String) { lines.heard(text, at: Self.heard) }

    func ended(owner: AnyObject) { lines.ended(owner: ObjectIdentifier(owner)) }
    func stopped(owner: AnyObject) { lines.stopped(owner: ObjectIdentifier(owner)) }
    func paused(owner: AnyObject) { lines.paused(owner: ObjectIdentifier(owner), at: Self.now) }
    func resumed(owner: AnyObject) { lines.resumed(owner: ObjectIdentifier(owner), at: Self.now) }

    private nonisolated static let sampleRate = 24_000.0
    private static var now: TimeInterval { Date().timeIntervalSinceReferenceDate }
    /// When audio that starts now leaves the speaker, on the faces' clock.
    private static var heard: TimeInterval { now + VoiceMouth.shared.outputLatency }

    private func measure(_ text: String, _ pcm: Data) {
        measure(text) { SpokenLine(text: text, samples: PCM16.samples(pcm), rate: Self.sampleRate) }
    }

    private func measure(_ text: String, _ rate: Float) {
        // AVSpeechUtteranceDefaultSpeechRate (0.5) is about 14 letters a second; the pace scales with the rate.
        let pace = SpeechPlanner.systemLettersPerSecond * Double(max(0.1, rate)) / 0.5
        measure(text) { SpokenLine(systemVoice: text, lettersPerSecond: pace) }
    }

    private func measure(_ text: String, again: Bool = false, _ make: @escaping @Sendable () -> SpokenLine) {
        guard !text.isEmpty, again || !lines.has(text) else { return }
        let number = lines.build(text)
        Task.detached(priority: .userInitiated) {
            let line = make()
            await MainActor.run { AliveVoice.shared.lines.built(line, number: number) }
        }
    }
}

#if DEBUG
/// DEBUG, UI tests only (VoiceBodyUITests): whether her body follows a line, by what the director says, not by picture.
@MainActor
enum AliveVoiceProbe {
    private(set) static var line = "quiet lines=0 cuts=0 moved=0.00 now=0.00"
    private static var moved = 0.0

    static func saw(_ follower: LineFollower, _ director: AliveDirector, at t: TimeInterval) {
        let now = director.lineMove(at: t)
        moved = max(moved, now)
        line = "\(director.follows(at: t) ? "following" : "quiet") lines=\(follower.told) cuts=\(follower.cutOff) "
            + String(format: "moved=%.2f now=%.2f", moved, now)
    }
}
#endif
