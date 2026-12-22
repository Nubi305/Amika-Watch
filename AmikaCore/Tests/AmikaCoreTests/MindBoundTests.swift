import Foundation
import Testing
@testable import AmikaCore

/// crash-hunt stall step 2: her mind's reply has a bound. Fake engines that hang before a token, stall mid-reply, and
/// are slow but moving; only the first two are cut. Time is a fake clock moved by the bound's own ticks, in lock-step
/// with the engine: a tick moves the clock, then waits until every token due by then has reached the reader, so a busy
/// runner cannot make a moving engine look stalled (the real-time version failed under the full suite). R-024: no date.
@Suite("Her mind's reply bound")
struct MindBoundTests {
    /// The fake clock, the engine's tokens due by it, and what the reader got.
    final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var t = 0.0
        private var got = 0
        var now: Double { lock.withLock { t } }
        func advance(_ by: Double) { lock.withLock { t += by } }
        var received: Int { lock.withLock { got } }
        func receivedOne() { lock.withLock { got += 1 } }
    }

    /// A model whose token i is written at fake time i * gap; after its last token it ends, or (hangs) never answers.
    final class FakeEngine: BrainModel, @unchecked Sendable {
        let tokens: [String]
        let gap: Double
        let hangs: Bool
        let clock: Clock
        /// Review-62 SHOULD 4: written at this fake time whether or not the reply was cut (an engine that answers
        /// late, after its abort flag): it must never reach her turn.
        var late: (token: String, at: Double)?
        private let lock = NSLock()
        private var _stopped = false
        var stopped: Bool { lock.withLock { _stopped } }

        init(tokens: [String], gap: Double = 0, hangs: Bool, clock: Clock) {
            (self.tokens, self.gap, self.hangs, self.clock) = (tokens, gap, hangs, clock)
        }

        /// Tokens written by fake time `t`.
        func due(at t: Double) -> Int {
            gap == 0 ? tokens.count : min(tokens.count, Int((t / gap).rounded(.down)) + 1)
        }

        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { go in
                let task = Task {
                    for (i, token) in tokens.enumerated() {
                        while !Task.isCancelled, due(at: clock.now) <= i { try? await Task.sleep(nanoseconds: 1_000_000) }
                        if Task.isCancelled { return }
                        go.yield(token)
                    }
                    if let late {
                        // R-97200: bounded at 600 s; ignores the cut, as an engine past its abort flag does
                        for _ in 0..<600_000 where clock.now < late.at { try? await Task.sleep(nanoseconds: 1_000_000) }
                        go.yield(late.token)
                    }
                    if !hangs { go.finish(); return }
                    while !Task.isCancelled { try? await Task.sleep(nanoseconds: 1_000_000) }  // an engine that never answers
                }
                go.onTermination = { [weak self] reason in
                    if case .cancelled = reason { self?.lock.withLock { self?._stopped = true } }  // as BrainMindModel's backend.stop()
                    task.cancel()
                }
            }
        }
    }

    static let bound = MindBound(firstToken: 1, quiet: 1)

    /// Past this fake time the bound has failed to cut (every limit here is 1 s): the read ends, so a regression
    /// fails the test instead of hanging it (review-62 SHOULD 4).
    static let giveUp = 120.0
    struct NeverCut: Error {}

    /// Reads the bounded reply to its end: the tokens, the error it ended with, and the fake seconds it took.
    private func read(_ engine: FakeEngine) async -> (tokens: [String], error: Error?, seconds: Double) {
        let clock = engine.clock
        let model = BoundedBrainModel(engine, bound: Self.bound, now: { clock.now }, pause: { by in
            clock.advance(by)
            let due = engine.due(at: clock.now)
            // R-97200: a bounded poll for the tokens due, never a fixed wait (600 s at most)
            for _ in 0..<600_000 where clock.received < due { try? await Task.sleep(nanoseconds: 1_000_000) }
        })
        let reading = Task { () -> (tokens: [String], error: Error?) in
            var got: [String] = []
            do {
                for try await token in model.stream([BrainMessage(role: "user", content: "hi")]) { got.append(token); clock.receivedOne() }
                return (got, nil)
            } catch {
                return (got, error)
            }
        }
        let gaveUp = Task {
            // R-97200: bounded at 600 s of real time; ends the read once the fake clock is past any cut
            for _ in 0..<600_000 where clock.now < Self.giveUp && !Task.isCancelled { try? await Task.sleep(nanoseconds: 1_000_000) }
            if clock.now >= Self.giveUp { reading.cancel() }
        }
        let (tokens, error) = await reading.value
        gaveUp.cancel()
        return (tokens, clock.now >= Self.giveUp ? NeverCut() : error, clock.now)
    }

    /// The read's error, or nil when it had to be given up: at `past`, or after 600 s of real time (R-97200), so a guard
    /// taken out fails its row with a reason and never hangs the run.
    private func endedOrGivenUp(_ reading: Task<Error?, Never>, past: @escaping @Sendable () -> Bool) async -> Error? {
        let gaveUp = Task {
            for _ in 0..<600_000 where !past() && !Task.isCancelled { try? await Task.sleep(nanoseconds: 1_000_000) }
            if !Task.isCancelled { reading.cancel() }
        }
        let error = await reading.value
        gaveUp.cancel()
        return error
    }

    /// Polls for the engine's stop (R-97200: a bounded poll, never a fixed wait).
    private func stoppedWithin(_ engine: FakeEngine) async -> Bool {
        for _ in 0..<60_000 where !engine.stopped { try? await Task.sleep(nanoseconds: 10_000_000) }
        return engine.stopped
    }

    @Test func anEngineThatNeverAnswersIsCutAndStopped() async {
        let engine = FakeEngine(tokens: [], hangs: true, clock: Clock())
        let (tokens, error, seconds) = await read(engine)
        #expect(tokens.isEmpty)
        #expect(error as? MindStalled == MindStalled(kind: .noFirstToken, tokens: 0))
        #expect(seconds >= 1 && seconds < 2)
        #expect(await stoppedWithin(engine))
    }

    @Test func anEngineThatStallsMidReplyIsCutAfterWhatItSaid() async {
        let engine = FakeEngine(tokens: ["Hel", "lo", " there"], hangs: true, clock: Clock())
        let (tokens, error, _) = await read(engine)
        #expect(tokens == ["Hel", "lo", " there"])
        #expect(error as? MindStalled == MindStalled(kind: .stalled, tokens: 3))
        #expect(await stoppedWithin(engine))
    }

    @Test func aTokenWrittenAfterTheCutNeverReachesHerTurn() async {
        // "Hel" at 0, then quiet: the bound cuts at about 1 s; the engine writes "late" at 1.5 s anyway.
        let engine = FakeEngine(tokens: ["Hel"], hangs: true, clock: Clock())
        engine.late = ("late", 1.5)
        let (tokens, error, seconds) = await read(engine)
        #expect(tokens == ["Hel"])
        #expect(error as? MindStalled == MindStalled(kind: .stalled, tokens: 1))
        #expect(seconds < Self.giveUp)
        #expect(await stoppedWithin(engine))
    }

    @Test func aStallTestEndsWhenTheBoundFailsToCut() async {
        // The guard itself: a bound too long to cut within giveUp; the read ends with NeverCut, it does not hang.
        let clock = Clock()
        let engine = FakeEngine(tokens: [], hangs: true, clock: clock)
        let model = BoundedBrainModel(engine, bound: MindBound(firstToken: 10_000, quiet: 10_000), now: { clock.now }, pause: { by in
            clock.advance(max(by, 1))
            try? await Task.sleep(nanoseconds: 100_000)
        })
        let reading = Task { do { for try await _ in model.stream([]) {} ; return false } catch { return true } }
        for _ in 0..<600_000 where clock.now < Self.giveUp { try? await Task.sleep(nanoseconds: 1_000_000) }  // R-97200
        #expect(clock.now >= Self.giveUp)
        reading.cancel()
        _ = await reading.value  // ends once cancelled: the read's guard can always stop it
    }

    /// Lite and the phone brain have no BrainModel: the same bound on a bare stream ends one that never answers.
    @Test func aBareReplyThatNeverAnswersIsCut() async {
        let clock = Clock()
        let (silent, output) = AsyncThrowingStream<String, Error>.makeStream()
        let bounded = Self.bound.stream(silent, tick: 0.25, now: { clock.now }, pause: { by in
            clock.advance(by)
            await Task.yield()
        })
        let reading = Task { () -> Error? in
            do { for try await _ in bounded {} ; return nil } catch { return error }
        }
        let caught = await endedOrGivenUp(reading) { clock.now >= Self.giveUp }
        #expect(caught as? MindStalled == MindStalled(kind: .noFirstToken, tokens: 0), "the bound did not cut it")
        output.finish()
    }

    /// They leave the app mid-reply for longer than the limit: the clock ran, the model did not. The reply goes on.
    @Test func aReplyIsNotCutForTheTimeTheAppWasSuspended() async {
        let clock = Clock()
        let (reply, output) = AsyncThrowingStream<String, Error>.makeStream()
        let ticks = Clock()
        let bounded = Self.bound.stream(reply, tick: 0.25, now: { clock.now }, pause: { _ in
            ticks.advance(1)
            if ticks.now == 1 { clock.advance(40) } else { output.yield("back"); output.finish() }  // suspended, then resumed
            try? await Task.sleep(nanoseconds: 1_000_000)
        })
        var (got, caught): ([String], Error?) = ([], nil)
        do { for try await token in bounded { got.append(token) } } catch { caught = error }
        #expect(got == ["back"])
        #expect(caught == nil)
    }

    /// Every reply the app reads from Apple's model is bounded: an unbounded one that hung held the turn for good, and
    /// every later Send only queued. The wiring, pinned on Linux; Apple's model runs on a device only.
    @Test func everyReplyFromApplesModelIsBounded() throws {
        let app = PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaPhone")
        let files = try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        var reads = 0
        for case let url as URL in files where url.pathExtension == "swift" {
            let source = try String(contentsOf: url, encoding: .utf8)
            let asks = source.components(separatedBy: ".streamResponse(").count - 1
            guard asks > 0 else { continue }
            reads += asks
            #expect(source.components(separatedBy: "MindBound.apple.stream(").count - 1 == asks, "\(url.lastPathComponent)")
        }
        #expect(reads == 2)
    }

    @Test func aSlowEngineThatKeepsMovingIsNeverCut() async {
        // 40 tokens 0.5 s apart: 19.5 s in all, many times each limit, and never 1 s without a token.
        let words = (0..<40).map { "w\($0) " }
        let engine = FakeEngine(tokens: words, gap: 0.5, hangs: false, clock: Clock())
        let (tokens, error, seconds) = await read(engine)
        #expect(tokens == words)
        #expect(error == nil)
        #expect(seconds >= 19)
        #expect(!engine.stopped)
    }

    @Test func aModelErrorPassesThroughUncut() async {
        struct Broke: Error {}
        final class Failing: BrainModel {
            func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
                AsyncThrowingStream { $0.yield("a"); $0.finish(throwing: Broke()) }
            }
        }
        let model = BoundedBrainModel(Failing(), bound: Self.bound)
        var got: [String] = []
        var caught: Error?
        do { for try await t in model.stream([]) { got.append(t) } } catch { caught = error }
        #expect(got == ["a"])
        #expect(caught is Broke)
    }

    @Test func herSessionNamesTheCutInItsErrorEvent() {
        #expect(String(describing: type(of: MindStalled(kind: .stalled, tokens: 1))) == MindStalled.eventName)
    }
}

@Suite("After her mind's reply was cut")
struct MindCutTests {
    @Test func whatFollowsACut() {
        #expect(MindCut.next(sentAnything: true, macAway: true, rungAvailable: true) == .endWithPartLine)
        #expect(MindCut.next(sentAnything: false, macAway: false, rungAvailable: false) == .mac)
        #expect(MindCut.next(sentAnything: false, macAway: true, rungAvailable: true) == .nextRung)
        #expect(MindCut.next(sentAnything: false, macAway: true, rungAvailable: false) == .lineAlone)
    }

    @Test func herSessionsErrorEventTellsACutFromAFailure() {
        #expect(MindCut.wasCut([.begin(proactive: false), .error("model failed: MindStalled"), .end]))
        #expect(!MindCut.wasCut([.error("model failed: EmptyReply"), .end]))
        #expect(!MindCut.wasCut([.end]))
    }

    /// Her real session on a model that never answers: her turn ends (nothing left waiting behind a Stop), says
    /// nothing of its own, and its error event names the cut for the app.
    @Test func aCutReplyEndsHerTurnAndNamesTheCut() async throws {
        final class Hangs: BrainModel {
            func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
                AsyncThrowingStream { go in
                    let t = Task { while !Task.isCancelled { try? await Task.sleep(nanoseconds: 10_000_000) } }
                    go.onTermination = { _ in t.cancel() }
                }
            }
        }
        let persona = try BrainPersona(folder: BrainVectors.personaFolder)
        let model = BoundedBrainModel(Hangs(), bound: MindBound(firstToken: 0.5, quiet: 0.5))
        let session = BrainSession(persona: persona, memory: ReplayMemory(restored: []), model: model, maxTurns: 12) {
            BrainClock(year: 2026, month: 12, day: 3, hour: 8)
        }
        let got = await session.turn("Morning!", context: "[Context: time 08:00]")
        #expect(got.segments.isEmpty)
        #expect(got.kept == nil)
        #expect(MindCut.wasCut(got.events))
        #expect(got.events.last == .end)
    }

    @Test func theLinesSayWhatHappenedAndNeverBlameThePerson() {
        for line in [MindCut.leadLine, MindCut.aloneLine, MindCut.partLine] {
            #expect(line.contains("stuck"))
            #expect(!line.lowercased().contains("you did"))
        }
        #expect(MindCut.withLead("Hi!") == MindCut.leadLine + " Hi!")
    }
}

/// The app's use of the bound, read from its source (the app does not compile on Linux).
@Suite("Her mind's bound in the app")
struct MindBoundWiringTests {
    private func source(_ path: String) throws -> String {
        try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func herMindsModelIsBoundedUnderTheFitting() throws {
        let herMind = try source("AmikaPhone/Services/PhoneHerMind.swift")
        #expect(herMind.contains("let bounded = BoundedBrainModel(model, bound: MindBound.onDevice)"))
        #expect(herMind.contains("let fitting = BrainFittingModel(bounded, prefixCount: persona.prefixMessages)"))
    }

    @Test func herMindsThreadsAreCappedByTheDevicesCores() throws {
        let mind = try source("AmikaPhone/Services/PhoneMind.swift")
        #expect(mind.contains("cores: ProcessInfo.processInfo.activeProcessorCount)) {"))
    }

    @Test func theBoundOnDeviceIsTheMeasuredOne() {
        // 1.5x the slowest first token measured (122 s), 5x the slowest gap between tokens (5.9 s).
        #expect(MindBound.onDevice == MindBound(firstToken: 180, quiet: 30))
    }

    @Test func aCutTurnGetsTheHonestLineAndTheNextRung() throws {
        let model = try source("AmikaPhone/Models/PhoneModel.swift")
        // both of her mind's paths read the cut from her session's events
        #expect(model.components(separatedBy: "ending.cut = MindCut.wasCut($0.turn.events)").count == 3)
        let her = try PhoneHandsTurnBeginsWiringTests.body(of: "answerOnIPhone", in: model)
        let nothingSent = try #require(her.range(of: "guard relay.hasSentAnything else {"))
        let cut = try #require(her.range(of: "if herEnding.cut {"))
        let macTakes = try #require(her.range(of: "if !macAway { return false }  // the model refused"))
        #expect(nothingSent.upperBound < cut.lowerBound && cut.lowerBound < macTakes.lowerBound)  // before the Mac's failure step
        #expect(her.contains("MindCut.next(sentAnything: false, macAway: macAway, rungAvailable: !appleAnswers && lite.availability.isAvailable)"))
        #expect(her.contains("lead: MindCut.leadLine"))
        // review-62 SHOULD 5: the alone line is voiced like any Lite line; relayLite goes through onPhone, so the
        // crisis card still comes (R-022)
        #expect(her.contains("await relayLite(MindCut.aloneLine, id: id, sessionId: sessionId, userText: heard, original: nil, fromMind: true)"))
        #expect(!model.contains("onPhone(.lite(MindCut.aloneLine)"))
        let relayLite = try PhoneHandsTurnBeginsWiringTests.body(of: "relayLite", in: model)
        #expect(relayLite.contains("var reply = await onPhone(.lite(answer)"))
        #expect(relayLite.contains("LiteVoice.shared.speak(voiced)") && relayLite.contains("let voiced = reply.text"))  // the line shown is the line said
        // the part line ends the reply on both of her paths and on Apple's model's, not a Chat line of its own
        #expect(model.components(separatedBy: "MindCut.endingWithPartLine(").count == 4)
        #expect(model.components(separatedBy: "cut: { ending.cut }").count == 4)
        #expect(!model.contains("text: MindCut.partLine"))
        let lite = try PhoneHandsTurnBeginsWiringTests.body(of: "liteText", in: model)
        let caught = try #require(lite.range(of: "} catch LiteError.stalled {"))
        #expect(lite[caught.upperBound...].prefix(300).contains("await relayLite(MindCut.aloneLine"))
        let service = try source("AmikaPhone/Services/LiteAmika.swift")  // and only a cut is said to be one
        let cutHere = try #require(service.range(of: "} catch is MindStalled {"))
        #expect(service[cutHere.upperBound...].prefix(90).contains("throw LiteError.stalled"))
        #expect(service.components(separatedBy: "throw LiteError.stalled").count == 2)
        #expect(lite.contains("} catch LiteError.stalled {"))  // a cut Lite reply says so, never "the Mac is away"
        #expect(lite.contains("lead.flatMap { check == nil ? \"\\($0) \\(answer)\" : nil } ?? answer"))  // care-after: a care turn has no lead line
        #expect(lite.components(separatedBy: "if lead != nil { return await relayLite(MindCut.aloneLine, id: id, sessionId: sessionId, userText: text, original: original, fromMind: true) }").count == 3)
    }

    /// Snapshots as her session gives them: each the whole reply so far; then the end (`failure` nil) or a failure.
    private func snapshots(_ items: [String], failure: Error?) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { go in
            for item in items { go.yield(item) }
            if let failure { go.finish(throwing: failure) } else { go.finish() }
        }
    }

    private func collect(_ stream: AsyncThrowingStream<String, Error>) async -> (items: [String], error: Error?) {
        var items: [String] = []
        do { for try await item in stream { items.append(item) }; return (items, nil) } catch { return (items, error) }
    }

    @Test func aReplyCutPartwayEndsWithThePartLineAsHerLastWords() async {
        let cut = BrainTurnFailed(reason: "model failed: MindStalled")
        let (items, error) = await collect(MindCut.endingWithPartLine(snapshots(["I went", "I went to the park."], failure: cut), cut: { true }))
        #expect(error == nil)  // her reply ends, it does not break: voiced and sent as any reply of hers
        #expect(items == ["I went", "I went to the park.", "I went to the park. \(MindCut.partLine)"])
    }

    @Test func aCutBeforeAWordStillBreaksSoTheNextRungAnswers() async {
        let cut = BrainTurnFailed(reason: "model failed: MindStalled")
        let (items, error) = await collect(MindCut.endingWithPartLine(snapshots([], failure: cut), cut: { true }))
        #expect(items.isEmpty && error as? BrainTurnFailed == cut)
        let (blank, blankError) = await collect(MindCut.endingWithPartLine(snapshots(["  "], failure: cut), cut: { true }))
        #expect(blank == ["  "] && blankError != nil)
    }

    @Test func aFailureThatIsNotACutAndAWholeReplyPassThrough() async {
        let broke = BrainTurnFailed(reason: "model failed: decode")
        let (items, error) = await collect(MindCut.endingWithPartLine(snapshots(["Hi."], failure: broke), cut: { false }))
        #expect(items == ["Hi."] && error as? BrainTurnFailed == broke)
        let (whole, wholeError) = await collect(MindCut.endingWithPartLine(snapshots(["Hi.", "Hi. Lovely day."], failure: nil), cut: { true }))
        #expect(whole == ["Hi.", "Hi. Lovely day."] && wholeError == nil)
    }
}
