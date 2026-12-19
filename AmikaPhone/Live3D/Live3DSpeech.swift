// What her voice is saying, for the 3D look's mouth (docs/briefs/live-3d.md step 4). The iPhone's players tell it when
// a line starts and stops; the 3D stage reads it each frame and turns a line into a SpeechPlan (AmikaCore
// SpeechPlanner): from Kokoro's tokens and durations when Kokoro made the audio, else estimated from the line's
// spelling (the system voice, or audio of known length without tokens). Audio with neither text nor tokens (a
// streamed sentence) leaves the mouth to VoiceMouth, the drawn look's follower of the audio itself.
import Foundation
import AmikaCore

@MainActor
final class Live3DSpeech {
    static let shared = Live3DSpeech()

    enum Line: Equatable {
        /// Kokoro's audio: every token's phoneme and predicted duration.
        case kokoro(text: String, tokens: [String], durations: [Int], seconds: Double)
        /// Audio of known length, no timings: the spelling's estimate stretched to it.
        case audio(text: String, seconds: Double)
        /// The system voice at `rate` (AVSpeechUtterance's rate): the spelling's estimate at its pace.
        case systemVoice(text: String, rate: Float)
    }

    /// Bumped on every start and stop: the stage acts on a change.
    private(set) var serial = 0
    private(set) var line: Line?
    /// Kokoro's timings for lines it has made, by their text, until they play (a few at most).
    private var prepared: [(text: String, tokens: [String], durations: [Int], seconds: Double)] = []

    /// Kokoro made `text`'s audio: keep its timings for when it plays.
    func prepared(text: String, tokens: [String], durations: [Int], seconds: Double) {
        prepared.removeAll { $0.text == text }
        prepared.append((text, tokens, durations, seconds))
        if prepared.count > 4 { prepared.removeFirst(prepared.count - 4) }
    }

    /// Audio of `seconds` saying `text` starts now.
    func audioStarted(text: String, seconds: Double) {
        guard !text.isEmpty else { return }
        if let k = prepared.lastIndex(where: { $0.text == text }) {
            let p = prepared.remove(at: k)
            start(.kokoro(text: text, tokens: p.tokens, durations: p.durations, seconds: seconds > 0 ? seconds : p.seconds))
        } else if seconds > 0 {
            start(.audio(text: text, seconds: seconds))
        }
    }

    /// The system voice starts reading `text` now.
    func systemVoiceStarted(text: String, rate: Float) {
        guard !text.isEmpty else { return }
        start(.systemVoice(text: text, rate: rate))
    }

    func stopped() {
        guard line != nil else { return }
        line = nil
        serial += 1
    }

    private func start(_ line: Line) {
        self.line = line
        serial += 1
    }

    /// The line as a plan whose audio starts at `start` on the director's clock.
    static func plan(_ line: Line, start: TimeInterval) -> SpeechPlan {
        switch line {
        case .kokoro(let text, let tokens, let durations, let seconds):
            return SpeechPlanner.kokoro(text: text, tokens: tokens, durations: durations, audioSeconds: seconds, start: start)
        case .audio(let text, let seconds):
            return SpeechPlanner.systemVoice(text: text, start: start).stretched(to: seconds)
        case .systemVoice(let text, let rate):
            // AVSpeechUtteranceDefaultSpeechRate (0.5) is about 14 letters a second; the pace scales with the rate.
            let pace = SpeechPlanner.systemLettersPerSecond * Double(max(0.1, rate)) / 0.5
            return SpeechPlanner.systemVoice(text: text, start: start, lettersPerSecond: pace)
        }
    }

    /// VoiceMouth's drawn mouth as the five VRM mouth weights (aa ih ou ee oh), for audio with no line.
    static func weights(_ shape: MouthShape?) -> [Double] {
        var w = [Double](repeating: 0, count: MotionExpression.mouth.count)
        guard let shape else { return w }
        let target: MotionExpression? = switch shape.mouth {
        case .a: .aa
        case .i: .ih
        case .u: .ou
        case .e: .ee
        case .o: .oh
        case .closed, .smile, .frown: nil
        }
        if let target, let k = MotionExpression.mouth.firstIndex(of: target) { w[k] = shape.open }
        // Capped and mixed as her planned mouth is (MotionMouth): never a single shape wide open.
        w = MotionMouth.blend(w)
        return w
    }
}
