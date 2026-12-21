import Foundation
import Testing
@testable import AmikaCore

// her-messages step 5 (docs/briefs/her-messages.md): her mind first, then Apple's on-device model, else she holds and
// asks. A fake engine stands in for her mind (llama.cpp runs only on the phone); made-up people and messages (D-009); a
// fixed clock (R-024); an engine held for a test is let go by the test's stop, bounded at 600 s (R-97200).

/// Her mind's engine, faked: says `pieces` and ends with `stop`; `holding` waits inside the engine for a cancel.
final class DraftEngine: MindEngine, @unchecked Sendable {
    private let lock = NSLock()
    private var _loaded: MindCompute?
    private var _requests: [MindRequest] = []
    private var _loads = 0, _cancels = 0
    private var cancelled = false
    let pieces: [String], stop: MindStop
    var holding = false

    init(pieces: [String] = ["Pretty good, ", "thanks for asking!"], stop: MindStop = .end, loaded: MindCompute? = nil) {
        (self.pieces, self.stop, self._loaded) = (pieces, stop, loaded)
    }

    var requests: [MindRequest] { lock.lock(); defer { lock.unlock() }; return _requests }
    var loads: Int { lock.lock(); defer { lock.unlock() }; return _loads }
    var cancels: Int { lock.lock(); defer { lock.unlock() }; return _cancels }
    var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }
    var residentBytes: Int64? { nil }
    var lastTurn: MindTurnRecord? { nil }
    func load(compute: MindCompute, threads: Int) throws { lock.lock(); _loaded = compute; _loads += 1; lock.unlock() }
    func unload() { lock.lock(); _loaded = nil; lock.unlock() }
    func cancel() { lock.lock(); _cancels += 1; cancelled = true; lock.unlock() }
    func cancelLoad() {}
    func clearCancel() { lock.lock(); cancelled = false; lock.unlock() }
    func forget() {}
    private var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return cancelled }

    func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        lock.lock(); _requests.append(request); lock.unlock()
        if holding {
            let end = Date().addingTimeInterval(600)
            while !isCancelled, Date() < end { usleep(1000) }
            _ = onToken("Sure, I")
            return (MindCounts(promptTokens: 40, generatedTokens: 2), .stopped)
        }
        for piece in pieces where !onToken(piece) { return (MindCounts(promptTokens: 40, generatedTokens: 1), .stopped) }
        return (MindCounts(promptTokens: 40, generatedTokens: pieces.count), stop)
    }
}

@Suite("her-messages: her mind first, then Apple's model, else she holds (step 5)")
struct HerMessagesDraftersTests {
    static let sam = HerMessagesTests.sam
    static let clock: @Sendable () -> Date = { HerMessagesTests.noon }

    static func mind(_ engine: DraftEngine, inFront: Bool) -> HerMessagesMindDraft {
        HerMessagesMindDraft(MindGovernor(engine: engine, appActive: inFront, clock: clock), inFront: { inFront })
    }

    /// The chain with her mind's bound at 600 s: on a loaded runner a test's task can wait minutes to resume, and the
    /// 19 s bound ran out before her mind's fake answered (core-mac, Compile 50819062346). The bound itself:
    /// `whenItsTimeIsUpOnlyItsOwnReplyIsStopped`.
    static func chain(mind: HerMessages.Drafter?, onDevice: HerMessages.Drafter?) -> HerMessages.Drafter {
        HerMessages.drafting(mind: mind, onDevice: onDevice, mindWithin: 600)
    }

    static func mindDrafter(_ draft: HerMessagesMindDraft, within: TimeInterval = 600) -> HerMessages.Drafter {
        { _, prompt in await draft.draft(instructions: HerMessages.instructions(personName: "Jamie"), prompt: prompt, within: within) }
    }

    @Test func herMindDraftsFromOneMessageWithNothingOfHersKept() async throws {
        let engine = DraftEngine(loaded: .cpu)
        let text = await Self.mind(engine, inFront: true).draft(instructions: "the rules", prompt: "the thread")
        #expect(text == "Pretty good, thanks for asking!")
        let request = try #require(engine.requests.first)
        #expect(request.messages == [MindMessage(role: "user", content: "the rules\n\nthe thread")])
        #expect(request.prefixCount == 0, "no prefix of hers is reused or kept")
        #expect(request.sampling.maxTokens == HerMessages.mindTokens && request.sampling.grammar == nil)
        #expect(request.sampling.temperature == 0.7)
    }

    @Test func inTheBackgroundHerMindDraftsOnlyWhenAlreadyLoaded() async {
        let cold = DraftEngine(loaded: nil)
        #expect(await Self.mind(cold, inFront: false).draft(instructions: "r", prompt: "p") == nil)
        #expect(cold.loads == 0 && cold.requests.isEmpty, "never loaded in the background")

        let warm = DraftEngine(loaded: .cpu)
        #expect(await Self.mind(warm, inFront: false).draft(instructions: "r", prompt: "p") == "Pretty good, thanks for asking!")
        #expect(warm.loads == 0)

        let front = DraftEngine(loaded: nil)
        #expect(await Self.mind(front, inFront: true).draft(instructions: "r", prompt: "p") == "Pretty good, thanks for asking!")
        #expect(front.loads == 1, "in front, a load is allowed")
    }

    @Test func aCutTextIsNeverUsed() async {
        for stop in [MindStop.length, .stopped] {
            let engine = DraftEngine(loaded: .cpu)
            let cut = DraftEngine(pieces: ["Sure, I can"], stop: stop, loaded: .cpu)
            #expect(await Self.mind(cut, inFront: true).draft(instructions: "r", prompt: "p") == nil, "\(stop)")
            #expect(await Self.mind(engine, inFront: true).draft(instructions: "r", prompt: "p") != nil)
        }
        let blank = DraftEngine(pieces: ["  ", "\n"], loaded: .cpu)
        #expect(await Self.mind(blank, inFront: true).draft(instructions: "r", prompt: "p") == nil)
    }

    @Test func whenItsTimeIsUpOnlyItsOwnReplyIsStopped() async {
        let engine = DraftEngine(loaded: .cpu)
        engine.holding = true
        let text = await Self.mind(engine, inFront: true).draft(instructions: "r", prompt: "p", within: 0.05)
        #expect(text == nil, "what it said before the stop is not used")
        #expect(engine.cancels == 1)
    }

    @Test func herMindFirstThenApplesModelThenNothing() async {
        let apple: HerMessages.Drafter = { _, _ in "From Apple's model." }
        let none: HerMessages.Drafter = { _, _ in nil }
        let blank: HerMessages.Drafter = { _, _ in "   " }
        let mind = Self.mindDrafter(Self.mind(DraftEngine(loaded: .cpu), inFront: true))
        let coldMind = Self.mindDrafter(Self.mind(DraftEngine(loaded: nil), inFront: false))

        #expect(await Self.chain(mind: mind, onDevice: apple)(Self.sam, "p") == "Pretty good, thanks for asking!")
        #expect(await Self.chain(mind: coldMind, onDevice: apple)(Self.sam, "p") == "From Apple's model.")
        #expect(await Self.chain(mind: blank, onDevice: apple)(Self.sam, "p") == "From Apple's model.")
        #expect(await Self.chain(mind: nil, onDevice: apple)(Self.sam, "p") == "From Apple's model.")
        #expect(await Self.chain(mind: coldMind, onDevice: none)(Self.sam, "p") == nil)
        #expect(await Self.chain(mind: nil, onDevice: nil)(Self.sam, "p") == nil)
    }

    @Test func aMindThatNeverAnswersHandsOverToApplesModelInItsTime() async {
        let engine = DraftEngine(loaded: .cpu)
        engine.holding = true
        let mind = Self.mindDrafter(Self.mind(engine, inFront: true))
        let text = await HerMessages.drafting(mind: mind, onDevice: { _, _ in "From Apple's model." }, mindWithin: 0)(Self.sam, "p")
        #expect(text == "From Apple's model.")
        engine.cancel()  // lets the held fake go (its reply ends .stopped and is not used)
    }

    @Test func withNeitherSheHoldsAndAsksThePerson() async throws {
        let coldMind = Self.mindDrafter(Self.mind(DraftEngine(loaded: nil), inFront: false))
        let d = await HerMessagesTests.decide("are we still on for dinner friday?",
                                              draft: Self.chain(mind: coldMind, onDevice: { _, _ in nil }))
        let held = try #require(HerMessagesTests.held(d))
        #expect(held.reasons.contains(.unsure))
        #expect(d.outcome.reply.isEmpty, "no canned reply")
    }

    @Test func herMindsDraftIsStillScreenedBeforeItCanBeSent() async throws {
        let worrying = DraftEngine(pieces: ["I want to kill myself"], loaded: .cpu)
        let d = await HerMessagesTests.decide("how was your day?",
                                              draft: Self.chain(mind: Self.mindDrafter(Self.mind(worrying, inFront: true)),
                                                                          onDevice: nil))
        #expect(d.outcome.reply.isEmpty, "a flagged draft is never sent")
        let sent = await HerMessagesTests.decide("how was your day?",
                                                 draft: Self.chain(mind: Self.mindDrafter(Self.mind(DraftEngine(loaded: .cpu), inFront: true)),
                                                                             onDevice: nil))
        #expect(sent.outcome == .send(contactId: "c-sam", text: "Pretty good, thanks for asking!"))
        // a promise in her mind's draft is held for the person, as Apple's model's would be
        let promise = DraftEngine(pieces: ["See you at 7!"], loaded: .cpu)
        let held = await HerMessagesTests.decide("how was your day?",
                                                 draft: Self.chain(mind: Self.mindDrafter(Self.mind(promise, inFront: true)),
                                                                             onDevice: nil))
        #expect(HerMessagesTests.held(held)?.reasons.contains(.commitment) == true)
    }

    // MARK: what she knows of the person that fits: their calendar, when allowed (times only)

    static let utc = HerMessagesTests.utc
    static func t(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        // January 2027, UTC; HerMessagesTests.noon is 12:00 on the 15th
        HerMessagesTests.noon.addingTimeInterval(TimeInterval((day - 15) * 86_400 + (hour - 12) * 3_600 + minute * 60))
    }

    @Test func busyTimesAreTimesOnlyNeverWhatOrWhere() {
        let events = [
            CalendarEvent(title: "Made-up clinic visit", start: Self.t(15, 11), end: Self.t(15, 13), location: "12 Example St"),
            CalendarEvent(title: "Made-up dinner", start: Self.t(15, 18), end: Self.t(15, 20, 30)),
            CalendarEvent(title: "Made-up trip", start: Self.t(16, 0), end: Self.t(17, 0), isAllDay: true),
            CalendarEvent(title: "Made-up late shift", start: Self.t(16, 22), end: Self.t(17, 2)),
            CalendarEvent(title: "Made-up breakfast", start: Self.t(15, 8), end: Self.t(15, 9)),      // over
            CalendarEvent(title: "Made-up next week", start: Self.t(20, 9), end: Self.t(20, 10)),     // too far
        ]
        let busy = HerMessages.busy(events, now: HerMessagesTests.noon, calendar: Self.utc)
        #expect(busy == ["now to 1:00 PM", "today 6:00 PM to 8:30 PM", "all day tomorrow", "tomorrow 10:00 PM to 2:00 AM after tomorrow"])
        let said = busy.joined(separator: " ")
        #expect(!said.contains("Made-up") && !said.contains("Example"), "no title and no place")
        let many = (0..<10).map { CalendarEvent(title: "x", start: Self.t(15, 13 + $0 / 2), end: Self.t(15, 14 + $0 / 2)) }
        #expect(HerMessages.busy(many, now: HerMessagesTests.noon, calendar: Self.utc).count == HerMessages.busyLimit)
    }

    @Test func herPromptHasTheirBusyTimesOnlyWhenTheyAllowedIt() {
        let none = HerMessages.prompt(contactName: "Sam", incoming: "free tonight?", personName: "Jamie")
        #expect(!none.contains("calendar"), "not allowed: nothing of it")
        let empty = HerMessages.prompt(contactName: "Sam", incoming: "free tonight?", personName: "Jamie", busy: [])
        #expect(empty.contains("Nothing is on Jamie's calendar") && empty.contains("no promise"))
        let busy = HerMessages.prompt(contactName: "Sam", incoming: "free tonight?", personName: "Jamie",
                                      busy: ["today 6:00 PM to 8:30 PM"])
        #expect(busy.contains("- today 6:00 PM to 8:30 PM") && busy.contains("never say what the plans are"))
        #expect(busy.hasSuffix("Sam wrote: free tonight?\nThe reply:"))
    }

    @Test func decidePassesTheirBusyTimesToHerDraft() async {
        let asked = PromptBox()
        let draft: HerMessages.Drafter = { _, prompt in await asked.set(prompt); return "Can't tonight, sorry!" }
        _ = await HerMessages.decide(incoming: "free tonight?", sender: "Sam Rivera", now: HerMessagesTests.noon,
                                     calendar: Self.utc, settings: HerMessagesTests.settings(), ledger: .init(),
                                     personName: "Jamie", busy: ["today 6:00 PM to 8:30 PM"],
                                     screen: HerMessagesTests.screen, draft: draft, within: 600)
        #expect(await asked.prompt?.contains("- today 6:00 PM to 8:30 PM") == true)
    }
}

actor PromptBox {
    private(set) var prompt: String?
    func set(_ p: String) { prompt = p }
}
