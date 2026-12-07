import Foundation
import Testing
@testable import AmikaCore

// MindGovernor while a model load runs (fable-review-app finding 5) and around a late Stop (phone-turn round 6).
// The fake load takes 1.5 s, as a cold GGUF load may on a phone; nothing the main thread calls may wait for it.
// "Does not wait" is a bound of 1 s against a load or reply that holds 3 s or more: far from both on a busy runner
// (50 ms was scheduler noise on GitHub's 3-core macOS runner under the whole suite, Compile run 47685645695).

/// A model load that takes `loadSeconds` (cut early by cancelLoad), and replies of `tokens` tokens. Cancel works as
/// llama.cpp's abort flag does: a cancel no reply took stays set until clearCancel.
class SlowLoadMindEngine: MindEngine, @unchecked Sendable {
    enum Event: Equatable { case loaded(MindCompute), loadCancelled(MindCompute), unloaded(MindCompute?), reply(MindCompute) }
    private let lock = NSLock()
    private var _loaded: MindCompute?
    private var _events: [(Event, Date)] = []
    private var cancelled = false
    private var loadCancel = false
    let loadSeconds: Double
    var tokens = 3
    var onLoadStarted: (@Sendable (MindCompute) -> Void)?
    var onReplyStarted: (@Sendable () -> Void)?
    /// Each token waits this long (a reply long enough for another thread to queue behind it).
    var tokenSeconds = 0.0

    init(loadSeconds: Double) { self.loadSeconds = loadSeconds }

    var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }
    var residentBytes: Int64? { loaded == nil ? nil : 1_000 }
    var events: [Event] { lock.lock(); defer { lock.unlock() }; return _events.map(\.0) }
    func at(_ event: Event) -> Date? { lock.lock(); defer { lock.unlock() }; return _events.first { $0.0 == event }?.1 }
    private func note(_ e: Event) { lock.lock(); _events.append((e, Date())); lock.unlock() }

    func load(compute: MindCompute, threads: Int) throws {
        lock.lock(); loadCancel = false; lock.unlock()
        onLoadStarted?(compute)
        let end = Date().addingTimeInterval(loadSeconds)
        while Date() < end {
            lock.lock(); let stop = loadCancel; lock.unlock()
            if stop { note(.loadCancelled(compute)); throw MindError.loadFailed("cancelled") }
            Thread.sleep(forTimeInterval: 0.005)
        }
        lock.lock(); _loaded = compute; lock.unlock()
        note(.loaded(compute))
    }

    func unload() {
        let was = loaded
        lock.lock(); _loaded = nil; lock.unlock()
        note(.unloaded(was))
    }

    func cancel() { lock.lock(); cancelled = true; lock.unlock() }
    func cancelLoad() { lock.lock(); loadCancel = true; lock.unlock() }  // overridden by a load that cannot be cut
    func clearCancel() { lock.lock(); cancelled = false; lock.unlock() }

    func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        guard let on = loaded else { throw MindError.modelMissing("not loaded") }
        note(.reply(on))
        onReplyStarted?()
        defer { lock.lock(); cancelled = false; lock.unlock() }  // as MindLlamaEngine's reply: its own cancel ends with it
        var made = 0
        while made < tokens {
            lock.lock(); let stop = cancelled; lock.unlock()
            if stop { return (MindCounts(generatedTokens: made), .stopped) }
            if tokenSeconds > 0 { Thread.sleep(forTimeInterval: tokenSeconds) }
            made += 1
            if !onToken("t\(made) ") { return (MindCounts(generatedTokens: made), .stopped) }
        }
        return (MindCounts(generatedTokens: made), .end)
    }
}

let hello = MindRequest(messages: [MindMessage(role: "user", content: "hello")], prefixCount: 0, sampling: .greedy())

/// Starts a reply on its own thread; `done` is signalled with its result when it returns.
func replyInBackground(_ governor: MindGovernor, _ request: MindRequest = hello,
                               keepGoing: @escaping @Sendable () -> Bool = { true }) -> (DispatchSemaphore, LoadReplyBox) {
    let done = DispatchSemaphore(value: 0)
    let box = LoadReplyBox()
    Thread.detachNewThread {
        do { box.set(.success(try governor.reply(request) { _ in keepGoing() })) } catch { box.set(.failure(error)) }
        done.signal()
    }
    return (done, box)
}

final class LoadReplyBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Result<(MindCounts, MindStop), Error>?
    func set(_ v: Result<(MindCounts, MindStop), Error>) { lock.lock(); value = v; lock.unlock() }
    var result: (MindCounts, MindStop)? { lock.lock(); defer { lock.unlock() }; return try? value?.get() }
}

func timed(_ f: () -> Void) -> Double {
    let start = Date()
    f()
    return Date().timeIntervalSince(start)
}

@Suite("Her mind's governor while a model loads, and a late Stop", .serialized)
struct MindGovernorLoadTests {
    @Test func noMainThreadCallWaitsForALoad() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 3)
        let governor = MindGovernor(engine: engine, policy: MindPolicy(idleUnloadSeconds: 0), appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (done, _) = replyInBackground(governor)
        started.wait()
        // The reviewer's case (FableAppReviewTests, finding 5): stop() and the thermal state behind a 3 s load.
        #expect(timed { governor.stop(); governor.setThermal(.fair) } < 1.0)
        #expect(timed { _ = governor.memoryWarning() } < 1.0)
        #expect(timed { _ = governor.unloadIfIdle() } < 1.0)
        #expect(timed { _ = governor.loadedCompute; _ = governor.residentBytes; _ = governor.stats } < 1.0)
        #expect(timed { governor.appDidBecomeActive() } < 1.0)
        #expect(timed { governor.appWillResignActive() } < 1.0)
        #expect(done.wait(timeout: .now() + 600) == .success)
    }

    @Test func resignActiveDuringAGPULoadLeavesNoGPUModelAndTheReplyRunsOnTheCPU() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 3)
        let policy = MindPolicy(resignWaitSeconds: 2)
        let governor = MindGovernor(engine: engine, policy: policy, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (done, box) = replyInBackground(governor)
        started.wait()
        let resignAt = Date()
        #expect(timed { governor.appWillResignActive() } < 1.0)
        #expect(done.wait(timeout: .now() + 600) == .success)
        // The GPU load was cancelled (this fake honours cancelLoad), then the CPU loaded; the reply ran on the CPU.
        #expect(engine.events == [.loadCancelled(.gpu), .loaded(.cpu), .reply(.cpu)])
        #expect(box.result?.1 == .end && box.result?.0.generatedTokens == 3)
        #expect(governor.loadedCompute == .cpu && governor.lastTurn == nil)  // this fake keeps no record
        let cancelledAt = try #require(engine.at(.loadCancelled(.gpu)))
        #expect(cancelledAt.timeIntervalSince(resignAt) < policy.resignWaitSeconds)
    }

    @Test func aGPULoadThatLandsAfterResignActiveIsUnloadedWithinTheWait() throws {
        // An engine that cannot cut its load: the GPU model lands after resign-active, and goes at once.
        final class Stubborn: SlowLoadMindEngine, @unchecked Sendable { override func cancelLoad() {} }
        let engine = Stubborn(loadSeconds: 3)
        let policy = MindPolicy(resignWaitSeconds: 4)
        let governor = MindGovernor(engine: engine, policy: policy, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (done, box) = replyInBackground(governor)
        started.wait()
        let resignAt = Date()
        #expect(timed { governor.appWillResignActive() } < 1.0)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(engine.events == [.loaded(.gpu), .unloaded(.gpu), .loaded(.cpu), .reply(.cpu)])  // no GPU reply
        let gone = try #require(engine.at(.unloaded(.gpu)))
        #expect(gone.timeIntervalSince(resignAt) < policy.resignWaitSeconds)
        #expect(box.result?.1 == .end)
    }

    @Test func gettingHotDuringAGPULoadSwitchesToTheCPUWhenItLands() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 0.3)
        let governor = MindGovernor(engine: engine, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (done, box) = replyInBackground(governor)
        started.wait()
        governor.setThermal(.serious)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(engine.events == [.loaded(.gpu), .unloaded(.gpu), .loaded(.cpu), .reply(.cpu)])
        #expect(box.result?.1 == .end)
    }

    @Test func aStopDuringTheLoadEndsThatReplyOnlyAndTheModelStays() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 0.3)
        let governor = MindGovernor(engine: engine, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (done, box) = replyInBackground(governor)
        started.wait()
        governor.stop()
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(box.result?.1 == .stopped && box.result?.0.generatedTokens == 0)
        #expect(engine.events == [.loaded(.gpu)])  // the engine never ran it; the model it loaded stays for the next
        let (counts, stop) = try governor.reply(hello) { _ in true }
        #expect(stop == .end && counts.generatedTokens == 3)  // the Stop did not carry over
        #expect(governor.stats.loads == [.gpu])
    }

    @Test func aStopThatLandsAfterTheReplyEndedDoesNotCutTheNext() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 0)
        let governor = MindGovernor(engine: engine, appActive: true)
        // The race, driven: engine.reply has returned and cleared its own cancel; the reply has not left yet.
        governor.afterEngineReply = { [governor] in governor.stop() }
        let (first, firstStop) = try governor.reply(hello) { _ in true }
        #expect(firstStop == .end && first.generatedTokens == 3)
        governor.afterEngineReply = nil
        let (next, nextStop) = try governor.reply(hello) { _ in true }
        #expect(nextStop == .end && next.generatedTokens == 3, "the late Stop cut the next reply")
    }

    @Test func herLearnCallCutWhileItWaitsLeavesHerTalkWhole() throws {
        // On the phone her learn call is cut by its own keepGoing (BrainLearner.turnStarted), never by stop():
        // cut while it waits behind her Talk, it stops nothing of hers.
        let engine = SlowLoadMindEngine(loadSeconds: 0)
        engine.tokens = 20
        engine.tokenSeconds = 0.01
        let governor = MindGovernor(engine: engine, appActive: true)
        let talkStarted = DispatchSemaphore(value: 0)
        engine.onReplyStarted = { talkStarted.signal() }
        let talk = MindRequest(messages: [MindMessage(role: "system", content: "s"), MindMessage(role: "user", content: "hi")],
                               prefixCount: 1, sampling: .greedy())
        let (talkDone, talkBox) = replyInBackground(governor, talk)
        talkStarted.wait()
        engine.onReplyStarted = nil
        let cut = LearnStop()
        let learnDone = DispatchSemaphore(value: 0)
        let learnBox = LearnBox()
        Thread.detachNewThread {
            learnBox.set(try? MindGovernorLearnMind(governor).learn(prompt: "made-up", maxTokens: 20) { !cut.isSet })
            learnDone.signal()
        }
        Thread.sleep(forTimeInterval: 0.03)
        cut.set()  // the learn call is cut while it still waits for the engine
        #expect(talkDone.wait(timeout: .now() + 600) == .success)
        #expect(talkBox.result?.1 == .end && talkBox.result?.0.generatedTokens == 20)
        #expect(learnDone.wait(timeout: .now() + 600) == .success)
        #expect((learnBox.reply?.generatedTokens ?? 99) <= 1)  // it stops at its first token once it runs
    }
}

/// Holds one lock for the whole of load and reply, and takes it for `loaded` and `residentBytes`, as
/// MindLlamaEngine does (fable-review-core): a status read through the engine during a reply would wait for it.
final class LockFaithfulMindEngine: MindEngine, @unchecked Sendable {
    private let lock = NSLock()
    private let flag = NSLock()
    private var _loaded: MindCompute?
    private var cancelled = false
    let replySeconds: Double
    /// Seconds after the first token that do not poll the cancel (a state-file read or save llama.cpp can't cut).
    let deafSeconds: Double
    var onReplyStarted: (@Sendable () -> Void)?
    var onFirstToken: (@Sendable () -> Void)?
    init(replySeconds: Double, deafSeconds: Double = 0) { self.replySeconds = replySeconds; self.deafSeconds = deafSeconds }

    var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }
    var residentBytes: Int64? { lock.lock(); defer { lock.unlock() }; return _loaded == nil ? nil : 2_000 }
    func load(compute: MindCompute, threads: Int) throws { lock.lock(); _loaded = compute; lock.unlock() }
    func unload() { lock.lock(); _loaded = nil; lock.unlock() }
    func cancel() { flag.lock(); cancelled = true; flag.unlock() }  // takes no engine lock, as MindLlamaEngine's
    func clearCancel() { flag.lock(); cancelled = false; flag.unlock() }
    /// Delete All's forget: counted, and whether it came while a reply held the engine (it must not).
    private(set) var forgets = 0
    private(set) var forgetsDuringAReply = 0
    private(set) var heldPrompt = false
    func forget() {
        guard lock.try() else { flag.lock(); forgetsDuringAReply += 1; flag.unlock(); return }
        forgets += 1
        heldPrompt = false
        lock.unlock()
    }

    func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        lock.lock(); defer { lock.unlock() }
        heldPrompt = true
        defer { clearCancel() }
        onReplyStarted?()
        let end = Date().addingTimeInterval(replySeconds)
        var made = 0
        while Date() < end {
            flag.lock(); let stop = cancelled; flag.unlock()
            if stop { return (MindCounts(generatedTokens: made), .stopped) }
            Thread.sleep(forTimeInterval: 0.002)
            made += 1
            _ = onToken("t ")
            if made == 1 {
                onFirstToken?()
                if deafSeconds > 0 { Thread.sleep(forTimeInterval: deafSeconds) }
            }
        }
        return (MindCounts(generatedTokens: made), .end)
    }
}

@Suite("Her mind's governor: status reads during a reply", .serialized)
struct MindGovernorStatusTests {
    @Test func statusStopAndResignNeverWaitForARunningReply() throws {
        let engine = LockFaithfulMindEngine(replySeconds: 3)
        let governor = MindGovernor(engine: engine, policy: MindPolicy(resignWaitSeconds: 2), appActive: true)
        _ = try governor.load(.gpu, threads: 2)
        let started = DispatchSemaphore(value: 0)
        engine.onReplyStarted = { started.signal() }
        let (done, box) = replyInBackground(governor)
        started.wait()
        // PocketTurn.conditions on a new Talk reads these during her GPU reply.
        var status: (MindCompute?, Int64?) = (nil, nil)
        #expect(timed { status = (governor.loadedCompute, governor.residentBytes) } < 1.0)
        #expect(status.0 == .gpu && status.1 == 2_000)
        #expect(timed { _ = governor.nextCompute; _ = governor.stats } < 1.0)
        // Resign-active cuts the GPU reply; the reply stops at its next step, and the GPU model goes.
        #expect(timed { governor.appWillResignActive() } < 1.0)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(box.result?.1 == .stopped || box.result?.1 == .end)
        #expect(governor.loadedCompute != .gpu && engine.loaded != .gpu)
    }

    // Review B-2 (fable-review-core's testResignWaitIsNotBoundedAndLeavesGPUModelLoaded): resign-active is bounded by
    // resignWaitSeconds even when the engine is in work that does not poll the cancel, and the GPU model is freed
    // once that reply is out, though resign-active had already returned.
    @Test func resignIsBoundedByItsWaitAndTheGPUModelGoesWhenTheReplyLeaves() throws {
        let engine = LockFaithfulMindEngine(replySeconds: 3, deafSeconds: 1.5)
        let governor = MindGovernor(engine: engine, policy: MindPolicy(resignWaitSeconds: 0.2), appActive: true)
        _ = try governor.load(.gpu, threads: 2)
        let spoke = DispatchSemaphore(value: 0)
        engine.onFirstToken = { spoke.signal() }
        let (done, box) = replyInBackground(governor)
        spoke.wait()
        Thread.sleep(forTimeInterval: 0.05)
        let took = timed { governor.appWillResignActive() }
        // It waited its 0.2 s and not for the engine, which is deaf for 1.45 s more. The upper bound is far from both:
        // on GitHub's 3-core macOS runner under the whole suite the 0.2 s wait measured over 0.25 s (Compile run
        // 47685645695), and resignTimeouts below says the same thing without a clock.
        #expect(took >= 0.15 && took < 1.0)
        #expect(governor.stats.resignTimeouts == 1)  // the engine was still in uncuttable work
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(box.result?.1 == .stopped)
        #expect(governor.loadedCompute == nil && engine.loaded == nil)  // freed as the reply left
        #expect(governor.nextCompute == .cpu)
    }

    // Review P-2: Delete All leaves nothing of her last prompt in the engine, and her state files go, even when a
    // reply is running (it is stopped, and the engine forgets once it is out).
    @Test func deleteAllDuringAReplyStopsItAndTheEngineForgetsOnceItIsOut() throws {
        let engine = LockFaithfulMindEngine(replySeconds: 3)
        let governor = MindGovernor(engine: engine, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onReplyStarted = { started.signal() }
        let deletes = Counter()
        let (done, box) = replyInBackground(governor)
        started.wait()
        #expect(timed { governor.forget(files: { deletes.add() }) } < 1.0)
        #expect(deletes.value == 1)  // the files went at once
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(box.result?.1 == .stopped)
        #expect(engine.forgets == 1 && engine.forgetsDuringAReply == 0 && !engine.heldPrompt)
        #expect(deletes.value == 2)  // and again once the reply was out
        // With no reply running, it forgets at once; the next reply runs as usual.
        _ = try governor.reply(hello) { _ in true }
        #expect(engine.heldPrompt)
        governor.forget(files: { deletes.add() })
        #expect(engine.forgets == 2 && !engine.heldPrompt && deletes.value == 3)
        let next = try governor.reply(hello) { _ in true }
        #expect(next.1 == .end)
    }

    // phone-turn's ask: the learn call's cut is stop(ticket), which reaches its own reply only.
    @Test func aTicketsStopCutsItsOwnReplyWhereverItIs() throws {
        let engine = LockFaithfulMindEngine(replySeconds: 3)
        let governor = MindGovernor(engine: engine, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onReplyStarted = { started.signal() }
        // Her Talk is in the engine; the learn call waits behind it, and is cut there.
        let (talkDone, talkBox) = replyInBackground(governor)
        started.wait()
        let learn = governor.ticket()
        let learnBox = LoadReplyBox()
        let learnDone = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            learnBox.set(Result { try governor.reply(hello, ticket: learn) { _ in true } })
            learnDone.signal()
        }
        Thread.sleep(forTimeInterval: 0.05)
        #expect(timed { governor.stop(learn) } < 1.0)
        // wait-lint: timing. A stopped queued ticket must leave at once, not when her 3 s Talk ends: a 600 s bound could not tell.
        #expect(learnDone.wait(timeout: .now() + 1.0) == .success)  // it left the queue at once
        #expect(learnBox.result?.1 == .stopped && learnBox.result?.0.generatedTokens == 0)
        #expect(talkDone.wait(timeout: .now() + 600) == .success)
        #expect(talkBox.result?.1 == .end)  // her Talk ran whole
        // In the engine: stop(ticket) cuts it there.
        let inside = governor.ticket()
        let insideBox = LoadReplyBox()
        let insideDone = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            insideBox.set(Result { try governor.reply(hello, ticket: inside) { _ in true } })
            insideDone.signal()
        }
        started.wait()
        governor.stop(inside)
        // wait-lint: timing. stop(ticket) must cut the reply in the engine within a token, not let it run its 3 s.
        #expect(insideDone.wait(timeout: .now() + 1.0) == .success)
        #expect(insideBox.result?.1 == .stopped)
        // After its reply ended, its stop reaches nothing: the next reply runs whole.
        engine.onReplyStarted = { governor.stop(inside); governor.stop(learn) }
        let next = try governor.reply(hello) { _ in true }
        #expect(next.1 == .end)
    }

    @Test func stopDuringAReplyReturnsAtOnce() throws {
        let engine = LockFaithfulMindEngine(replySeconds: 3)
        let governor = MindGovernor(engine: engine, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onReplyStarted = { started.signal() }
        let (done, box) = replyInBackground(governor)
        started.wait()
        #expect(timed { governor.stop(); _ = governor.loadedCompute } < 1.0)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(box.result?.1 == .stopped)
    }
}

final class LearnBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: BrainLearnReply?
    func set(_ v: BrainLearnReply?) { lock.lock(); value = v; lock.unlock() }
    var reply: BrainLearnReply? { lock.lock(); defer { lock.unlock() }; return value }
}

final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var n = 0
    func add() { lock.lock(); n += 1; lock.unlock() }
    var value: Int { lock.lock(); defer { lock.unlock() }; return n }
}
