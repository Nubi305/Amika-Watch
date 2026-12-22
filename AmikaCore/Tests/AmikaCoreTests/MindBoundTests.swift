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

    /// Reads the bounded reply to its end: the tokens, the error it ended with, and the fake seconds it took.
    private func read(_ engine: FakeEngine) async -> (tokens: [String], error: Error?, seconds: Double) {
        let clock = engine.clock
        let model = BoundedBrainModel(engine, bound: Self.bound, now: { clock.now }, pause: { by in
            clock.advance(by)
            let due = engine.due(at: clock.now)
            // R-97200: a bounded poll for the tokens due, never a fixed wait (600 s at most)
            for _ in 0..<600_000 where clock.received < due { try? await Task.sleep(nanoseconds: 1_000_000) }
        })
        var got: [String] = []
        do {
            for try await token in model.stream([BrainMessage(role: "user", content: "hi")]) { got.append(token); clock.receivedOne() }
            return (got, nil, clock.now)
        } catch {
            return (got, error, clock.now)
        }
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
        #expect(her.contains("MindCut.next(sentAnything: false, macAway: macAway, rungAvailable: lite.availability.isAvailable)"))
        #expect(her.contains("lead: MindCut.leadLine"))
        #expect(her.contains("onPhone(.lite(MindCut.aloneLine)"))  // onPhone: the crisis card still comes (R-022)
        #expect(her.contains("if herEnding.cut, !relay.careReplaced { chat.append(ChatLine(fromAmika: true, text: MindCut.partLine"))
        let lite = try PhoneHandsTurnBeginsWiringTests.body(of: "liteText", in: model)
        #expect(lite.contains("lead.flatMap { check == nil ? \"\\($0) \\(answer)\" : nil } ?? answer"))
        #expect(lite.components(separatedBy: "if lead != nil { return relay(await onPhone(.lite(MindCut.aloneLine)").count == 3)
    }
}
