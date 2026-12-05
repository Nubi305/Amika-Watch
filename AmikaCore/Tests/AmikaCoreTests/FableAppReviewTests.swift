// Review docs/reviews/fable-app.md (brief docs/briefs/fable-review-app.md): each test here FAILS on purpose. It shows
// one finding of the review in the logic AmikaCore holds; the fix is the builder's, then the test passes.
// Made-up words only.
import Foundation
import Testing
@testable import AmikaCore

/// A model load that takes a while (a cold 2.5 GB GGUF takes seconds on a phone).
private final class SlowLoadEngine: MindEngine, @unchecked Sendable {
    private let lock = NSLock()
    private var _loaded: MindCompute?
    let loadSeconds: Double
    var onLoadStarted: (@Sendable () -> Void)?
    init(loadSeconds: Double) { self.loadSeconds = loadSeconds }
    var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }
    func load(compute: MindCompute, threads: Int) throws {
        onLoadStarted?()
        Thread.sleep(forTimeInterval: loadSeconds)
        lock.lock(); _loaded = compute; lock.unlock()
    }
    func unload() { lock.lock(); _loaded = nil; lock.unlock() }
    func cancel() {}
    func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        _ = onToken("hi")
        return (MindCounts(generatedTokens: 1), .stopped)
    }
}

private final class Events: @unchecked Sendable {
    private let lock = NSLock()
    private var _all: [StreamEvent] = []
    func add(_ e: StreamEvent) { lock.lock(); _all.append(e); lock.unlock() }
    var all: [StreamEvent] { lock.lock(); defer { lock.unlock() }; return _all }
}

@Suite struct FableAppReviewTests {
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

    // Finding 5. MindGovernor holds its lock for the whole model load: stop(), resign-active, the thermal and
    // memory-warning calls (all made on the main thread by PhoneMind) wait for the load to end.
    @Test func mainThreadCallsDoNotWaitForALoad() async throws {
        let engine = SlowLoadEngine(loadSeconds: 1.5)
        let governor = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: true), appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { started.signal() }
        Thread.detachNewThread {
            _ = try? governor.reply(MindRequest(messages: [MindMessage(role: "user", content: "hello")], prefixCount: 0,
                                                sampling: MindSampling()), onToken: { _ in true })
        }
        started.wait()
        let before = Date()
        governor.stop()
        governor.setThermal(.fair)
        let waited = Date().timeIntervalSince(before)
        #expect(waited < 0.3, "the main thread waited \(waited) s behind the model load")
    }

    // Finding 7. PocketWake ends the background task as "idle" 25 s after the last chunk of his question, though the
    // answer may still be on its way within its own budgets (a cold load alone may take PocketReload.loadBudget).
    @Test func aTurnStillBeingAnsweredKeepsItsBackgroundTask() {
        var wake = PocketWake()
        _ = wake.activity(turn: "t1", at: 0)
        var ended: [PocketWake.Action] = []
        // His question is in; her mind loads cold (up to 20 s), reads the prompt, her first sentence gets its voice (6 s).
        for second in 1...Int(PocketReload.loadBudget + 6 + 2) { ended += wake.tick(at: Double(second), remaining: 600) }
        #expect(ended.isEmpty, "the task was given back while the turn was still being answered: \(ended)")
        #expect(wake.isHolding)
    }

    // Finding 2 (crisis). On the iPhone's own turn the ML screen's verdict rides only on `done`. A turn that breaks
    // off after her first sentence (or is stopped) closes with the phrase backstop alone: no card for words only the
    // ML screen flagged.
    @Test func aBrokenTurnKeepsTheScreensVerdict() async throws {
        let words = "everyone would breathe easier if I just stopped showing up"  // made up; no backstop phrase
        try #require(!CrisisBackstop.matches(words))
        let events = Events()
        let snapshots = AsyncThrowingStream<String, Error> { go in
            go.yield("I'm here with you. ")
            go.yield("I'm here with you. Tell me more ")
            go.finish(throwing: CancellationError())
        }
        let ending = await PhoneBrainTurn.run(snapshots: snapshots, voice: { _ in nil },
                                              care: { StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["user"]) },
                                              emit: { events.add($0) })
        #expect(ending == .failed(sentAnything: true))
        var relay = StreamRelay(id: "t1", sessionId: "s")
        relay.userText = words
        for event in events.all { _ = relay.consume(event, now: 1) }
        let closing = relay.streamBroke(now: 2)
        #expect(!closing.isEmpty)
        #expect(relay.careNotice != nil, "the turn closed with no crisis card though the screen flagged his words")
    }
}
