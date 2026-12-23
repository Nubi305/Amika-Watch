import Foundation
import Testing
@testable import AmikaCore

// The lead, D-27836: her fixed prefix read ahead of their first message (MindGovernor.prime, after loadAhead). What it
// must never do: load anything, run on a model that has already read something (it would take a conversation out of
// what her engine holds), run or go on in the background, or be moved to the CPU when they leave.
// Waits are bounded at 600 s and end on their event (R-97200).

/// An engine whose reply first "reads" for `readSeconds`, watching for a cancel every few milliseconds (as llama.cpp
/// reads a prompt between abort checks), then makes one token. It records what it was asked.
private final class ReadingEngine: MindEngine, @unchecked Sendable {
    enum Event: Equatable { case load(MindCompute), unload, read(MindCompute), cut(MindCompute), token(MindCompute) }
    private let lock = NSLock()
    private var _loaded: MindCompute?
    private var _events: [Event] = []
    private var cancelled = false
    let readSeconds: Double
    var onReading: (@Sendable () -> Void)?

    init(readSeconds: Double) { self.readSeconds = readSeconds }

    var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }
    var events: [Event] { lock.lock(); defer { lock.unlock() }; return _events }
    private func note(_ e: Event) { lock.lock(); _events.append(e); lock.unlock() }

    func load(compute: MindCompute, threads: Int) throws { lock.lock(); _loaded = compute; lock.unlock(); note(.load(compute)) }
    func unload() { lock.lock(); _loaded = nil; lock.unlock(); note(.unload) }
    func cancel() { lock.lock(); cancelled = true; lock.unlock() }
    func clearCancel() { lock.lock(); cancelled = false; lock.unlock() }

    func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        guard let on = loaded else { throw MindError.modelMissing("not loaded") }
        defer { lock.lock(); cancelled = false; lock.unlock() }
        note(.read(on))
        onReading?()
        let end = Date().addingTimeInterval(readSeconds)
        while Date() < end {
            lock.lock(); let stop = cancelled; lock.unlock()
            if stop { note(.cut(on)); return (MindCounts(promptTokens: 20), .stopped) }  // cut in the prompt: no token
            Thread.sleep(forTimeInterval: 0.004)
        }
        note(.token(on))
        return (MindCounts(promptTokens: 20, readTokens: 20, generatedTokens: 1), onToken("t ") ? .length : .stopped)
    }
}

private let primeRequest = MindRequest(messages: [MindMessage(role: "system", content: "She is kind."),
                                                  MindMessage(role: "user", content: "Hi")],
                                       prefixCount: 1, sampling: .greedy(maxTokens: 1))

@Suite("Her prefix read ahead of the first message", .serialized)
struct MindGovernorPrimeTests {
    private func replies(_ engine: RecordingMindEngine) -> Int {
        engine.calls.filter { if case .reply = $0 { return true } else { return false } }.count
    }

    @Test func afterALoadAheadItReadsOnceAndNeverAgain() throws {
        let engine = RecordingMindEngine()
        let governor = MindGovernor(engine: engine, policy: MindPolicy(threads: 4, cores: 4), appActive: true)
        #expect(try governor.loadAhead() == .gpu)
        let record = try #require(try governor.prime(primeRequest))
        #expect(record.generatedTokens == 1 && record.compute == .gpu)
        #expect(replies(engine) == 1 && governor.stats.primes == 1)
        #expect(try governor.prime(primeRequest) == nil)  // it has read: nothing again
        #expect(replies(engine) == 1 && governor.stats.primes == 1)
        // Their first message finds the model loaded and is not cut by anything the prime left.
        let (counts, stop) = try governor.reply(hello) { _ in true }
        #expect(stop == .end && counts.generatedTokens == 3)
        #expect(engine.calls.filter { if case .load = $0 { return true } else { return false } } == [.load(.gpu, 3)])
    }

    @Test func itNeverLoadsAndNeverRunsOnAModelThatHasReadSomething() throws {
        let engine = RecordingMindEngine()
        let governor = MindGovernor(engine: engine, appActive: true)
        #expect(try governor.prime(primeRequest) == nil)  // nothing loaded: it does not load
        #expect(engine.calls.isEmpty)
        _ = try governor.reply(hello) { _ in true }  // a Talk loads her model and reads
        #expect(replies(engine) == 1)
        #expect(try governor.prime(primeRequest) == nil)  // what her engine holds of that Talk stays
        #expect(replies(engine) == 1 && governor.stats.primes == 0)
        // Unused long enough it is unloaded; loaded ahead again, it has read nothing and may be primed.
        #expect(governor.memoryWarning())
        #expect(try governor.loadAhead() == .gpu)
        #expect(try governor.prime(primeRequest) != nil && governor.stats.primes == 1)
    }

    @Test func notWhileTheAppIsBehindAndNotOnAModelTheAppsStateDoesNotChooseNow() throws {
        let engine = RecordingMindEngine()
        let governor = MindGovernor(engine: engine, appActive: false)
        #expect(try governor.load(.gpu, threads: 2) == .cpu)  // the pocket's load, behind: the CPU
        #expect(try governor.prime(primeRequest) == nil)
        governor.appDidBecomeActive()  // in front the GPU is chosen: the CPU model is not the one a reply would use
        #expect(try governor.prime(primeRequest) == nil)
        #expect(replies(engine) == 0 && governor.stats.primes == 0)
    }

    @Test func leavingTheAppCutsItOnTheGPUAndItIsNotMovedToTheCPU() throws {
        let engine = ReadingEngine(readSeconds: 3)
        let governor = MindGovernor(engine: engine, policy: MindPolicy(resignWaitSeconds: 2), appActive: true)
        #expect(try governor.loadAhead() == .gpu)
        let reading = DispatchSemaphore(value: 0)
        engine.onReading = { reading.signal() }
        let done = DispatchSemaphore(value: 0)
        Thread.detachNewThread { _ = try? governor.prime(primeRequest); done.signal() }
        #expect(reading.wait(timeout: .now() + 600) == .success)
        #expect(timed { governor.appWillResignActive() } < 1.9)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(engine.events == [.load(.gpu), .read(.gpu), .cut(.gpu), .unload])  // no CPU load, no second read
        #expect(governor.stats.primes == 0 && governor.stats.retriedOnCPU == 0 && governor.loadedCompute == nil)
        // Back in front: loaded ahead again, it has read nothing and is read to its end this time.
        engine.onReading = nil
        governor.appDidBecomeActive()
        #expect(try governor.loadAhead() == .gpu)
        _ = try governor.prime(primeRequest)  // this stand-in keeps no record: the count says it was read
        #expect(governor.stats.primes == 1)
        #expect(engine.events == [.load(.gpu), .read(.gpu), .cut(.gpu), .unload, .load(.gpu), .read(.gpu), .token(.gpu)])
    }

    @Test func onTheCPUTooItEndsAsTheyLeaveAndMayBeAskedAgain() throws {
        let engine = ReadingEngine(readSeconds: 3)
        let governor = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false, cores: 3), appActive: true)
        #expect(try governor.loadAhead() == .cpu)
        let reading = DispatchSemaphore(value: 0)
        let first = PrimeOnce()
        engine.onReading = { if first.take() { reading.signal() } }
        let done = DispatchSemaphore(value: 0)
        Thread.detachNewThread { _ = try? governor.prime(primeRequest); done.signal() }
        #expect(reading.wait(timeout: .now() + 600) == .success)
        governor.appWillResignActive()
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(engine.events == [.load(.cpu), .read(.cpu), .cut(.cpu)])  // the CPU model stays, as after a reply
        #expect(governor.stats.primes == 0 && governor.loadedCompute == .cpu)
        // Cut before its end, her engine holds nothing of it: in front again it is asked once more and read whole.
        governor.appDidBecomeActive()
        #expect(try governor.loadAhead() == .cpu)  // still loaded: nothing loaded again
        let againDone = DispatchSemaphore(value: 0)
        Thread.detachNewThread { _ = try? governor.prime(primeRequest); againDone.signal() }
        #expect(againDone.wait(timeout: .now() + 600) == .success)
        #expect(engine.events == [.load(.cpu), .read(.cpu), .cut(.cpu), .read(.cpu), .token(.cpu)])
        #expect(governor.stats.primes == 1)
    }

    @Test func aReplyThatComesDuringItWaitsAndIsWhole() throws {
        let engine = ReadingEngine(readSeconds: 1)
        let governor = MindGovernor(engine: engine, appActive: true)
        #expect(try governor.loadAhead() == .gpu)
        let reading = DispatchSemaphore(value: 0)
        let first = PrimeOnce()
        engine.onReading = { if first.take() { reading.signal() } }
        let primed = DispatchSemaphore(value: 0)
        Thread.detachNewThread { _ = try? governor.prime(primeRequest); primed.signal() }
        #expect(reading.wait(timeout: .now() + 600) == .success)
        let (done, box) = replyInBackground(governor)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(primed.wait(timeout: .now() + 600) == .success)
        // The prime read to its end, then the reply read: one after the other, the reply not cut.
        #expect(engine.events == [.load(.gpu), .read(.gpu), .token(.gpu), .read(.gpu), .token(.gpu)])
        #expect(box.result?.1 == .length && box.result?.0.generatedTokens == 1)
        #expect(governor.stats.primes == 1 && !governor.stuck)
    }

    @Test func deleteAllDuringItCutsItAndForgets() throws {
        let engine = ReadingEngine(readSeconds: 3)
        let governor = MindGovernor(engine: engine, appActive: true)
        #expect(try governor.loadAhead() == .gpu)
        let reading = DispatchSemaphore(value: 0)
        engine.onReading = { reading.signal() }
        let done = DispatchSemaphore(value: 0)
        Thread.detachNewThread { _ = try? governor.prime(primeRequest); done.signal() }
        #expect(reading.wait(timeout: .now() + 600) == .success)
        let files = PrimeCounter()
        #expect(timed { governor.forget(files: { files.add() }) } < 1.0)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(engine.events == [.load(.gpu), .read(.gpu), .cut(.gpu)])
        #expect(files.count == 2 && governor.stats.primes == 0)
    }

    /// Her real character's files (the test folder's persona): the prime's prefix is her prompt's prefix, message for
    /// message, or the state it saves would be of no use to her first real turn.
    @Test func thePrimesPrefixIsHerPromptsOwnAndHoldsNothingOfThePerson() throws {
        let persona = try BrainPersona(folder: BrainVectors.personaFolder)
        let prime = persona.primeRequest()
        #expect(prime.prefixCount == persona.prefixMessages && prime.messages.count == persona.prefixMessages + 1)
        #expect(prime.sampling.maxTokens == 1 && prime.sampling.temperature == 0)
        #expect(prime.messages.last == MindMessage(role: "user", content: BrainPersona.primeWords))
        let store = try BrainMemoryStoreTests.store()
        let session = BrainSession(persona: persona, memory: MemoryStoreBrainMemory(store: store), model: QuietModel(),
                                   maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        let real = session.messages(history: [("Earlier words.", "[casual_smile]\"Earlier reply.\"")], text: "Are you there?",
                                    context: "It is evening.")
        let realPrefix = real.prefix(persona.prefixMessages).map { MindMessage(role: $0.role, content: $0.content) }
        #expect(prime.prefix == realPrefix)
        #expect(!prime.messages.contains { $0.content.contains("Are you there?") || $0.content.contains("Earlier") })
    }
}

@Suite("Her prefix read ahead: the phone's wiring")
struct MindPrimeWiringTests {
    /// The app's files are not built on Linux: what they must say is read from their source.
    @Test func thePhonePrimesAfterTheLoadAheadWithHerOwnPrefix() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func read(_ path: String) throws -> String { try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }
        let pocket = try read("AmikaPhone/Services/PhonePocket.swift")
        let from = try #require(pocket.range(of: "func readyAhead() async {"))
        let body = String(pocket[from.upperBound...].prefix(1_500))
        var at = body.startIndex
        // The plan and Low Power Mode decide first; her prefix is read only after her model is in.
        for piece in ["MindAhead.wanted(plan: plan", "let prime = PhoneHerMind.shared.primeRequest", "governor.loadAhead()",
                      "if let prime { _ = try? governor.prime(prime) }"] {
            let found = try #require(body.range(of: piece, range: at..<body.endIndex), "missing or out of order: \(piece)")
            at = found.upperBound
        }
        let mind = try read("AmikaPhone/Services/PhoneHerMind.swift")
        #expect(mind.contains("primeRequest = persona.primeRequest()"))  // made with her character, and again when it changes
    }
}

/// A model nobody asks: the test reads the session's prompt only.
private final class QuietModel: BrainModel, @unchecked Sendable {
    func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> { AsyncThrowingStream { $0.finish() } }
}

private final class PrimeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var taken = false
    func take() -> Bool { lock.lock(); defer { lock.unlock() }; if taken { return false }; taken = true; return true }
}

private final class PrimeCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var n = 0
    func add() { lock.lock(); n += 1; lock.unlock() }
    var count: Int { lock.lock(); defer { lock.unlock() }; return n }
}
