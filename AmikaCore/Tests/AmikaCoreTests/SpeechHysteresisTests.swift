import Foundation
import Testing
@testable import AmikaCore

/// Scripted probabilities per 32 ms chunk; times come from the chunk index, never a clock (R-024).
@Suite("Two-threshold voice activity (voice-turns, take 3)")
struct SpeechHysteresisTests {
    static let chunk = 0.032

    /// Feeds `probabilities` from chunk `from` on; returns each event with the chunk that gave it.
    static func run(_ vad: inout SpeechHysteresis, _ probabilities: [Float], from: Int = 0) -> [(Int, SpeechHysteresis.Event)] {
        var out: [(Int, SpeechHysteresis.Event)] = []
        for (offset, p) in probabilities.enumerated() {
            let i = from + offset
            if let event = vad.feed(probability: p, start: Double(i) * chunk, end: Double(i + 1) * chunk) { out.append((i, event)) }
        }
        return out
    }

    static func near(_ a: TimeInterval, _ b: TimeInterval) -> Bool { abs(a - b) < 1e-9 }

    @Test func speechIsConfirmedAfterAQuarterSecondAndStartsAtItsFirstChunk() {
        var vad = SpeechHysteresis()
        let events = Self.run(&vad, [Float](repeating: 0.9, count: 8))
        #expect(events.count == 1)
        #expect(events.first?.0 == 7)  // 8 x 32 ms = 0.256 s >= 0.25 s; 7 chunks (0.224 s) is not yet
        if case .started(let at)? = events.first?.1 { #expect(Self.near(at, 0)) } else { Issue.record("no start") }
        #expect(vad.voiced)
    }

    @Test func aShortBlipIsAFalseAlarm() {
        var vad = SpeechHysteresis()
        #expect(Self.run(&vad, [0.9, 0.9, 0.9, 0.2]).isEmpty)
        #expect(!vad.voiced)
        #expect(vad.state == .silence)
    }

    @Test func aSoftStretchBetweenTheThresholdsHoldsSpeech() {
        var vad = SpeechHysteresis()
        _ = Self.run(&vad, [Float](repeating: 0.9, count: 8))
        #expect(Self.run(&vad, [Float](repeating: 0.4, count: 20), from: 8).isEmpty)
        #expect(vad.voiced)
    }

    @Test func aDipShorterThanMinSilenceResumesWithNoEnd() {
        var vad = SpeechHysteresis()
        _ = Self.run(&vad, [Float](repeating: 0.9, count: 8))
        let events = Self.run(&vad, [0.2, 0.2, 0.2, 0.9], from: 8).map(\.1)
        #expect(events.count == 2)
        if case .paused(let at)? = events.first { #expect(Self.near(at, 8 * Self.chunk)) } else { Issue.record("no pause") }
        if case .resumed(let at)? = events.last { #expect(Self.near(at, 11 * Self.chunk)) } else { Issue.record("no resume") }
        #expect(vad.voiced)
    }

    @Test func quietPastMinSilenceEndsSpeechWhereTheQuietBegan() {
        var vad = SpeechHysteresis()
        _ = Self.run(&vad, [Float](repeating: 0.9, count: 8))
        let events = Self.run(&vad, [0.2, 0.2, 0.2, 0.2], from: 8)
        #expect(events.map(\.0) == [8, 11])  // 4 x 32 ms = 0.128 s >= 0.1 s; 3 (0.096 s) is not yet
        if case .ended(let at)? = events.last?.1 { #expect(Self.near(at, 8 * Self.chunk)) } else { Issue.record("no end") }
        #expect(!vad.voiced)
    }

    @Test func oneLoudChunkInSilenceIsAClickNotSpeech() {
        var vad = SpeechHysteresis()
        #expect(Self.run(&vad, [0.1, 0.95, 0.1, 0.1]).isEmpty)
        #expect(!vad.voiced)
    }

    @Test func withNoMinSilenceAPauseNeverEndsAndResumesAtOnset() {
        var vad = SpeechHysteresis(config: PhoneSpeechEnd.listening)
        _ = Self.run(&vad, [Float](repeating: 0.9, count: 8))
        let quiet = Self.run(&vad, [Float](repeating: 0.05, count: 100), from: 8).map(\.1)
        #expect(quiet == [.paused(at: 8 * Self.chunk)])
        // between the thresholds inside a pause: still quiet; at onset: speech again at once (no 0.25 s to confirm)
        #expect(Self.run(&vad, [0.4], from: 108).isEmpty)
        #expect(!vad.voiced)
        #expect(Self.run(&vad, [0.6], from: 109).map(\.1) == [.resumed(at: 109 * Self.chunk)])
        #expect(vad.voiced)
    }

    @Test func aBrokenProbabilityIsQuiet() {
        var vad = SpeechHysteresis()
        #expect(Self.run(&vad, [Float](repeating: .nan, count: 10)).isEmpty)
        _ = Self.run(&vad, [Float](repeating: 0.9, count: 8), from: 10)
        #expect(vad.voiced)
        #expect(Self.run(&vad, [.infinity], from: 18).map(\.1) == [.paused(at: 18 * Self.chunk)])
    }
}

/// A made-up Silero: answers in order, or by the window's loudness; can fail.
final class ScriptedSpeech: SpeechProbabilityModel {
    var answers: [Float]
    var calls = 0
    var windows: [[Float]] = []
    var fails = false

    init(_ answers: [Float] = []) { self.answers = answers }

    func speechProbability(window: [Float], state: inout SileroState) throws -> Float {
        struct Broken: Error {}
        calls += 1
        windows.append(window)
        if fails { throw Broken() }
        if calls <= answers.count { return answers[calls - 1] }
        // by loudness: the made-up voice is 9,000, the quiet 40
        return (window.suffix(SpeechGate.chunk).map(abs).max() ?? 0) > 0.1 ? 0.9 : 0.05
    }
}

@Suite("The iPhone's end of turn by speech probability (voice-turns, take 3)")
struct PhoneSpeechEndListensTests {
    /// 16 kHz PCM16: `voice` seconds at 9,000, then `quiet` seconds at 40, cut into the Watch's 0.2 s chunks.
    static func chunks(voice: Double, quiet: Double) -> [Data] {
        var samples = [Int16](repeating: 9_000, count: Int(voice * 16_000))
        samples += [Int16](repeating: 40, count: Int(quiet * 16_000))
        let pcm = samples.withUnsafeBytes { Data($0) }
        return stride(from: 0, to: pcm.count, by: 6_400).map { pcm.subdata(in: $0..<min(pcm.count, $0 + 6_400)) }
    }

    @Test func itAsksOnceAtTheProbabilityPauseAndHearsWholeWindows() {
        let model = ScriptedSpeech()
        var phone = PhoneSpeechEnd(judged: true, listens: PhoneSpeechEnd.listening)
        var steps: [PhoneSpeechEnd.Step] = []
        for (i, chunk) in Self.chunks(voice: 1.024, quiet: 1.0).enumerated() {
            steps += phone.steps(index: i, data: chunk, speech: model)
        }
        let asks = steps.compactMap { step -> Data? in if case .ask(_, let pcm, _) = step { pcm } else { nil } }
        #expect(asks.count == 1)
        // voice is windows 0...31 (confirmed at window 7); the last voiced window ends at 1.024 s, and 0.2 s of quiet
        // after it is reached at the end of the 39th window (1.248 s): the judge hears exactly 39 whole windows
        #expect(asks.first?.count == 39 * 512 * 2)
        #expect(model.windows.allSatisfy { $0.count == SpeechGate.window })
        // the context is the previous window's last 64 samples
        #expect(model.windows[1].prefix(64).allSatisfy { abs($0 - 9_000 / 32_768) < 1e-6 })
    }

    @Test func aSoftTrailBetweenTheThresholdsDoesNotOpenAPause() {
        // 0.512 s loud (16 windows), then 0.4 for 16 windows (a soft trailing word), then quiet
        let model = ScriptedSpeech([Float](repeating: 0.9, count: 16) + [Float](repeating: 0.4, count: 16)
                                   + [Float](repeating: 0.05, count: 40))
        var phone = PhoneSpeechEnd(judged: true, listens: PhoneSpeechEnd.listening)
        var askedAt: Int?
        for (i, chunk) in Self.chunks(voice: 0, quiet: 2.4).enumerated() {
            for step in phone.steps(index: i, data: chunk, speech: model) {
                if case .ask(_, let pcm, _) = step, askedAt == nil { askedAt = pcm.count / 2 / 512 }
            }
        }
        // speech holds through the soft part (0.4 is above offset), so the pause opens only after window 31 (1.024 s)
        // and is asked 0.2 s later, after 39 windows; the peak rule would have asked 0.512 s earlier
        #expect(askedAt == 39)
    }

    @Test func aClickBeforeSpeechNeverStartsTheTurn() {
        // one loud window in quiet: no voice, so no ask and no end, however long the quiet
        let model = ScriptedSpeech([0.05, 0.95] + [Float](repeating: 0.05, count: 200))
        var phone = PhoneSpeechEnd(judged: true, listens: PhoneSpeechEnd.listening)
        var steps: [PhoneSpeechEnd.Step] = []
        for (i, chunk) in Self.chunks(voice: 0, quiet: 5).enumerated() { steps += phone.steps(index: i, data: chunk, speech: model) }
        #expect(steps.isEmpty)
    }

    @Test func aModelErrorFallsBackToThePeakRuleForThatWindow() {
        let model = ScriptedSpeech()
        model.fails = true
        var phone = PhoneSpeechEnd(judged: false, listens: PhoneSpeechEnd.listening)
        var ended = false
        for (i, chunk) in Self.chunks(voice: 1.0, quiet: 2.0).enumerated() {
            ended = ended || phone.steps(index: i, data: chunk, speech: model).contains(.announce(byMeaning: false))
        }
        // peak 1 for the voiced windows: confirmed after 0.25 s, ended 1.5 s after the voice (unjudged)
        #expect(ended)
        #expect(phone.modelErrors > 0)
    }

    @Test func withoutAModelItIsThePeakRuleAsBefore() {
        var listening = PhoneSpeechEnd(judged: false, listens: PhoneSpeechEnd.listening)
        var plain = PhoneSpeechEnd(judged: false)
        for (i, chunk) in Self.chunks(voice: 1.0, quiet: 2.0).enumerated() {
            #expect(listening.steps(index: i, data: chunk) == plain.steps(index: i, data: chunk))
        }
    }
}
