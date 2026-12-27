import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/ship-fix.md, live hearing, measured on a real iPhone: Talk listened for about a second and gave up
/// before anyone could speak. The recorder took any 60 ms of sound as their first word, so a click at the tap
/// "started" the turn and the 1.5 s of quiet after it ended it. Listening now never ends before speech: the
/// microphone's first moments and a click are not a first word; a pause ends it only after real speech; someone
/// who says nothing gets 8 s. Home's Talk, Chat's Talk and the request after a wake share this one recorder.
@Suite("ship-fix, live hearing: listening does not end before they have spoken")
struct ShipFixLiveListeningTests {
    static let rate = AudioFormat.uploadSampleRate

    func quiet(_ seconds: Double) -> [Int16] { [Int16](repeating: 3, count: Int(seconds * Double(Self.rate))) }
    func voice(_ seconds: Double) -> [Int16] {
        (0..<Int(seconds * Double(Self.rate))).map { Int16(8_000 * sin(Double($0) * 0.3)) }
    }
    func loud(_ samples: [Int16]) -> Double { Double(samples.filter { abs(Int($0)) > 100 }.count) / Double(Self.rate) }

    /// Fed in the microphone's buffer sizes; the first outcome that is not "recording", and the seconds fed by then.
    func run(_ clip: [Int16]) -> (UtteranceRecorder.Outcome, Double) {
        var r = UtteranceRecorder(sampleRate: Self.rate)
        var at = 0
        while at < clip.count {
            let end = min(clip.count, at + 683)
            let out = r.feed(Array(clip[at..<end]))
            at = end
            if out != .recording { return (out, Double(at) / Double(Self.rate)) }
        }
        return (.recording, Double(at) / Double(Self.rate))
    }

    @Test("A click at the tap, then two seconds of quiet, two sentences and a 0.9 s pause: every word is kept")
    func theWholeOfWhatTheySaid() {
        let clip = quiet(0.05) + voice(0.08) + quiet(1.9) + voice(1.2) + quiet(0.9) + voice(1.5) + quiet(3)
        let (out, at) = run(clip)
        guard case .done(let kept) = out else { Issue.record("not done: \(out)"); return }
        #expect(abs(loud(kept) - 2.7) < 0.3, "both sentences are in it: \(loud(kept)) s of voice")
        // 0.5 s before the first word, the sentences and their pause, then the 1.5 s that ended it.
        #expect(abs(Double(kept.count) / Double(Self.rate) - (0.5 + 1.2 + 0.9 + 1.5 + 1.5)) < 0.1)
        #expect(abs(at - (0.05 + 0.08 + 1.9 + 1.2 + 0.9 + 1.5 + 1.5)) < 0.1, "it ended 1.5 s after their last word, at \(at) s")
    }

    @Test("A click and then nobody speaks: still listening at 7.9 s, not heard at 8 s; it never ends at 1.6 s")
    func aClickIsNotAWord() {
        let click = quiet(0.4) + voice(0.1)
        #expect(run(click + quiet(7.3)).0 == .recording)
        let (out, at) = run(click + quiet(9))
        #expect(out == .nothingHeard)
        #expect(abs(at - 8) < 0.1)
    }

    @Test("The microphone's first 0.3 s is kept but is not a first word")
    func theStartIsNotJudged() {
        #expect(run(voice(0.28) + quiet(7.5)).0 == .recording)
        let (out, _) = run(voice(0.28) + quiet(8))
        #expect(out == .nothingHeard)
    }

    @Test("Someone already speaking when it starts is heard, start included")
    func speakingAtOnce() {
        let (out, _) = run(voice(1.5) + quiet(2))
        guard case .done(let kept) = out else { Issue.record("not done: \(out)"); return }
        #expect(abs(loud(kept) - 1.5) < 0.05)
    }

    @Test("A short word is a word")
    func aShortWord() {
        let (out, _) = run(quiet(1) + voice(0.3) + quiet(2))
        guard case .done(let kept) = out else { Issue.record("not done: \(out)"); return }
        #expect(abs(loud(kept) - 0.3) < 0.05)
    }

    @Test("A first word after 7 s is still heard, and at most 10 s is kept from half a second before it")
    func aLateStart() {
        let (out, at) = run(quiet(7) + voice(12))
        guard case .done(let kept) = out else { Issue.record("not done: \(out)"); return }
        #expect(kept.count == Self.rate * 10)
        #expect(abs(loud(kept) - 9.5) < 0.1)
        #expect(at < AwaitBound.recording, "the recording's clock never cuts it: \(at) s")
    }

    @Test("Home's Talk, Chat's Talk and the request after a wake record through this one recorder")
    func oneRule() throws {
        let capture = try AppReviewRound5FixTests.source("AmikaPhone/Services/PhoneAlwaysListening.swift")
        #expect(capture.contains("case .request: request = recorder.feed(samples)"))
        #expect(capture.contains("recorder = UtteranceRecorder(sampleRate: PhoneWakeCapture.sampleRate)"))
        #expect(try AppReviewRound5FixTests.source("AmikaPhone/Models/PhoneWiring.swift").contains("try capture.start(.request)"))
        #expect(try AppReviewRound5FixTests.source("AmikaPhone/Services/StreamingRelay.swift").contains("capture.start(.request)"))
    }
}
