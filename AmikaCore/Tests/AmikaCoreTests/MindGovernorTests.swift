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
    /// Called once the reply is running (to let a test resign mid-reply).
    var onReplyStarted: (@Sendable () -> Void)?

    var calls: [Call] { lock.lock(); defer { lock.unlock() }; return _calls }
    var residentBytes: Int64? { loaded == nil ? nil : 2_900_000_000 }
    var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }

    private func record(_ c: Call) { lock.lock(); _calls.append(c); lock.unlock() }

    func load(compute: MindCompute, threads: Int) throws {
        record(.load(compute, threads))
        lock.lock(); _loaded = compute; lock.unlock()
    }

    func unload() {
        record(.unload)
        lock.lock(); _loaded = nil; lock.unlock()
    }

    func cancel() {
        record(.cancel)
        lock.lock(); cancelled = true; lock.unlock()
    }

    func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        guard let on = loaded else { throw MindError.modelMissing("not loaded") }
        record(.reply(on))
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
        #expect(started.wait(timeout: .now() + 5) == .success)
        Thread.sleep(forTimeInterval: 0.02)  // a few GPU tokens in flight
        mind.appWillResignActive()
        // When resign-active returns, the GPU model is gone, and from here on nothing runs on the GPU.
        let mark = engine.calls.count
        #expect(engine.loaded != .gpu)
        #expect(engine.calls.contains(.cancel))
        #expect(done.wait(timeout: .now() + 5) == .success)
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
