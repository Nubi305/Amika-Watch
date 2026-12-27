import XCTest
import AmikaCore
@testable import Amika

/// docs/briefs/ship-fix.md 6: a clip of two sentences with a pause between comes back with words from both. The
/// clip is made here with her own voice, as her checkup makes its clip, so nothing of anyone's is in it. Before the
/// fix the first phrase alone came back (her checkup on a real iPhone: 1 of 9 words).
/// Where her voice or the system's speech model is not on the machine the test says "not measured" and skips: the
/// rule itself (the join) is tested on Linux in AmikaCore's HeardPhrasesTests.
final class HeardWholeClipTests: XCTestCase {
    static let first = CheckupScript.clipLine
    static let second = "Seven green apples fell from the old tree."
    static let pauseSeconds = 1.2
    static let rate = 24_000

    @MainActor
    func testAClipOfTwoSentencesWithAPauseComesBackWithWordsFromBoth() async throws {
        guard AnalyzerSpeech.isAvailable, LiteVoice.shared.voiceReady else {
            print("MEASURE HEARD-WHOLE not measured: analyzer=\(AnalyzerSpeech.isAvailable) her-voice=\(LiteVoice.shared.voiceReady)")
            throw XCTSkip("her voice or SpeechAnalyzer is not on this machine: not measured")
        }
        guard let one = await LiteVoice.shared.speak(Self.first), let two = await LiteVoice.shared.speak(Self.second) else {
            print("MEASURE HEARD-WHOLE not measured: her voice made no audio")
            throw XCTSkip("her voice made no audio: not measured")
        }
        let quiet = Data(count: Int(Self.pauseSeconds * Double(Self.rate)) * 2)
        let clip = one.audio + quiet + two.audio
        let texts: [String]
        do {
            texts = try await AnalyzerSpeech.transcripts(pcm: clip, sampleRate: Self.rate, timeout: 30, install: false)
        } catch AnalyzerSpeechError.assetsNotReady {
            print("MEASURE HEARD-WHOLE not measured: the speech model is not installed on this machine")
            throw XCTSkip("the speech model is not installed: not measured")
        }
        let best = texts.first ?? ""
        let a = CheckupScript.wordMatch(best, against: Self.first)
        let b = CheckupScript.wordMatch(best, against: Self.second)
        print("MEASURE HEARD-WHOLE readings=\(texts.count) first-sentence=\(String(format: "%.2f", a)) second-sentence=\(String(format: "%.2f", b)) best=\"\(best)\"")
        XCTAssertGreaterThanOrEqual(a, 0.5, "the first sentence's words are in what was heard: \"\(best)\"")
        XCTAssertGreaterThanOrEqual(b, 0.5, "the second sentence's words are in what was heard, not the first phrase alone: \"\(best)\"")
    }
    /// Live hearing (measured on a real iPhone: listening ended after about a second): the clip as a person makes
    /// it, two seconds of quiet first, then two sentences with a 0.9 s pause, goes through the recorder that ends
    /// Home's and Chat's Talk, and what it kept is transcribed. Every sentence's words are expected.
    @MainActor
    func testTwoSecondsOfQuietThenTwoSentencesAreRecordedWholeAndHeard() async throws {
        guard AnalyzerSpeech.isAvailable, LiteVoice.shared.voiceReady else {
            print("MEASURE LIVE-LISTENING not measured: analyzer=\(AnalyzerSpeech.isAvailable) her-voice=\(LiteVoice.shared.voiceReady)")
            throw XCTSkip("her voice or SpeechAnalyzer is not on this machine: not measured")
        }
        guard let one = await LiteVoice.shared.speak(Self.first), let two = await LiteVoice.shared.speak(Self.second) else {
            print("MEASURE LIVE-LISTENING not measured: her voice made no audio")
            throw XCTSkip("her voice made no audio: not measured")
        }
        func quiet(_ seconds: Double) -> [Int16] { [Int16](repeating: 0, count: Int(seconds * Double(Self.rate))) }
        let said = quiet(2) + PCM16.samples(one.audio) + quiet(0.9) + PCM16.samples(two.audio) + quiet(3)
        var recorder = UtteranceRecorder(sampleRate: Self.rate)
        recorder.maxSeconds = 30  // her two sentences can run past a turn's 10 s; the rule under test is the end, not the cap
        var outcome = UtteranceRecorder.Outcome.recording
        var fed = 0
        while fed < said.count, outcome == .recording {
            let end = min(said.count, fed + 1_024)
            outcome = recorder.feed(Array(said[fed..<end]))
            fed = end
        }
        guard case .done(let kept) = outcome else {
            print("MEASURE LIVE-LISTENING recorder=\(outcome) after \(String(format: "%.1f", Double(fed) / Double(Self.rate))) s")
            return XCTFail("the recorder did not keep what was said: \(outcome)")
        }
        let texts: [String]
        do {
            texts = try await AnalyzerSpeech.transcripts(pcm: PCM16.data(kept), sampleRate: Self.rate, timeout: 30, install: false)
        } catch AnalyzerSpeechError.assetsNotReady {
            print("MEASURE LIVE-LISTENING not measured: the speech model is not installed on this machine")
            throw XCTSkip("the speech model is not installed: not measured")
        }
        let best = texts.first ?? ""
        let a = CheckupScript.wordMatch(best, against: Self.first)
        let b = CheckupScript.wordMatch(best, against: Self.second)
        print("MEASURE LIVE-LISTENING kept=\(String(format: "%.1f", Double(kept.count) / Double(Self.rate)))s ended-at=\(String(format: "%.1f", Double(fed) / Double(Self.rate)))s first-sentence=\(String(format: "%.2f", a)) second-sentence=\(String(format: "%.2f", b)) best=\"\(best)\"")
        XCTAssertGreaterThanOrEqual(a, 0.5, "the first sentence's words are in what was heard: \"\(best)\"")
        XCTAssertGreaterThanOrEqual(b, 0.5, "the second sentence's words are in what was heard: \"\(best)\"")
    }
}
