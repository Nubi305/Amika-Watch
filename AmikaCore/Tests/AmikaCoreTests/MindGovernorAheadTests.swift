import Foundation
import Testing
@testable import AmikaCore

// The lead, D-27832: her model loaded as the app comes to the front (MindGovernor.loadAhead), so the first message
// does not begin with the load. What it must never do: load anything in the background, load the CPU in place of a
// GPU load the person cut by leaving, hold a reply back longer than the load itself, leave a Stop set for the next
// reply, or keep a model iOS has just asked the app to give up.
// Waits are bounded at 600 s and end on their event (R-97200); "at once" is under 1 s against loads of 3 s.

/// A clock a test moves by hand.
private final class AheadClock: @unchecked Sendable {
    private let lock = NSLock()
    private var t = Date(timeIntervalSince1970: 1_000_000)
    var now: Date { lock.lock(); defer { lock.unlock() }; return t }
    func advance(_ seconds: TimeInterval) { lock.lock(); t = t.addingTimeInterval(seconds); lock.unlock() }
}

private final class AheadBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: MindCompute??
    func set(_ v: MindCompute?) { lock.lock(); value = .some(v); lock.unlock() }
    /// nil: not returned yet; .some(nil): it returned nil.
    var result: MindCompute?? { lock.lock(); defer { lock.unlock() }; return value }
}

/// Starts a load ahead on its own thread; `done` is signalled when it returns.
private func loadAheadInBackground(_ governor: MindGovernor) -> (DispatchSemaphore, AheadBox) {
    let done = DispatchSemaphore(value: 0)
    let box = AheadBox()
    Thread.detachNewThread {
        box.set((try? governor.loadAhead()) ?? nil)
        done.signal()
    }
    return (done, box)
}

@Suite("Her model loaded ahead of the first message", .serialized)
struct MindGovernorAheadTests {
    @Test func itLoadsWhatAReplyWouldChooseAndTheReplyLoadsNothing() throws {
        let engine = RecordingMindEngine()
        // 4 cores: her threads leave one to the screen, as a reply's do (MindPolicy.threads).
        let governor = MindGovernor(engine: engine, policy: MindPolicy(threads: 4, cores: 4), appActive: true)
        #expect(try governor.loadAhead() == .gpu)
        #expect(engine.calls == [.load(.gpu, 3)])
        #expect(governor.loadedCompute == .gpu && governor.stats.loadsAhead == 1)
        #expect(try governor.loadAhead() == .gpu)  // already there: nothing again
        let (_, stop) = try governor.reply(hello) { _ in true }
        #expect(stop == .end)
        #expect(engine.calls.filter { if case .load = $0 { return true } else { return false } } == [.load(.gpu, 3)])
        #expect(governor.stats.loads == [.gpu] && governor.stats.loadsAhead == 1)
    }

    @Test func onTheSimulatorAndOnAHotPhoneItIsTheCPUAsAReplysWouldBe() throws {
        let noGPU = RecordingMindEngine()
        let simulator = MindGovernor(engine: noGPU, policy: MindPolicy(threads: 4, gpuAvailable: false, cores: 3), appActive: true)
        #expect(try simulator.loadAhead() == .cpu)
        #expect(noGPU.calls == [.load(.cpu, 2)])
        let hotEngine = RecordingMindEngine()
        let hot = MindGovernor(engine: hotEngine, policy: MindPolicy(threads: 4, hotThreads: 2, cores: 8), appActive: true)
        hot.setThermal(.serious)
        #expect(try hot.loadAhead() == .cpu)
        #expect(hotEngine.calls == [.load(.cpu, 2)])
    }

    @Test func nothingIsLoadedAheadWhileTheAppIsNotInFront() throws {
        let engine = RecordingMindEngine()
        let governor = MindGovernor(engine: engine, appActive: false)
        #expect(try governor.loadAhead() == nil)
        #expect(engine.calls.isEmpty && governor.loadedCompute == nil && governor.stats.loadsAhead == 0)
        governor.appDidBecomeActive()
        governor.appWillResignActive()
        #expect(try governor.loadAhead() == nil)
        #expect(engine.calls.isEmpty)
    }

    @Test func leavingTheAppDuringItLeavesNothingLoadedWhereThePocketsLoadGoesOnOnTheCPU() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 3)
        let governor = MindGovernor(engine: engine, policy: MindPolicy(resignWaitSeconds: 2), appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (done, box) = loadAheadInBackground(governor)
        #expect(started.wait(timeout: .now() + 600) == .success)
        #expect(timed { governor.appWillResignActive() } < 1.0)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(engine.events == [.loadCancelled(.gpu)])  // cut, and not made again on the CPU
        #expect(governor.loadedCompute == nil && governor.stats.loadsAhead == 0)
        #expect(box.result == .some(nil))
        // The contrast: the pocket's load is for a turn that is coming, so it goes on on the CPU.
        let pocketEngine = SlowLoadMindEngine(loadSeconds: 3)
        let pocket = MindGovernor(engine: pocketEngine, policy: MindPolicy(resignWaitSeconds: 2), appActive: true)
        let pocketStarted = DispatchSemaphore(value: 0)
        let first = AheadOnce()
        pocketEngine.onLoadStarted = { _ in if first.take() { pocketStarted.signal() } }
        let pocketDone = DispatchSemaphore(value: 0)
        Thread.detachNewThread { _ = try? pocket.load(.gpu, threads: 2); pocketDone.signal() }
        #expect(pocketStarted.wait(timeout: .now() + 600) == .success)
        pocket.appWillResignActive()
        #expect(pocketDone.wait(timeout: .now() + 600) == .success)
        #expect(pocketEngine.events == [.loadCancelled(.gpu), .loaded(.cpu)])
    }

    @Test func aReplyThatComesDuringItWaitsForItAndFindsHerModelLoaded() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 1)
        let governor = MindGovernor(engine: engine, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (aheadDone, aheadBox) = loadAheadInBackground(governor)
        #expect(started.wait(timeout: .now() + 600) == .success)
        let (done, box) = replyInBackground(governor)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(aheadDone.wait(timeout: .now() + 600) == .success)
        #expect(engine.events == [.loaded(.gpu), .reply(.gpu)])  // one load, hers to use
        #expect(box.result?.1 == .end && box.result?.0.generatedTokens == 3)
        #expect(aheadBox.result == .some(.gpu))
    }

    @Test func aReplyInProgressIsNotWaitedFor() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 0.05)
        engine.tokens = 10
        engine.tokenSeconds = 0.3  // a reply of 3 s
        let governor = MindGovernor(engine: engine, appActive: true)
        let replying = DispatchSemaphore(value: 0)
        engine.onReplyStarted = { replying.signal() }
        let (done, box) = replyInBackground(governor)
        #expect(replying.wait(timeout: .now() + 600) == .success)
        var got: MindCompute?? = nil
        #expect(timed { got = .some((try? governor.loadAhead()) ?? nil) } < 1.0)
        #expect(got == .some(nil))  // that reply has what it needs
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(box.result?.1 == .end && box.result?.0.generatedTokens == 10)
        #expect(engine.events == [.loaded(.gpu), .reply(.gpu)])
    }

    @Test func aStopDuringItStopsNothingAndLeavesNothingSetForTheNextReply() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 1)
        let clock = AheadClock()
        let governor = MindGovernor(engine: engine, appActive: true, clock: { clock.now })
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (done, box) = loadAheadInBackground(governor)
        #expect(started.wait(timeout: .now() + 600) == .success)
        governor.stop()
        clock.advance(MindGovernor.stuckAfter + 50)
        // Her turns go to Lite while `stuck` (PhoneModel's breaker): a load ahead is no reply told to stop.
        #expect(!governor.stuck)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(box.result == .some(.gpu) && engine.events == [.loaded(.gpu)])
        let (counts, stop) = try governor.reply(hello) { _ in true }
        #expect(stop == .end && counts.generatedTokens == 3)  // the Stop cut nothing of the next reply
        #expect(!governor.stuck)
    }

    @Test func aMemoryWarningDuringItFreesWhatLands() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 1)
        let governor = MindGovernor(engine: engine, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (done, box) = loadAheadInBackground(governor)
        #expect(started.wait(timeout: .now() + 600) == .success)
        var freed = true
        #expect(timed { freed = governor.memoryWarning() } < 1.0)
        #expect(!freed)  // nothing is loaded yet: it is what lands that goes
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(engine.events == [.loaded(.gpu), .unloaded(.gpu)])
        #expect(governor.loadedCompute == nil && box.result == .some(nil))
        // The next reply loads it for itself, as before there was a load ahead.
        let (_, stop) = try governor.reply(hello) { _ in true }
        #expect(stop == .end && governor.loadedCompute == .gpu)
    }

    @Test func unusedItIsUnloadedAsAfterATalkAndAMemoryWarningFreesItAtOnce() throws {
        let clock = AheadClock()
        let engine = RecordingMindEngine()
        let governor = MindGovernor(engine: engine, policy: MindPolicy(idleUnloadSeconds: 300), appActive: true, clock: { clock.now })
        clock.advance(1_000)  // long since anything of hers ran: the load ahead is what counts as her last use
        #expect(try governor.loadAhead() == .gpu)
        clock.advance(299)
        #expect(!governor.unloadIfIdle())
        clock.advance(2)
        #expect(governor.unloadIfIdle() && governor.loadedCompute == nil)
        #expect(try governor.loadAhead() == .gpu)
        #expect(governor.memoryWarning() && governor.loadedCompute == nil)
    }

    @Test func deleteAllDuringItForgetsWhenItEnds() throws {
        let engine = SlowLoadMindEngine(loadSeconds: 1)
        let governor = MindGovernor(engine: engine, appActive: true)
        let started = DispatchSemaphore(value: 0)
        engine.onLoadStarted = { _ in started.signal() }
        let (done, _) = loadAheadInBackground(governor)
        #expect(started.wait(timeout: .now() + 600) == .success)
        let files = AheadCounter()
        #expect(timed { governor.forget(files: { files.add() }) } < 1.0)
        #expect(done.wait(timeout: .now() + 600) == .success)
        #expect(files.count == 2)  // at once, and again when the load ended (MindGovernor.forget)
        let (_, stop) = try governor.reply(hello) { _ in true }
        #expect(stop == .end)  // Delete All's stop was for the load: the next reply is whole
    }

    /// Made-up plans.
    @Test func onlyWhereThePlanAnswersWithHerModelAndNeverInLowPowerMode() {
        func plan(_ engine: PocketEngine) -> PocketPlan { PocketPlan(engine: engine, threads: 2, reload: true, why: []) }
        #expect(MindAhead.wanted(plan: plan(.gpu), lowPower: false))
        #expect(MindAhead.wanted(plan: plan(.cpu), lowPower: false))
        #expect(!MindAhead.wanted(plan: plan(.foundationLite), lowPower: false))  // memory, heat or battery keep her unloaded
        #expect(!MindAhead.wanted(plan: plan(.none), lowPower: false))
        #expect(!MindAhead.wanted(plan: plan(.gpu), lowPower: true))
        #expect(!MindAhead.wanted(plan: plan(.cpu), lowPower: true))
    }

    /// The app's files are not built on Linux: what they must say is read from their source.
    @Test func thePhoneAsksAtTheFrontAndWhenHerDownloadEndsThroughThePlan() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func read(_ path: String) throws -> String { try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }
        let pocket = try read("AmikaPhone/Services/PhonePocket.swift")
        let from = try #require(pocket.range(of: "func readyAhead() async {"))
        let body = String(pocket[from.upperBound...].prefix(900))
        let order = ["await Self.makeHerMind() != nil", "UIApplication.shared.applicationState == .active",
                     "await planNow()", "MindAhead.wanted(plan: plan, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)",
                     "governor.loadAhead()"]
        var at = body.startIndex
        for piece in order {
            let found = try #require(body.range(of: piece, range: at..<body.endIndex), "missing or out of order: \(piece)")
            at = found.upperBound
        }
        #expect(!body.contains("governor.load(") && !body.contains("pocketLoad("))  // never the load that goes on on the CPU
        let app = try read("AmikaPhone/AmikaPhoneApp.swift")
        let active = try #require(app.range(of: "guard phase == .active else { return }"))
        let front = String(app[active.upperBound...])
        let handlerEnd = try #require(front.range(of: "\n                    }\n"))  // the end of that .onChange
        #expect(front[..<handlerEnd.lowerBound].contains("Task { await PhonePocket.shared.readyAhead() }"))
        let downloads = try read("AmikaPhone/Services/ModelDownloads.swift")
        let ready = try #require(downloads.range(of: "case .ready:\n            ready = true; row.clear(); voicePart = 0\n"))
        #expect(downloads[ready.upperBound...].prefix(120).contains("Task { await PhonePocket.shared.readyAhead() }"))
    }
}

private final class AheadOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var taken = false
    func take() -> Bool { lock.lock(); defer { lock.unlock() }; if taken { return false }; taken = true; return true }
}

private final class AheadCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var n = 0
    func add() { lock.lock(); n += 1; lock.unlock() }
    var count: Int { lock.lock(); defer { lock.unlock() }; return n }
}
