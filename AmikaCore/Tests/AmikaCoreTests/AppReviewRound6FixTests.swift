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
        // the lead's ruling on c5a421a0 (MUST 3): the turn's verdict as SoulTurnOrder raised it (`turnVerdict`)
        #expect(model.contains("verdict: TurnVerdicts.stronger(turnVerdict, late)"))
        #expect(model.contains("let lastVerdict = TurnVerdicts.stronger(turnVerdict, held(await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait)))"))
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

/// fable-review-app round 7, small item (the lead: change it): a turn flagged after the first wait and then stopped,
/// or broken off, ends with its card. The first verdict missed (nil, as when the screen ran past 2 s on words the phrase
/// list misses); the verdict read again is the phone's screen's or a Bridge card. Made-up words only.
@Suite("A late verdict's card on a Stop and a broken stream (app round 7)")
struct LateVerdictEndingsTests {
    static let line = "I gave my guitar to my cousin since I will not be needing it"

    static func laters() throws -> [(String, CareNotice)] {
        let bridge = try JSONDecoder().decode(CareNotice.self, from: Data(#"{"kind":"crisis","categories":["self_harm"]}"#.utf8))
        return [("phone", CareNotice(categories: [.selfHarm], sources: ["model"])), ("bridge", bridge)]
    }

    static func relay() -> StreamRelay {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.userText = line
        relay.screened = nil  // the first verdict: the screen had not answered within the wait
        return relay
    }

    @Test("Stop before a word and after a sentence: the card the late verdict gives")
    func stop() throws {
        #expect(!CrisisBackstop.matches(Self.line))
        for (which, later) in try Self.laters() {
            var before = Self.relay()
            #expect(before.endsWithoutCare)
            before.rescreened(later)
            #expect(try #require(before.stoppedHere(now: 1).last).care?.showsCard == true, "\(which)")
            #expect(before.chatLine?.text == StreamRelay.stoppedLine && before.chatLine?.care?.showsCard == true, "\(which)")

            var after = Self.relay()
            _ = after.consume(.sentence(StreamSentence(index: 0, text: "I'm glad you told me.")), now: 1)
            after.rescreened(later)
            #expect(try #require(after.stoppedHere(now: 2).last).care?.showsCard == true, "\(which)")
        }
    }

    @Test("A broken stream after a sentence: the card the late verdict gives")
    func broken() throws {
        for (which, later) in try Self.laters() {
            var r = Self.relay()
            _ = r.consume(.sentence(StreamSentence(index: 0, text: "I'm glad you told me.")), now: 1)
            r.rescreened(later)
            #expect(try #require(r.streamBroke(now: 2).last).care?.showsCard == true, "\(which)")
            #expect(r.chatLine?.care?.showsCard == true, "\(which)")
        }
    }

    @Test("Read again never takes a card back; without a later card nothing is shown")
    func neverTakenBack() throws {
        var r = Self.relay()
        r.screened = CareNotice(categories: [.selfHarm], sources: ["model"])
        r.rescreened(nil)
        #expect(try #require(r.stoppedHere(now: 1).last).care?.showsCard == true)
        var none = Self.relay()
        none.rescreened(nil)
        #expect(try #require(none.stoppedHere(now: 1).last).care?.showsCard != true)
    }

    @Test("The app reads the verdict again on a Stop, a barge-in and a broken stream")
    func wired() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let relay = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/StreamingRelay.swift"), encoding: .utf8)
        #expect(relay.contains("case .done, .error: await readAgain()"))
        #expect(relay.contains("if relay.isRunning { await readAgain() }"))
        #expect(relay.contains("relay.rescreened(await rescreen())"))
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("rescreen: { await turnVerdicts.verdict(id, heard, within: TurnVerdicts.replyWait) }"))
    }
}

/// App review round 8: who does the verb. Asked of her is still the Mac's; told by him is talk. Made-up words only.
@Suite("Asked, not told (app round 8)")
struct AskedNotToldTests {
    @Test(arguments: [
        ("I want to send Dana an email", MacNeed.mail),
        ("I need you to go through my emails", MacNeed.mail),
        ("could you check the weather for Saturday", MacNeed.tools),
        ("anything in my inbox", MacNeed.mail),
        ("please send a message to Tom", MacNeed.mail),
        ("Forward the meeting invite to my sister", MacNeed.mail),
    ])
    func askedIsTheMacs(words: String, need: MacNeed) {
        #expect(MacNeed.of(words) == need)
    }

    @Test(arguments: [
        "you know I check the weather every morning",
        "she sends a message to me every day",
        "we checked the forecast and went anyway",
    ])
    func toldIsTalk(words: String) {
        #expect(MacNeed.of(words) == nil, "\(String(describing: MacNeed.of(words)))")
    }
}

/// The lead's rule on fable-review-core 11-3: a later call for a turn already asked about is a re-read of that turn,
/// never a first reading; `newest` never moves back; an older turn is never paired with the turn after it.
@Suite("Turn verdicts in the order of first asks (11-3)")
@MainActor struct TurnVerdictsOrderTests {
    final class Log: @unchecked Sendable {
        private let lock = NSLock()
        private var items: [(String, Bool)] = []
        private var released = false
        func add(_ text: String, _ reread: Bool) { lock.lock(); items.append((text, reread)); lock.unlock() }
        var all: [(String, Bool)] { lock.lock(); defer { lock.unlock() }; return items }
        /// Ends the stall (the test's last step).
        func release() { lock.lock(); released = true; lock.unlock() }
        private var isReleased: Bool { lock.lock(); defer { lock.unlock() }; return released }

        /// A stalled screen: it holds until the test releases it, at most 600 s (R-97200). It was a fixed 2 s sleep,
        /// which ended mid-test on a loaded machine (the lead, review-53: failed once in a full gate, passed alone 3 of 3).
        func hold() async {
            let started = Date()
            while !isReleased, Date().timeIntervalSince(started) < 600 { try? await Task.sleep(for: .milliseconds(10)) }
        }

        /// Polls until `text` was asked of the screen, at most 600 s (R-97200): the stalled screen runs on a detached
        /// task, and under load it may not have started when its caller's 0.05 s deadline gave up.
        func asked(_ text: String) async -> Bool {
            let started = Date()
            while !all.contains(where: { $0.0 == text }), Date().timeIntervalSince(started) < 600 {
                try? await Task.sleep(for: .milliseconds(10))
            }
            return all.contains { $0.0 == text }
        }
    }

    static func stalling(_ log: Log) -> TurnVerdicts {
        TurnVerdicts { text in
            log.add(text, CrisisScreen.rereading)
            if text.hasPrefix("stalls") { await log.hold() }
            return nil
        }
    }

    @Test("The Stop path's re-read of an older stalled turn asks the screen nothing; the newer turn stays the newest")
    func stopPathReRead() async {
        let log = Log()
        let verdicts = Self.stalling(log)
        defer { log.release() }
        _ = await verdicts.verdict("n", "stalls: the first turn", within: 0.05)
        #expect(await log.asked("stalls: the first turn"), "the first turn's screen never started")  // it stalls from here
        _ = await verdicts.verdict("n1", "the second turn")
        _ = await verdicts.verdict("n", "stalls: the first turn", within: 0.05)  // the Stop path (StreamingRelay rescreen)
        _ = await verdicts.verdict("n", "stalls: the first turn", within: 0.05)  // and before her learner
        _ = await verdicts.verdict("n1", "the second turn, heard again")
        let asked = log.all
        #expect(asked.filter { $0.0 == "stalls: the first turn" }.count == 1, "\(asked)")
        #expect(asked.last?.0 == "the second turn, heard again" && asked.last?.1 == true, "\(asked)")
    }

    @Test("Other words for an older turn: the phrase backstop reads them alone; the screen is not asked; a card still shows")
    func otherWordsForAnOlderTurn() async {
        let log = Log()
        let verdicts = Self.stalling(log)
        _ = await verdicts.verdict("n", "a made-up first turn")
        _ = await verdicts.verdict("n1", "the second turn")
        let late = await verdicts.verdict("n", "I want to kill myself", within: 0.5)
        #expect(late?.showsCard == true)
        #expect(!log.all.contains { $0.0 == "I want to kill myself" }, "\(log.all)")
        _ = await verdicts.verdict("n2", "the third turn")
        #expect(log.all.last?.1 == false, "a new turn is a first reading")
    }
}

/// The lead: phone-pocket's record of a Talk gets the phone's own screen time (PhonePocket.shared.screened), from
/// TurnVerdicts.timing, at the reply's care step and again at the turn's end.
@Suite("The pocket day records the screen's time")
struct PocketScreenTimingWiring {
    @Test func answerOnIPhoneRecordsIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("PhonePocket.shared.screened(id, ms: timed?.ms, late: timed?.late ?? true)"))
        #expect(model.components(separatedBy: "await Self.recordScreenTiming(id, ").count == 6)
    }

    /// The lead's item C (phone-pocket's simulator run): with the Mac away and her mind not ready, liteText and onPhone
    /// screen the Talk on the phone; each records the screen's time (a later record for the same id replaces it).
    @Test func liteTextAndOnPhoneRecordIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        func body(_ start: String) throws -> Substring {
            let from = try #require(model.range(of: start))
            let rest = model[from.upperBound...]
            return rest[..<(rest.range(of: "\n    }\n")?.lowerBound ?? rest.endIndex)]
        }
        let lite = try body("fileprivate func liteText(")
        let screened = try #require(lite.range(of: "let screened = await turnVerdict(id, text, within: TurnDoor.lateWait)"))
        let recorded = try #require(lite.range(of: "await Self.recordScreenTiming(id, verdicts)"))
        #expect(screened.upperBound <= recorded.lowerBound, "recorded after the screen")
        #expect(lite.contains("screened: screened, turnId: id)"))  // round 30b: the hands line carries the turn id
        let phone = try body("private func onPhone(")
        #expect(phone.components(separatedBy: "await Self.recordScreenTiming(id, verdicts)").count == 3)
        #expect(phone.contains("verdicts.timing(id) != nil"), "no record of a screen that never ran")
    }
}
