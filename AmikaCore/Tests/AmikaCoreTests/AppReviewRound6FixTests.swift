// fable-review-app round 6 (docs/reviews/fable-app.md on claude/v15-fable-review-app): what this branch changed for it.
// Made-up words only.
import Testing
import Foundation
@testable import AmikaCore

@Suite struct AppReviewRound6FixTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    // New 1: a card read late wins over a first verdict without one; a first card is never taken back.
    @Test func theStrongerVerdictKeepsACard() {
        let card = CrisisBackstop.care(forUserText: "I want to kill myself", cardEnabled: true)
        #expect(card?.showsCard == true)
        #expect(TurnVerdicts.stronger(nil, card)?.showsCard == true)
        #expect(TurnVerdicts.stronger(card, nil)?.showsCard == true)
        #expect(TurnVerdicts.stronger(nil, nil) == nil)
    }

    // New 1: the card at the reply's end and her learner both read the verdict again.
    @Test func theCareAndTheLearnerReadTheVerdictAgain() throws {
        let model = try source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("let late = await turnVerdicts.verdict(id, heard, within: TurnVerdicts.replyWait)"))
        #expect(model.contains("verdict: TurnVerdicts.stronger(verdict, late)"))
        #expect(model.contains("let lastVerdict = TurnVerdicts.stronger(verdict, await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait))"))
        #expect(model.contains("shown : lastVerdict)"))
    }

    // New 2: what played at a Stop is read as streaming.run returns, before the producer and her turn settle.
    @Test func heardWordsAreReadAsRunReturns() throws {
        let model = try source("AmikaPhone/Models/PhoneModel.swift")
        guard let read = model.range(of: "let heardAtStop = streaming.heardWords(id)"),
              let cancel = model.range(of: "producer.cancel()  // after a Stop", range: read.upperBound..<model.endIndex),
              let settled = model.range(of: "await herTurn.settled()", range: read.upperBound..<model.endIndex) else {
            Issue.record("heardAtStop is not read before the producer is cancelled"); return
        }
        #expect(cancel.lowerBound < settled.lowerBound)
        #expect(!model.contains("if let spoken = streaming.heardWords(id)"))
    }

    // New 3: a route pause keeps what had played, so a Stop while paused counts it.
    @Test func aRoutePauseKeepsWhatPlayed() throws {
        let audio = try source("AmikaWatch/Services/AudioManager.swift")
        #expect(audio.contains("guard node.isPlaying else { return framesAtPause }"))
        #expect(audio.contains("if node.isPlaying { framesAtPause = playedFrames; node.pause() }"))
        #expect(audio.contains("framesAtPause = 0"))
    }

    // Still open from round 5: requests with their talk word just after still go to the Mac.
    @Test(arguments: [
        ("do I have any emails from Dana", MacNeed.mail),
        ("tell me the news from home", MacNeed.tools),
        ("add lunch with Tom to my calendar", MacNeed.tools),
        ("what's the weather like", MacNeed.tools),
        ("check the forecast for Saturday", MacNeed.tools),
        ("send Dana an email", MacNeed.mail),
        ("is there any news", MacNeed.tools),
    ])
    func requestsStillGoToTheMac(words: String, need: MacNeed) {
        #expect(MacNeed.of(words) == need)
    }
}

@Suite("The screen's time per turn, for phone-pocket's record (the lead, round 6)")
struct TurnVerdictsTimingTests {
    final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var now: TimeInterval = 100
        func read() -> TimeInterval { lock.lock(); defer { lock.unlock() }; return now }
        func advance(_ s: TimeInterval) { lock.lock(); now += s; lock.unlock() }
    }

    @Test("A screen past replyWait is late; one within it is not; a re-read keeps the first screen's time")
    func timedAndLate() async {
        let clock = Clock()
        let verdicts = await TurnVerdicts(clock: { clock.read() }) { text in
            clock.advance(text.contains("slow") ? 3 : 0.25); return nil
        }
        #expect(await verdicts.timing("t1") == nil)
        _ = await verdicts.verdict("t1", "made-up quick words")
        let quick = await verdicts.timing("t1")
        #expect(quick?.ms == 250 && quick?.late == false)
        _ = await verdicts.verdict("t1", "made-up slow words, a second transcription")
        #expect(await verdicts.timing("t1")?.ms == 250)
        _ = await verdicts.verdict("t2", "made-up slow words")
        let slow = await verdicts.timing("t2")
        #expect(slow?.ms == 3000 && slow?.late == true)
        await verdicts.forget()
        #expect(await verdicts.timing("t2") == nil)
    }
}
