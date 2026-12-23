// The app review's tests for its findings 1 and 2 (docs/reviews/fable-app.md), taken as written from
// origin/claude/v15-fable-review-app AmikaCore/Tests/AmikaCoreTests/FableAppReviewTests.swift: they failed on the code
// before the fix and pass with it. Its other findings' tests stay on the reviewer's branch. Made-up words only.
import Foundation
import Testing
@testable import AmikaCore

private final class ReviewEvents: @unchecked Sendable {
    private let lock = NSLock()
    private var _all: [StreamEvent] = []
    func add(_ e: StreamEvent) { lock.lock(); _all.append(e); lock.unlock() }
    var all: [StreamEvent] { lock.lock(); defer { lock.unlock() }; return _all }
}

@Suite struct FableAppReviewTurnTests {
    // Finding 1. Ordinary talk that holds a word of MacNeed's list goes to the Mac though her mind is ready on the
    // iPhone; with no Mac (the goal's setup) the turn waits out the Bridge's timeouts and then gets a fixed line.
    @Test(arguments: [
        "My sister sent me a message and I cried",
        "I had a long meeting today and I feel drained",
        "The news about my uncle made me sad",
        "I could not turn off my thoughts last night",
    ])
    func ordinaryTalkStaysWithHerMind(words: String) {
        let need = MacNeed.of(words)
        let fresh = TurnAnswerer.decide(setting: .auto, need: need, herMindReady: true, liteAvailable: true, macAway: false,
                                        speed: BrainSpeed(), now: 0)
        #expect(fresh.choice.brain == .iPhone, "sent to a Mac that is not there: \(String(describing: need))")
        let away = TurnAnswerer.decide(setting: .auto, need: need, herMindReady: true, liteAvailable: true, macAway: true,
                                       speed: BrainSpeed(), now: 0)
        #expect(MacAway.answer(away.choice, macAway: true) == nil, "answered with the fixed Mac-away line")
    }

    // Finding 2 (crisis). On the iPhone's own turn the ML screen's verdict rides only on `done`. A turn that breaks
    // off after her first sentence (or is stopped) closes with the phrase backstop alone: no card for words only the
    // ML screen flagged.
    @Test func aBrokenTurnKeepsTheScreensVerdict() async throws {
        let words = "everyone would breathe easier if I just stopped showing up"  // made up; no backstop phrase
        try #require(!CrisisBackstop.matches(words))
        let events = ReviewEvents()
        let snapshots = AsyncThrowingStream<String, Error> { go in
            go.yield("I'm here with you. ")
            go.yield("I'm here with you. Tell me more ")
            go.finish(throwing: CancellationError())
        }
        let ending = await PhoneBrainTurn.run(snapshots: snapshots, voice: { _ in nil },
                                              care: { StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["phrase"]) },
                                              emit: { events.add($0) })
        #expect(ending == .failed(sentAnything: true))
        var relay = StreamRelay(id: "t1", sessionId: "s")
        relay.userText = words
        var closing: [TalkReplyChunk] = []
        for event in events.all { closing = relay.consume(event, now: 1) }
        // care-after: her words had no help line, so the flag itself ends the turn with the fixed line that has it
        closing += relay.streamBroke(now: 2)
        #expect(closing.last?.textIsFinal == true && closing.last?.care?.showsCard == true)
        #expect(relay.careReplaced && relay.text == CareReply.line && !relay.isRunning)
        #expect(relay.careNotice != nil, "the turn closed with no crisis card though the screen flagged his words")
    }
}
