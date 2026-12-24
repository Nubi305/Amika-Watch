import Foundation
import Testing
@testable import AmikaCore

/// A stand-in for llama.cpp that records every call and what it ran on, and can hold a reply open until cancelled
/// (the way a GPU reply is in flight when the app resigns active).
final class RecordingMindEngine: MindEngine, @unchecked Sendable {
    enum Call: Equatable {
        case load(MindCompute, Int), unload, cancel, reply(MindCompute)
        /// One token generated, and on what (the GPU work the test watches for).
        case token(MindCompute)
    }

    private let lock = NSLock()
    private var _calls: [Call] = []
    private var _loaded: MindCompute?
    private var cancelled = false
    /// Tokens a reply makes. With `holdOnGPU`, a GPU reply keeps working (saying nothing yet, like a long prompt
    /// read) until cancelled.
    var tokens = 3
    var holdOnGPU = false
    /// The next reply throws, as llama.cpp's decode failing would.
    var failNext = false
    /// Called once the reply is running (to let a test resign mid-reply).
    var onReplyStarted: (@Sendable () -> Void)?

    var calls: [Call] { lock.lock(); defer { lock.unlock() }; return _calls }
    private var _lastTurn: MindTurnRecord?
    /// What the last reply made and on what, as MindLlamaEngine's record says it (made-up times).
    var lastTurn: MindTurnRecord? { lock.lock(); defer { lock.unlock() }; return _lastTurn }
    var residentBytes: Int64? { loaded == nil ? nil : 2_900_000_000 }
    var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }

    private func record(_ c: Call) { lock.lock(); _calls.append(c); lock.unlock() }

    /// speed-root: the threads it computes on (from its load, or set since), each count it was set to in place, and
    /// the count each reply ran on. `canSetThreads` false: an engine that keeps its load's count.
    private var _threads = 0, _threadSets: [Int] = [], _replyThreads: [Int] = []
    var canSetThreads = true
    var threadSets: [Int] { lock.lock(); defer { lock.unlock() }; return _threadSets }
    var replyThreads: [Int] { lock.lock(); defer { lock.unlock() }; return _replyThreads }

    func setThreads(_ threads: Int) -> Bool {
        guard canSetThreads else { return false }
        lock.lock(); _threads = threads; _threadSets.append(threads); lock.unlock()
        return true
    }

    func load(compute: MindCompute, threads: Int) throws {
        record(.load(compute, threads))
        lock.lock(); _loaded = compute; _threads = threads; lock.unlock()
    }

    func unload() {
        record(.unload)
        lock.lock(); _loaded = nil; lock.unlock()
    }

    func cancel() {
        record(.cancel)
        lock.lock(); cancelled = true; lock.unlock()
    }

    /// Like llama.cpp's abort flag: a cancel no reply took stays set (and cuts the next reply) until cleared.
    func clearCancel() { lock.lock(); cancelled = false; lock.unlock() }

    func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        lock.lock(); _lastTurn = nil; lock.unlock()
        guard let on = loaded else { throw MindError.modelMissing("not loaded") }
        if failNext { failNext = false; throw MindError.decodeFailed(-1) }
        let result = try run(request, on: on, onToken: onToken)
        let turn = MindTurnRecord(prefixCount: request.prefixCount, prefixUse: request.prefixCount > 0 ? .restored : .none,
                                  promptTokens: 20, cachedTokens: 0, readTokens: 20, generatedTokens: result.0.generatedTokens,
                                  keepMs: 0, restoreMs: 0, prefillMs: 1, llamaPrefillMs: 1, firstTokenMs: 2,
                                  decodeTokensPerSecond: 10, compute: on, metal: on == .gpu, kvBytes: 1_000, sideSequence: false,
                                  stop: result.1)
        lock.lock(); _lastTurn = turn; lock.unlock()
        return result
    }

    private func run(_ request: MindRequest, on: MindCompute, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        record(.reply(on))
        lock.lock(); _replyThreads.append(_threads); lock.unlock()
        onReplyStarted?()
        var made = 0
        defer { lock.lock(); cancelled = false; lock.unlock() }
        let hold = holdOnGPU && on == .gpu
        while hold || made < tokens {
            lock.lock(); let stop = cancelled; lock.unlock()
            if stop { return (MindCounts(generatedTokens: made), .stopped) }
            record(.token(on))
            made += 1
            if hold { Thread.sleep(forTimeInterval: 0.002); continue }
            if !onToken("t\(made) ") { return (MindCounts(generatedTokens: made), .stopped) }
        }
        return (MindCounts(generatedTokens: made), .end)
    }
}

final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var now = Date(timeIntervalSince1970: 1_000_000)
    func read() -> Date { lock.lock(); defer { lock.unlock() }; return now }
    func advance(_ seconds: Double) { lock.lock(); now = now.addingTimeInterval(seconds); lock.unlock() }
}

@Suite("Her mind's governor: GPU in front, CPU behind, no Metal after resign-active")
struct MindGovernorTests {
    let request = MindRequest(messages: [MindMessage(role: "user", content: "hi")], prefixCount: 0, sampling: .greedy())

    @Test func phonePocketsCallsLoadLeaveTheGPUAndSayWhatTheyHold() throws {
        let engine = RecordingMindEngine()
        let mind = MindGovernor(engine: engine)
        #expect(mind.availableCompute == [.gpu, .cpu])
        #expect(MindGovernor(engine: RecordingMindEngine(), policy: MindPolicy(gpuAvailable: false)).availableCompute == [.cpu])
        #expect(mind.residentBytes == nil && mind.loadedCompute == nil)
        #expect(try mind.load(.gpu, threads: 3) == .gpu)
        #expect(mind.loadedCompute == .gpu && mind.residentBytes == 2_900_000_000)
        #expect(try mind.load(.gpu, threads: 3) == .gpu)  // already loaded: nothing again
        #expect(engine.calls == [.load(.gpu, 3)])
        mind.leaveGPU()
        #expect(mind.loadedCompute == nil)
        // In the background the GPU is not hers: asked for it, she loads on the CPU.
        #expect(try mind.load(.gpu, threads: 2) == .cpu)
        #expect(engine.calls == [.load(.gpu, 3), .unload, .load(.cpu, 2)])
        mind.appDidBecomeActive()
        mind.setThermal(.serious)
        #expect(try mind.load(.gpu, threads: 2) == .cpu)  // hot: still the CPU
    }

    @Test func itPassesOnTheEnginesRecordOfEachReply() throws {
        let engine = RecordingMindEngine()
        let mind = MindGovernor(engine: engine)
        #expect(mind.lastTurn == nil)
        let talk = MindRequest(messages: [MindMessage(role: "system", content: "s"), MindMessage(role: "user", content: "hi")],
                               prefixCount: 1, sampling: .greedy())
        _ = try mind.reply(talk) { _ in true }
        var first = try #require(mind.lastTurn)
        #expect(first.loadMs != nil && engine.lastTurn?.loadMs == nil)  // this reply waited for the GPU load
        first.loadMs = nil
        #expect(first == engine.lastTurn && first.isTalk && first.prefixUse == .restored)
        #expect(first.compute == .gpu && first.metal == true && first.generatedTokens == 3 && first.stop == .end)
        mind.appWillResignActive()
        _ = try mind.reply(request) { _ in true }  // the learn call, in the background: the CPU
        let learn = try #require(mind.lastTurn)
        #expect(learn.loadMs != nil)  // the switch to the CPU
        _ = try mind.reply(request) { _ in true }
        #expect(mind.lastTurn?.loadMs == nil)  // already loaded
        #expect(!learn.isTalk && learn.prefixUse == MindPrefixUse.none && learn.compute == .cpu && learn.metal == false)
        engine.failNext = true
        #expect(throws: MindError.decodeFailed(-1)) { try mind.reply(request) { _ in true } }
        #expect(mind.lastTurn == nil)  // a reply that threw leaves no record, never the one before it
    }

    @Test func aRecordSurvivesJSON() throws {
        let turn = MindTurnRecord(prefixCount: 5, prefixUse: .reused, promptTokens: 1_902, cachedTokens: 1_790, readTokens: 112,
                                  generatedTokens: 40, keepMs: 0.2, restoreMs: 0, prefillMs: 7_900, llamaPrefillMs: 7_850,
                                  firstTokenMs: 8_100, decodeTokensPerSecond: 3.4, compute: .cpu, metal: false,
                                  kvBytes: 387_973_120, sideSequence: false, stop: .end, loadMs: 2_400)
        let back = try JSONDecoder().decode(MindTurnRecord.self, from: JSONEncoder().encode(turn))
        #expect(back == turn && back.isTalk)
    }

    @Test func policyUsesTheGPUOnlyWhenActiveAvailableAndCool() {
        let p = MindPolicy()
        #expect(p.compute(appActive: true, thermal: .nominal) == .gpu)
        #expect(p.compute(appActive: true, thermal: .fair) == .gpu)
        #expect(p.compute(appActive: false, thermal: .nominal) == .cpu)
        #expect(p.compute(appActive: true, thermal: .serious) == .cpu)
        #expect(p.compute(appActive: true, thermal: .critical) == .cpu)
        // The simulator: no GPU for llama.cpp (F-phone-03).
        #expect(MindPolicy(gpuAvailable: false).compute(appActive: true, thermal: .nominal) == .cpu)
        #expect(p.threads(thermal: .nominal) == 4 && p.threads(thermal: .serious) == 2)
    }

    /// Crash-hunt stall step 1: on a 3-core runner her 4 threads kept the app's main thread from running for up to
    /// 38 s at a time. Her threads leave one core to the screen.
    @Test func herThreadsLeaveOneCoreToTheScreen() {
        #expect(MindPolicy(cores: 3).threads(thermal: .nominal) == 2)
        #expect(MindPolicy(cores: 3).threads(thermal: .serious) == 2)
        #expect(MindPolicy(cores: 2).threads(thermal: .serious) == 1)
        #expect(MindPolicy(cores: 6).threads(thermal: .nominal) == 4)  // an iPhone 17 Pro Max: 4 of 6, as before
        #expect(MindPolicy(cores: 1).threads(thermal: .nominal) == 1)  // never none
        #expect(MindPolicy(cores: 0).threads(thermal: .nominal) == 1)
    }

    @Test func foregroundReplyLoadsTheGPUOnce() throws {
        let engine = RecordingMindEngine()
        let mind = MindGovernor(engine: engine)
        var said = ""
        let (counts, stop) = try mind.reply(request) { said += $0; return true }
        _ = try mind.reply(request) { _ in true }
        #expect(stop == .end && counts.generatedTokens == 3 && said == "t1 t2 t3 ")
        #expect(engine.calls.filter { if case .load = $0 { return true } else { return false } } == [.load(.gpu, 4)])
    }

    @Test func backgroundReplyRunsOnTheCPU() throws {
        let engine = RecordingMindEngine()
        let mind = MindGovernor(engine: engine, appActive: false)
        _ = try mind.reply(request) { _ in true }
        #expect(engine.calls.first == .load(.cpu, 4))
        #expect(!engine.calls.contains(.reply(.gpu)) && !engine.calls.contains(.token(.gpu)))
    }

    @Test func resignActiveFreesAnIdleGPUModelBeforeReturning() throws {
        let engine = RecordingMindEngine()
        let mind = MindGovernor(engine: engine)
        _ = try mind.reply(request) { _ in true }
        #expect(engine.loaded == .gpu)
        mind.appWillResignActive()
        #expect(engine.loaded == nil)
        #expect(engine.calls.last == .unload)
        // The next Talk (a Watch Talk, phone locked) runs on the CPU.
        let mark = engine.calls.count
        _ = try mind.reply(request) { _ in true }
        let after = Array(engine.calls[mark...])
        #expect(after.first == .load(.cpu, 4))
        #expect(!after.contains { $0 == .reply(.gpu) || $0 == .token(.gpu) || $0 == .load(.gpu, 4) })
    }

    @Test func resignActiveCutsAGPUReplyAndNoGPUWorkFollows() throws {
        let engine = RecordingMindEngine()
        engine.holdOnGPU = true
        let mind = MindGovernor(engine: engine)
        let started = DispatchSemaphore(value: 0)
        engine.onReplyStarted = { started.signal() }
        let done = DispatchSemaphore(value: 0)
        let box = ResultBox()
        Thread.detachNewThread {
            do {
                let r = try mind.reply(request) { _ in true }
                box.set(r.1, nil)
            } catch { box.set(nil, error) }
            done.signal()
        }
        #expect(started.wait(timeout: .now() + 600) == .success)
        Thread.sleep(forTimeInterval: 0.02)  // a few GPU tokens in flight
        mind.appWillResignActive()
        // When resign-active returns, the GPU model is gone, and from here on nothing runs on the GPU.
        let mark = engine.calls.count
        #expect(engine.loaded != .gpu)
        #expect(engine.calls.contains(.cancel))
        #expect(done.wait(timeout: .now() + 600) == .success)
        let after = Array(engine.calls[mark...])
        #expect(!after.contains { $0 == .token(.gpu) || $0 == .reply(.gpu) || $0 == .load(.gpu, 4) })
        // Nothing had been said yet, so the same Talk ran again on the CPU and finished there. Counted from the
        // cancel, not from `mark`: the reply thread can load the CPU before this thread reads `mark` (F-build-73).
        let all = engine.calls
        let sinceCut = all[(all.lastIndex(of: .cancel) ?? 0)...]
        #expect(sinceCut.contains(.load(.cpu, 4)) && sinceCut.contains(.reply(.cpu)))
        #expect(mind.stats.cutByResign == 1 && mind.stats.retriedOnCPU == 1 && mind.stats.resignTimeouts == 0)
        #expect(box.error == nil && box.stop == .end)
    }

    @Test func becomingActiveAgainUsesTheGPUFromTheNextReply() throws {
        let engine = RecordingMindEngine()
        let mind = MindGovernor(engine: engine, appActive: false)
        _ = try mind.reply(request) { _ in true }
        mind.appDidBecomeActive()
        #expect(mind.nextCompute == .gpu)
        _ = try mind.reply(request) { _ in true }
        #expect(engine.calls.contains(.unload) && engine.calls.contains(.load(.gpu, 4)))
    }

    @Test func hotPhoneUsesTheCPUWithFewerThreads() throws {
        let engine = RecordingMindEngine()
        let mind = MindGovernor(engine: engine)
        mind.setThermal(.serious)
        _ = try mind.reply(request) { _ in true }
        #expect(engine.calls.first == .load(.cpu, 2))
    }

    @Test func idleUnloadAfterThePolicysTime() throws {
        let engine = RecordingMindEngine()
        let clock = TestClock()
        let mind = MindGovernor(engine: engine, policy: MindPolicy(idleUnloadSeconds: 300), clock: { clock.read() })
        _ = try mind.reply(request) { _ in true }
        clock.advance(299)
        #expect(!mind.unloadIfIdle() && engine.loaded == .gpu)
        clock.advance(1)
        #expect(mind.unloadIfIdle() && engine.loaded == nil)
        #expect(mind.stats.idleUnloads == 1)
        #expect(!mind.unloadIfIdle())  // nothing loaded
    }

    @Test func memoryWarningUnloadsWhenIdle() throws {
        let engine = RecordingMindEngine()
        let mind = MindGovernor(engine: engine)
        #expect(!mind.memoryWarning())
        _ = try mind.reply(request) { _ in true }
        #expect(mind.memoryWarning() && engine.loaded == nil)
    }

    @Test func stopWithNoReplyDoesNotCutTheNextOne() throws {
        let engine = RecordingMindEngine()
        let mind = MindGovernor(engine: engine)
        mind.stop()
        #expect(!engine.calls.contains(.cancel))
        let (_, stop) = try mind.reply(request) { _ in true }
        #expect(stop == .end)
    }
}

final class ResultBox: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var stop: MindStop?
    private(set) var error: Error?
    func set(_ stop: MindStop?, _ error: Error?) { lock.lock(); self.stop = stop; self.error = error; lock.unlock() }
}

/// mind-up's memory guard at the governor (review-63 MUST 2): every load of the model file asks it, after what the
/// governor had loaded is gone; a refusal never reaches the engine and is thrown to the reply.
@Suite struct MindGovernorLoadCheckTests {
    final class Reading: @unchecked Sendable {
        private let lock = NSLock()
        private var _bytes: UInt64
        private var _seenLoaded: [MindCompute?] = []
        init(_ bytes: UInt64) { _bytes = bytes }
        var bytes: UInt64 { get { lock.lock(); defer { lock.unlock() }; return _bytes } set { lock.lock(); _bytes = newValue; lock.unlock() } }
        func saw(_ loaded: MindCompute?) { lock.lock(); _seenLoaded.append(loaded); lock.unlock() }
        var seenLoaded: [MindCompute?] { lock.lock(); defer { lock.unlock() }; return _seenLoaded }
    }

    static let g12 = "93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b"

    func governor(_ engine: RecordingMindEngine, _ reading: Reading, gpu: Bool = false,
                  clock: @escaping @Sendable () -> Date = { Date() }) -> MindGovernor {
        MindGovernor(engine: engine, policy: MindPolicy(idleUnloadSeconds: 300, gpuAvailable: gpu), clock: clock) { [engine] in
            reading.saw(engine.loaded)
            guard case let .stayOnCurrent(needed, available) = MindLoadGuard.verdict(sha256: Self.g12, availableBytes: reading.bytes) else { return nil }
            return MindLoadShort(needed: needed, available: available)
        }
    }

    func ask(_ g: MindGovernor) throws {
        _ = try g.reply(MindRequest(messages: [MindMessage(role: "user", content: "Made-up hello")], prefixCount: 0,
                                    sampling: .her(seed: 1))) { _ in true }
    }

    @Test func aShortReadingRefusesTheFirstLoadAndTheEngineNeverLoads() {
        let engine = RecordingMindEngine()
        let g = governor(engine, Reading(5_000_000_000))
        #expect(throws: MindLoadShort(needed: 7_816_986_624, available: 5_000_000_000)) { try ask(g) }
        #expect(!engine.calls.contains { if case .load = $0 { true } else { false } })
        #expect(g.stats.refusedLoads == 1 && g.stats.loads.isEmpty)
    }

    @Test func theReloadAfterAnIdleUnloadIsGuardedToo() throws {
        let engine = RecordingMindEngine()
        let reading = Reading(9_000_000_000)
        let now = Clockwork()
        let g = governor(engine, reading, clock: { now.date })
        try ask(g)
        #expect(g.stats.loads.count == 1)
        now.advance(301)
        #expect(g.unloadIfIdle())
        reading.bytes = 4_000_000_000
        #expect(throws: MindLoadShort.self) { try ask(g) }
        #expect(g.stats.loads.count == 1 && g.stats.refusedLoads == 1)
    }

    @Test func theReadingIsTakenWithTheOldModelAlreadyUnloaded() throws {
        let engine = RecordingMindEngine()
        let reading = Reading(9_000_000_000)
        let g = governor(engine, reading, gpu: true)
        try ask(g)  // loads on the GPU
        #expect(try g.load(.cpu, threads: 2) == .cpu)  // a reload: the GPU model goes, then the reading, then the load
        #expect(reading.seenLoaded.count == 2)
        #expect(reading.seenLoaded.allSatisfy { $0 == nil }, "never read while a model of hers sat in memory")
        #expect(g.release() && engine.loaded == nil)
    }
}

final class Clockwork: @unchecked Sendable {
    private let lock = NSLock()
    private var _date = Date(timeIntervalSince1970: 1_800_000_000)
    var date: Date { lock.lock(); defer { lock.unlock() }; return _date }
    func advance(_ s: TimeInterval) { lock.lock(); _date += s; lock.unlock() }
}
