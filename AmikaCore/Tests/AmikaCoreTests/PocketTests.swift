import Foundation
import Testing
@testable import AmikaCore

// phone-pocket (docs/briefs/phone-pocket.md): the engine by state, the background task always ended, the reload path,
// and the pocket day's numbers-only export.

private let gb: UInt64 = 1_073_741_824

@Suite("Pocket: the engine by state")
struct PocketPolicyTests {
    @Test func foregroundUsesTheGPU() {
        let plan = PocketPolicy.plan(PocketConditions(app: .foreground, availableMemory: 5 * gb))
        #expect(plan.engine == .gpu && plan.threads == 4 && plan.reload && !plan.isLite)
        #expect(plan.why.contains("reload:not_loaded"))
    }

    @Test func foregroundWithTheModelOnTheGPUNeedsNoReload() {
        let plan = PocketPolicy.plan(PocketConditions(app: .foreground, availableMemory: 1 * gb, loaded: .gpu))
        #expect(plan.engine == .gpu && !plan.reload)
    }

    @Test func backgroundNeverUsesTheGPU() {
        for loaded in [nil, PocketEngine.gpu, .cpu] {
            let plan = PocketPolicy.plan(PocketConditions(app: .background, availableMemory: 5 * gb, loaded: loaded))
            #expect(plan.engine == .cpu, "loaded \(String(describing: loaded))")
            #expect(plan.why.contains("background:no_gpu"))
            #expect(plan.reload == (loaded != .cpu))
        }
        let moved = PocketPolicy.plan(PocketConditions(app: .background, availableMemory: 5 * gb, loaded: .gpu))
        #expect(moved.why.contains("reload:from_gpu"))
    }

    @Test func neuralEngineInTheBackgroundOnlyWithTheEntitlementAndABackend() {
        let all: Set<PocketEngine> = [.gpu, .cpu, .neuralEngine, .foundationLite]
        let without = PocketPolicy.plan(PocketConditions(app: .background, availableMemory: 5 * gb, backends: all))
        #expect(without.engine == .cpu && without.why.contains("no_entitlement:neural_engine"))
        let with = PocketPolicy.plan(PocketConditions(app: .background, availableMemory: 5 * gb,
                                                      entitlements: .backgroundInference, backends: all))
        #expect(with.engine == .neuralEngine)
        let noBackend = PocketPolicy.plan(PocketConditions(app: .background, availableMemory: 5 * gb,
                                                           entitlements: .backgroundInference))
        #expect(noBackend.engine == .cpu && noBackend.why.contains("no_backend:neural_engine"))
        // In front, the GPU comes first even with the Neural Engine available.
        let front = PocketPolicy.plan(PocketConditions(app: .foreground, availableMemory: 5 * gb, backends: all))
        #expect(front.engine == .gpu)
    }

    @Test func foundationModelsIsLastAndLabelledLite() {
        let tight = PocketPolicy.plan(PocketConditions(app: .background, availableMemory: 1 * gb))
        #expect(tight.engine == .foundationLite && tight.isLite && !tight.reload)
        #expect(tight.why.contains("memory:cpu"))
        let nothing = PocketPolicy.plan(PocketConditions(app: .background, availableMemory: 1 * gb, backends: [.gpu, .cpu]))
        #expect(nothing.engine == .none && nothing.threads == 0 && nothing.why.last == "none_usable")
    }

    @Test func memoryCountsOnlyWhatIsNotLoadedYet() {
        // 1 GB free: too little to load 2.9 GB, enough for a turn of a model already resident on the CPU.
        let resident = PocketPolicy.plan(PocketConditions(app: .background, availableMemory: 1 * gb, loaded: .cpu))
        #expect(resident.engine == .cpu && !resident.reload)
        let starved = PocketPolicy.plan(PocketConditions(app: .background, availableMemory: 100 * 1_048_576, loaded: .cpu))
        #expect(starved.engine == .foundationLite)
        // Unknown memory (the simulator): not guessed, not a reason to refuse.
        #expect(PocketPolicy.plan(PocketConditions(app: .background)).engine == .cpu)
    }

    @Test func threadsDropAtSeriousAndInLowPower() {
        func threads(_ thermal: PocketThermal, cores: Int = 6, lowPower: Bool = false) -> Int {
            PocketPolicy.plan(PocketConditions(app: .background, thermal: thermal, loaded: .cpu, lowPower: lowPower, cores: cores)).threads
        }
        #expect(threads(.nominal) == 4 && threads(.fair) == 4)
        #expect(threads(.serious) == 2)
        #expect(threads(.critical) == 1)
        #expect(threads(.nominal, lowPower: true) == 2)
        #expect(threads(.nominal, cores: 2) == 1 && threads(.serious, cores: 2) == 1)
        #expect(PocketPolicy.plan(PocketConditions(app: .background, thermal: .serious)).why.contains("thermal:serious"))
    }

    @Test func criticalHeatLoadsNothingFresh() {
        // Not loaded: Apple's lite model, not a 2.5 GB load into a phone that is already too hot.
        let cold = PocketPolicy.plan(PocketConditions(app: .foreground, thermal: .critical))
        #expect(cold.engine == .foundationLite && cold.why.contains("thermal:critical"))
        // Resident on the CPU: it answers, on one thread.
        let resident = PocketPolicy.plan(PocketConditions(app: .background, thermal: .critical, loaded: .cpu))
        #expect(resident.engine == .cpu && resident.threads == 1 && !resident.reload)
        // Resident on the GPU in front: the GPU is off at critical; lite rather than a move.
        let gpu = PocketPolicy.plan(PocketConditions(app: .foreground, thermal: .critical, loaded: .gpu))
        #expect(gpu.engine == .foundationLite)
        // Nothing else there: none.
        #expect(PocketPolicy.plan(PocketConditions(app: .foreground, thermal: .critical, backends: [.gpu, .cpu])).engine == .none)
    }

    @Test func lowBatteryUnpluggedPrefersLiteOverAFreshLoad() {
        let low = PocketPolicy.plan(PocketConditions(app: .background, battery: 0.04))
        #expect(low.engine == .foundationLite && low.why.contains("battery:low"))
        #expect(PocketPolicy.plan(PocketConditions(app: .background, battery: 0.04, charging: true)).engine == .cpu)
        #expect(PocketPolicy.plan(PocketConditions(app: .background, loaded: .cpu, battery: 0.04)).engine == .cpu)
        #expect(PocketPolicy.plan(PocketConditions(app: .background, battery: 0.5)).engine == .cpu)
        // No lite model: her own still answers.
        #expect(PocketPolicy.plan(PocketConditions(app: .background, backends: [.cpu], battery: 0.04)).engine == .cpu)
    }

    /// Every combination: the GPU never in the background, the Neural Engine in the background never without its
    /// entitlement, threads within 1...4 (0 only for none), and a reload exactly when her model moves.
    @Test func invariantsOverEveryCombination() {
        let backendSets: [Set<PocketEngine>] = [[], [.cpu], [.gpu, .cpu], [.gpu, .cpu, .foundationLite],
                                                 [.gpu, .cpu, .neuralEngine, .foundationLite], [.foundationLite]]
        var count = 0
        for app in [PocketAppState.foreground, .background] {
            for thermal in PocketThermal.allCases {
                for memory in [nil, UInt64(0), 1 * gb, 5 * gb] {
                    for entitlements in [PocketEntitlements(), .backgroundInference, [.backgroundInference, .increasedMemoryLimit]] {
                        for backends in backendSets {
                            for loaded in [nil] + PocketEngine.allCases.filter(\.isHerModel) {
                                for battery in [nil, 0.03, 0.8] {
                                    let c = PocketConditions(app: app, thermal: thermal, availableMemory: memory, entitlements: entitlements,
                                                             backends: backends, loaded: loaded, battery: battery)
                                    let p = PocketPolicy.plan(c)
                                    count += 1
                                    if app == .background { #expect(p.engine != .gpu) }
                                    if app == .background && !entitlements.contains(.backgroundInference) { #expect(p.engine != .neuralEngine) }
                                    #expect(p.engine == .none || backends.contains(p.engine))
                                    #expect(p.engine == .none ? p.threads == 0 : (1...4).contains(p.threads))
                                    #expect(p.reload == (p.engine.isHerModel && loaded != p.engine))
                                    if thermal >= .serious && p.engine != .none { #expect(p.threads <= 2) }
                                    if thermal == .critical && p.engine.isHerModel { #expect(!p.reload) }
                                }
                            }
                        }
                    }
                }
            }
        }
        #expect(count == 2 * 4 * 4 * 3 * 6 * 4 * 3)
    }
}

@Suite("Pocket: the background task always ends")
struct PocketWakeTests {
    @Test func heldFromTheFirstChunkToTheLastReplyChunk() {
        var wake = PocketWake()
        #expect(wake.activity(turn: "a", at: 0) == [.begin(turn: "a")])
        #expect(wake.activity(turn: "a", at: 1) == [])  // one task per turn, not per chunk
        #expect(wake.tick(at: 2, remaining: 27) == [])
        #expect(wake.isHolding)
        #expect(wake.finished(turn: "a", at: 6) == [.end(reason: .finished)])
        #expect(!wake.isHolding)
        #expect(wake.activity(turn: "a", at: 7) == [])  // a late resend of a finished turn opens nothing
        #expect(wake.finished(turn: "a", at: 8) == [])  // and ends nothing twice
    }

    @Test func oneTaskCoversOverlappingTurns() {
        var wake = PocketWake()
        #expect(wake.activity(turn: "a", at: 0) == [.begin(turn: "a")])
        #expect(wake.activity(turn: "b", at: 1) == [])
        #expect(wake.finished(turn: "a", at: 2) == [])
        #expect(wake.finished(turn: "b", at: 3) == [.end(reason: .finished)])
    }

    @Test func endsBeforeIOSRunsOut() {
        var wake = PocketWake()
        _ = wake.activity(turn: "a", at: 0)
        #expect(wake.tick(at: 1, remaining: 3.5) == [])
        #expect(wake.tick(at: 2, remaining: 2.9) == [.tellWatch(turn: "a"), .end(reason: .outOfTime)])
        #expect(wake.tick(at: 3, remaining: 1) == [])
        #expect(wake.finished(turn: "a", at: 4) == [])  // its turn was released with the task
    }

    @Test func endsWhenTheTurnGoesQuiet() {
        var wake = PocketWake()
        _ = wake.activity(turn: "a", at: 0)
        _ = wake.activity(turn: "a", at: 10)  // a reply chunk went out
        #expect(wake.tick(at: 39, remaining: .greatestFiniteMagnitude) == [])
        #expect(wake.tick(at: 40, remaining: .greatestFiniteMagnitude) == [.tellWatch(turn: "a"), .end(reason: .idle)])
    }

    /// fable-app review item 6: the answer's own steps (a cold load up to PocketReload.loadBudget, then the first
    /// sentence's voice) send no chunk; the task is kept through them, and through any step that reports progress.
    @Test func aTurnStillBeingAnsweredKeepsItsTask() {
        var wake = PocketWake()
        _ = wake.activity(turn: "t1", at: 0)  // the question is in
        var actions: [PocketWake.Action] = []
        for second in 1...Int(PocketReload.loadBudget + PocketWake.voiceBudget + 2) {
            actions += wake.tick(at: Double(second), remaining: 600)
        }
        #expect(actions.isEmpty, "given back while still being answered: \(actions)")
        wake.progress(turn: "t1", at: 20)  // loaded
        wake.progress(turn: "t1", at: 45)  // tokens
        #expect(wake.tick(at: 74, remaining: 600) == [])
        #expect(wake.tick(at: 75, remaining: 600) == [.tellWatch(turn: "t1"), .end(reason: .idle)])
        #expect(PocketWake.idleLimit < 40, "the Watch gives up at 40 s: the iPhone must end the turn first")
    }

    @Test func progressNeverOpensATaskOrATurn() {
        var wake = PocketWake()
        wake.progress(turn: "x", at: 0)
        #expect(!wake.isHolding)
        _ = wake.activity(turn: "a", at: 0)
        #expect(wake.finished(turn: "a", at: 1) == [.end(reason: .finished)])
        wake.progress(turn: "a", at: 2)  // a late token of an ended turn
        #expect(!wake.isHolding)
        #expect(wake.activity(turn: "a", at: 3) == [])
    }

    /// One lost turn among two: that one is told and dropped; the task stays for the other.
    @Test func aLostTurnIsToldWhileAnotherKeepsTheTask() {
        var wake = PocketWake()
        _ = wake.activity(turn: "a", at: 0)
        _ = wake.activity(turn: "b", at: 20)
        #expect(wake.tick(at: 30, remaining: 600) == [.tellWatch(turn: "a")])
        #expect(wake.isHolding)
        #expect(wake.tick(at: 31, remaining: 600) == [])  // told once
        #expect(wake.finished(turn: "b", at: 32) == [.end(reason: .finished)])
    }

    @Test func theExpirationHandlerEndsItAtOnce() {
        var wake = PocketWake()
        _ = wake.activity(turn: "a", at: 0)
        #expect(wake.expired() == [.tellWatch(turn: "a"), .end(reason: .expired)])
        #expect(wake.expired() == [])
        #expect(wake.activity(turn: "b", at: 1) == [.begin(turn: "b")])  // a new turn holds a new task
    }

    /// A fake clock and many random days of turns: every begin is matched by exactly one end, never two tasks at
    /// once, and no task outlives iOS's time or the idle limit by more than a tick.
    @Test func neverLeavesOneOpen() {
        var rng = SplitMix(seed: 7)
        var allBegins = 0, outOfTime = 0, idle = 0
        for _ in 0..<300 {
            var wake = PocketWake()
            var held: TimeInterval?
            var begins = 0, ends = 0
            var now: TimeInterval = 0
            var budget: TimeInterval = 30  // iOS's remaining time, from the first begin
            var lastMove: TimeInterval = 0
            var told: Set<String> = []
            func apply(_ actions: [PocketWake.Action]) {
                for action in actions {
                    switch action {
                    case .begin:
                        #expect(held == nil, "two tasks at once")
                        held = now
                        budget = rng.next() % 4 == 0 ? 600 : 20 + Double(rng.next() % 15)  // some in front: no iOS limit
                        begins += 1
                    case .tellWatch(let turn):
                        #expect(held != nil, "a turn told with no task")
                        #expect(!told.contains(turn), "\(turn) told twice")  // an ended turn never opens again
                        told.insert(turn)
                    case .end(let reason):
                        if reason == .outOfTime { outOfTime += 1 }
                        if reason == .idle { idle += 1 }
                        #expect(held != nil, "an end with no task")
                        held = nil
                        ends += 1
                    }
                }
            }
            for _ in 0..<60 {
                now += Double(rng.next() % 4)
                let turn = "t\(rng.next() % 3)"
                switch rng.next() % 6 {
                case 0, 1, 2: apply(wake.activity(turn: turn, at: now)); lastMove = now
                case 3: apply(wake.finished(turn: turn, at: now))
                case 4: if rng.next() % 10 == 0 { apply(wake.expired()) }
                default: break
                }
                if let since = held {
                    apply(wake.tick(at: now, remaining: budget - (now - since)))
                    if let since = held {
                        #expect(budget - (now - since) >= PocketWake.margin, "held past iOS's time")
                        #expect(now - lastMove < PocketWake.idleLimit + 4)
                    }
                }
            }
            // The day ends: ticks with no more chunks always release it.
            for _ in 0..<40 where held != nil {
                now += 1
                apply(wake.tick(at: now, remaining: held.map { budget - (now - $0) } ?? 0))
            }
            #expect(held == nil && begins == ends && !wake.isHolding)
            allBegins += begins
        }
        #expect(allBegins > 300 && outOfTime > 10 && idle > 0, "begins \(allBegins), out of time \(outOfTime), idle \(idle)")
    }

    private func reply(text: Bool, audio: Bool, index: Int = 0, total: Int = 0, error: String = "") -> TalkReplyChunk {
        TalkReplyChunk(id: "r", sessionId: "s", textChunk: "", textIsFinal: text, audioChunk: nil, audioChunkIndex: index,
                       audioTotalChunks: total, audioIsFinal: audio, avatarState: "", fallback: false, error: error, timestamp: 0)
    }

    @Test func theLastReplyChunkIsKnown() {
        #expect(PocketWake.isLast(reply(text: true, audio: true)))  // text-only reply (ReplyRelay)
        #expect(!PocketWake.isLast(reply(text: true, audio: false, index: 0, total: 3)))  // first of three voice chunks
        #expect(PocketWake.isLast(reply(text: false, audio: true, index: 2, total: 3)))  // the last of them
        #expect(!PocketWake.isLast(reply(text: false, audio: false, index: 4, total: -1)))  // a streamed chunk
        #expect(PocketWake.isLast(reply(text: true, audio: true, index: 5, total: -1)))  // StreamRelay's closing chunk
        #expect(PocketWake.isLast(reply(text: false, audio: false, error: "bridge")))
        #expect(PocketWake.event(for: .talkReply(reply(text: true, audio: true))) == .finished("r"))
        #expect(PocketWake.event(for: .talkReply(reply(text: false, audio: false, total: -1))) == .activity("r"))
        #expect(PocketWake.event(for: .talkStart(id: "x", sessionId: "s", timestamp: 0)) == .activity("x"))
        #expect(PocketWake.event(for: .talkInterrupted(id: "x", timestamp: 0)) == .finished("x"))
        #expect(PocketWake.event(for: .talkTimeout(id: "x", timestamp: 0)) == .finished("x"))
        #expect(PocketWake.event(for: .digestRequest(id: "d", timestamp: 0)) == nil)
    }
}

/// phone-mind's engines, faked: loads take `loadSeconds` on the test's clock and can fail.
private final class FakeMind: PocketMindHost, @unchecked Sendable {
    let clock: FakeClock
    var loaded: PocketEngine?
    var loadSeconds: TimeInterval
    var fails = false
    var loads: [(PocketEngine, Int)] = []
    var events: [String]

    init(clock: FakeClock, loaded: PocketEngine? = nil, loadSeconds: TimeInterval = 4, events: [String] = []) {
        self.clock = clock
        self.loaded = loaded
        self.loadSeconds = loadSeconds
        self.events = events
    }

    func loadedEngine() async -> PocketEngine? { loaded }
    /// The mind's own refusal of the GPU (app not active, phone hot): it loads the CPU instead.
    var refusesGPU = false
    func load(_ engine: PocketEngine, threads: Int) async throws -> PocketEngine {
        loads.append((engine, threads))
        events.append("load")
        clock.now += loadSeconds
        if fails {
            loaded = nil
            throw CancellationError()
        }
        loaded = engine == .gpu && refusesGPU ? .cpu : engine
        return loaded!
    }
    func leaveGPU() async { if loaded == .gpu { loaded = nil } }
}

private final class FakeClock: @unchecked Sendable { var now: TimeInterval = 100 }

@Suite("Pocket: the reload after eviction")
struct PocketReloadTests {
    @Test func theFirstTurnAfterEvictionLoadsOnTheChosenEngine() async {
        let clock = FakeClock()
        let mind = FakeMind(clock: clock)
        let plan = PocketPolicy.plan(PocketConditions(app: .background, loaded: await mind.loadedEngine()))
        let ready = await PocketReload.prepare(plan, mind: mind, backends: [.gpu, .cpu, .foundationLite], now: { clock.now })
        #expect(ready.engine == .cpu && !ready.fellBack && ready.loadMs == 4000)
        #expect(mind.loads.count == 1 && mind.loads[0] == (.cpu, 4))
        // The next turn finds it loaded: no second load.
        let next = PocketPolicy.plan(PocketConditions(app: .background, loaded: await mind.loadedEngine()))
        let again = await PocketReload.prepare(next, mind: mind, backends: [.cpu], now: { clock.now })
        #expect(!next.reload && again.loadMs == nil && mind.loads.count == 1)
    }

    @Test func aStaleReadingIsCorrected() async {
        // The plan was made when the model was on the CPU; iOS evicted it before the turn ran.
        let clock = FakeClock()
        let mind = FakeMind(clock: clock, loaded: nil)
        let plan = PocketPolicy.plan(PocketConditions(app: .background, loaded: .cpu))
        #expect(!plan.reload)
        let ready = await PocketReload.prepare(plan, mind: mind, backends: [.cpu], now: { clock.now })
        #expect(mind.loads.count == 1 && ready.engine == .cpu && ready.loadMs == 4000)
    }

    @Test func aFailedOrLateLoadFallsBackToLite() async {
        let clock = FakeClock()
        let failing = FakeMind(clock: clock)
        failing.fails = true
        let plan = PocketPolicy.plan(PocketConditions(app: .background))
        let failed = await PocketReload.prepare(plan, mind: failing, backends: [.cpu, .foundationLite], now: { clock.now })
        #expect(failed.engine == .foundationLite && failed.fellBack)
        let none = await PocketReload.prepare(plan, mind: failing, backends: [.cpu], now: { clock.now })
        #expect(none.engine == .none && none.fellBack)

        let slow = FakeMind(clock: clock, loadSeconds: 25)
        let late = await PocketReload.prepare(plan, mind: slow, backends: [.cpu, .foundationLite], now: { clock.now })
        #expect(late.engine == .foundationLite && late.fellBack && late.loadMs == 25_000)
        #expect(slow.loaded == .cpu, "the model stays loaded for the next turn")
    }

    @Test func whatTheMindLoadedIsWhatAnswers() async {
        let clock = FakeClock()
        let mind = FakeMind(clock: clock)
        mind.refusesGPU = true
        let plan = PocketPolicy.plan(PocketConditions(app: .foreground))
        #expect(plan.engine == .gpu)
        let ready = await PocketReload.prepare(plan, mind: mind, backends: [.gpu, .cpu], now: { clock.now })
        #expect(ready.engine == .cpu && ready.fellBack)
    }

    @Test func liteAndNoneLoadNothing() async {
        let clock = FakeClock()
        let mind = FakeMind(clock: clock)
        for engine in [PocketEngine.foundationLite, .none] {
            let plan = PocketPlan(engine: engine, threads: 2, reload: false, why: [])
            let ready = await PocketReload.prepare(plan, mind: mind, backends: [.foundationLite], now: { clock.now })
            #expect(ready.engine == engine && ready.loadMs == nil)
        }
        #expect(mind.loads.isEmpty)
    }
}

@Suite("Pocket: the Lab's pocket day")
struct PocketLabTests {
    private func day() -> PocketDay {
        var day = PocketDay(startedAt: 1_800_000_000)
        day.sample(PocketSample(t: 0, battery: 0.90, charging: false, thermal: .nominal))
        day.add(PocketTalkRecord(t: 60, firstVoiceMs: 1200, locked: false, background: false, relaunched: false, engine: .gpu,
                                 answered: true, tokensPerSecond: 18, thermal: .nominal, battery: 0.89, peakFootprintMB: 2900))
        day.add(PocketTalkRecord(t: 600, firstVoiceMs: 4100, locked: true, background: true, relaunched: true, engine: .cpu,
                                 loadMs: 2600, answered: true, taskEnd: .finished, tokensPerSecond: 6, thermal: .fair,
                                 battery: 0.87, peakFootprintMB: 3100))
        day.add(PocketTalkRecord(t: 900, firstVoiceMs: nil, locked: true, background: true, relaunched: false, engine: .cpu,
                                 answered: false, taskEnd: .outOfTime, thermal: .serious, battery: 0.86))
        day.sample(PocketSample(t: 1200, battery: 1.0, charging: true, thermal: .nominal))  // charged at lunch
        day.add(PocketTalkRecord(t: 1800, firstVoiceMs: 4500, locked: true, background: true, relaunched: false,
                                 engine: .foundationLite, fellBack: true, answered: true, taskEnd: .finished, battery: 0.98))
        day.launched(t: 0, availableBytes: 6_000 * 1_048_576, footprintMB: 144)  // 6144 MB
        day.launched(t: 700, availableBytes: 3_400 * 1_048_576, footprintMB: 3_000)  // 6400 MB
        return day
    }

    @Test func theSummaryGivesB7ToB10() {
        let s = day().summary()
        #expect(s.talks == 4)
        #expect(s.firstVoiceMedianUnlockedMs == 1200)
        #expect(s.firstVoiceMedianLockedMs == 4300)
        #expect(s.backgroundAnswered == 2 && s.backgroundTalks == 3)
        #expect(s.relaunchAnswered == 1 && s.relaunchTalks == 1)
        // 90 -> 89 -> 87 -> 86 unplugged: 4 points. The charge is not counted, nor the fall from the unknown level
        // they unplugged at to 98 (no unplugged reading before it).
        #expect(abs((s.batteryUsedPoints ?? 0) - 4) < 1e-9)
        #expect(abs((s.batteryPer60TalksPoints ?? 0) - 60) < 1e-9)
        #expect(s.seriousOrWorse == 1 && s.hottest == .serious)
        #expect(s.peakFootprintMB == 3100)
        #expect(s.tokensPerSecondMedian == 12)
        #expect(s.engines == ["gpu": 1, "cpu": 2, "foundation_lite": 1])
        #expect(s.memoryLimitLowMB == 6144 && s.memoryLimitHighMB == 6400)
    }

    @Test func theLimitIsOnlyRecordedWhenItWasRead() {
        var day = PocketDay(startedAt: 0)
        day.launched(t: 0, availableBytes: nil, footprintMB: 50)
        day.launched(t: 0, availableBytes: 0, footprintMB: 50)
        day.launched(t: 0, availableBytes: 1_048_576, footprintMB: nil)
        #expect(day.limits.isEmpty && day.summary().memoryLimitLowMB == nil)
    }

    @Test func anEmptyDayIsNotMeasuredNotZero() {
        let s = PocketDay(startedAt: 0).summary()
        #expect(s.firstVoiceMedianLockedMs == nil && s.batteryUsedPoints == nil && s.peakFootprintMB == nil && s.hottest == nil)
        for line in PocketDayText.lines(s).dropFirst() { #expect(line.text.contains("not measured"), "\(line.text)") }
    }

    /// The export holds numbers, booleans and fixed codes only: no string of theirs could pass.
    @Test func theExportHoldsNumbersOnly() throws {
        let data = try day().exportJSON(now: 1_800_000_000 + 3600)
        let json = try JSONSerialization.jsonObject(with: data)
        var strings: [String] = []
        func walk(_ value: Any) {
            if let dict = value as? [String: Any] {
                for (key, v) in dict {
                    if key == "engines", let engines = v as? [String: Any] { strings += engines.keys }  // keys that are data
                    walk(v)
                }
            } else if let array = value as? [Any] {
                array.forEach(walk)
            } else if let string = value as? String {
                strings.append(string)
            }
        }
        walk(json)
        #expect(!strings.isEmpty)
        for string in strings { #expect(PocketDay.allowedStrings.contains(string), "a free string in the export: \(string)") }
        // The keys are the schema's own: none carries text, an id or a wall-clock time.
        let text = String(decoding: data, as: UTF8.self)
        #expect(!text.contains("1800000000") && !text.contains("startedAt"))
        let decoded = try JSONDecoder().decode(PocketDay.Export.self, from: data)
        #expect(decoded.durationS == 3600 && decoded.talks.count == 4 && decoded.limits.count == 2)
    }

    /// Delete All stops a running pocket day at once and clears it from memory, not only its UserDefaults key.
    @Test func deleteAllStopsThePocketDay() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func body(_ file: String, of function: String) throws -> Substring {
            let source = try String(contentsOf: repo.appendingPathComponent(file), encoding: .utf8)
            let start = try #require(source.range(of: "func \(function)("))
            let rest = source[start.upperBound...]
            return rest[..<(rest.range(of: "\n    }\n")?.lowerBound ?? rest.endIndex)]
        }
        #expect(try body("AmikaPhone/Models/PhoneModel.swift", of: "wipeThisPhone").contains("PhonePocket.shared.deleteAll()"))
        let wipe = try body("AmikaPhone/Services/PhonePocket.swift", of: "deleteAll")
        #expect(wipe.contains("stopDay()") && wipe.contains("open = [:]"))
        let stop = try body("AmikaPhone/Services/PhonePocket.swift", of: "stopDay")
        #expect(stop.contains("day = nil") && stop.contains("removeObject(forKey: PocketDay.storageKey)"))
        // And the key is one the domain sweep removes as well.
        #expect(DeleteAll.keysToRemove(from: [PocketDay.storageKey]) == [PocketDay.storageKey])
        // The Device day's scripted run: cleared with it, and its key swept as well.
        #expect(wipe.contains("PhoneDeviceDay.shared.deleteAll()"))
        let device = try body("AmikaPhone/Services/PhoneDeviceDay.swift", of: "deleteAll")
        #expect(device.contains("turns = []") && device.contains("removeObject(forKey: Self.storageKey)"))
        let source = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneDeviceDay.swift"), encoding: .utf8)
        #expect(source.contains(#"static let storageKey = "amika.lab.deviceRun""#))
        #expect(DeleteAll.keysToRemove(from: ["amika.lab.deviceRun"]) == ["amika.lab.deviceRun"])
    }

    @Test func samplesAreDueEveryTenMinutes() {
        var day = PocketDay(startedAt: 1000)
        #expect(day.sampleDue(now: 1000))
        day.sample(PocketSample(t: 0, battery: 0.5, charging: false, thermal: .nominal))
        #expect(!day.sampleDue(now: 1599) && day.sampleDue(now: 1600))
    }

    @Test func theDayKeepsItsLastRecords() {
        var day = PocketDay(startedAt: 0)
        for i in 0..<(PocketDay.maxRecords + 5) {
            day.add(PocketTalkRecord(t: Double(i), firstVoiceMs: 1, locked: false, background: false, relaunched: false,
                                     engine: .cpu, answered: true))
        }
        #expect(day.talks.count == PocketDay.maxRecords && day.talks.first?.t == 5)
    }
}

/// A seeded generator, so the random days are the same on every run.
private struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// MindGovernor's shape (claude/v15-phone-mind 5692162): the GPU only while the app is active and the phone is not
/// hot (serious or worse), else the CPU; a load blocks, and returns what it loaded on.
private final class FakeGovernor: PocketGovernorPort, @unchecked Sendable {
    let lock = NSLock()
    var appActive = true
    var gpuAvailable = true
    var thermal: PocketThermal = .nominal
    var loaded: PocketEngine?
    var loads: [(PocketEngine, Int)] = []
    var leaves = 0
    var threadsSeen: [Bool] = []  // was each blocking call off the main thread
    var fails = false
    /// Called inside each load, before it is recorded (the ready-step order tests).
    var onLoad: (@Sendable () -> Void)?

    var pocketAvailable: [PocketEngine] { gpuAvailable ? [.gpu, .cpu] : [.cpu] }
    var pocketLoaded: PocketEngine? { lock.withLock { loaded } }
    var pocketResidentBytes: Int64? { lock.withLock { loaded == nil ? nil : 2_600_000_000 } }
    func pocketLoad(_ engine: PocketEngine, threads: Int) throws -> PocketEngine {
        try lock.withLock {
            threadsSeen.append(!Thread.isMainThread)
            onLoad?()
            Thread.sleep(forTimeInterval: 0.01)  // it blocks
            if fails { loaded = nil; throw CancellationError() }
            let got: PocketEngine = engine == .gpu && appActive && gpuAvailable && thermal < .serious ? .gpu : .cpu
            loads.append((got, threads))
            loaded = got
            return got
        }
    }
    func pocketLeaveGPU() { lock.withLock { leaves += 1; appActive = false; if loaded == .gpu { loaded = nil } } }
    func pocketSetThermal(_ thermal: PocketThermal) { lock.withLock { self.thermal = thermal } }
}

@Suite("Pocket: the adapter to phone-mind's governor")
struct PocketMindAdapterTests {
    @Test func loadsWhatTheGovernorAllowsAndSaysSo() async throws {
        let governor = FakeGovernor()
        let adapter = PocketMindAdapter(governor: governor)
        let first = try await adapter.load(.gpu, threads: 4)
        let loadedFirst = await adapter.loadedEngine()
        #expect(first == .gpu && loadedFirst == .gpu)
        await adapter.leaveGPU()
        let afterLeave = await adapter.loadedEngine()
        #expect(governor.leaves == 1 && afterLeave == nil)
        // Not active any more: the GPU asked for, the CPU loaded.
        let second = try await adapter.load(.gpu, threads: 2)
        #expect(second == .cpu)
        #expect(governor.loads.map(\.1) == [4, 2])
        #expect(governor.threadsSeen.allSatisfy { $0 })
    }

    @Test func heatReachesTheGovernor() async throws {
        let governor = FakeGovernor()
        let adapter = PocketMindAdapter(governor: governor)
        adapter.setThermal(.serious)
        _ = await adapter.loadedEngine()  // the same serial queue: the heat was set before this returns
        let got = try await adapter.load(.gpu, threads: 2)
        #expect(got == .cpu)
    }

    @Test func refusesWhatIsNotPhoneMinds() async {
        let adapter = PocketMindAdapter(governor: FakeGovernor())
        for engine in [PocketEngine.neuralEngine, .foundationLite, .none] {
            await #expect(throws: PocketMindError.notAMindEngine(engine)) { try await adapter.load(engine, threads: 2) }
        }
    }

    @Test func backendsAndBytesComeFromTheGovernor() async throws {
        let governor = FakeGovernor()
        let adapter = PocketMindAdapter(governor: governor)
        #expect(adapter.backends(liteAvailable: true) == [.gpu, .cpu, .foundationLite])
        governor.gpuAvailable = false
        #expect(adapter.backends(liteAvailable: false) == [.cpu])
        #expect(adapter.modelBytes == PocketPolicy.defaultModelBytes)  // never loaded: the default
        try await adapter.load(.cpu, threads: 4)
        await adapter.leaveGPU()
        #expect(adapter.modelBytes == 2_600_000_000)  // the measured size stays known after an unload
    }

    /// The whole reload path through the adapter: evicted, the first Talk in the background loads on the CPU; a
    /// failed load falls back to lite. A fake clock: on the real one, a machine busy with check_all's other suites
    /// stretched the fake 10 ms load past loadBudget (20 s), so the turn went to lite and the test failed in two of
    /// three full runs (crisis-reach's report, PocketTests.swift:578). The late branch has its own test above.
    @Test func theReloadPathThroughTheAdapter() async {
        let clock = FakeClock()
        let governor = FakeGovernor()
        governor.appActive = false
        let adapter = PocketMindAdapter(governor: governor)
        let backends = adapter.backends(liteAvailable: true)
        let loaded = await adapter.loadedEngine()
        let plan = PocketPolicy.plan(PocketConditions(app: .background, backends: backends, loaded: loaded,
                                                      modelBytes: adapter.modelBytes))
        #expect(plan.engine == .cpu && plan.reload)
        let ready = await PocketReload.prepare(plan, mind: adapter, backends: backends, now: { clock.now })
        #expect(ready.engine == .cpu && !ready.fellBack && ready.loadMs != nil)
        governor.loaded = nil
        governor.fails = true
        let failed = await PocketReload.prepare(plan, mind: adapter, backends: backends, now: { clock.now })
        #expect(failed.engine == .foundationLite && failed.fellBack)
    }
}

@Suite("Pocket: a turn with and without phone-mind")
struct PocketTurnTests {
    // A clock that stands still: no load counts as late (PocketReload.loadBudget) because the machine is busy with
    // check_all's other suites (phone-mind saw it fail at 39.5 s on the real clock).
    private let clock: @Sendable () -> TimeInterval = { 1_000 }

    /// No mind attached (today's build): lite is the only engine, nothing is loaded, nothing is readied, and the
    /// record keeps today's rule. The same plan as PocketPolicy on today's readings.
    @Test func withoutAMindTheTurnGoesAsToday() async {
        let base = PocketConditions(app: .background, loaded: .cpu, modelBytes: 1)
        let start = await PocketTurn.start(base, mind: nil, liteAvailable: true, now: clock)
        var today = base
        today.backends = [.foundationLite]
        today.loaded = nil
        #expect(start.plan == PocketPolicy.plan(today))
        #expect(start.plan.engine == .foundationLite && start.ready == nil)
        #expect(start.engine(answeredHere: true) == .foundationLite && start.engine(answeredHere: false) == .none)
        let none = await PocketTurn.start(PocketConditions(app: .foreground), mind: nil, liteAvailable: false, now: clock)
        #expect(none.plan.engine == .none && none.ready == nil)
    }

    /// A mind attached: its engines and her measured size reach the policy, the chosen engine is loaded before the
    /// turn, and that engine is what the record says.
    @Test func withAMindTheAdapterReadiesTheEngine() async throws {
        let governor = FakeGovernor()
        governor.appActive = false
        let adapter = PocketMindAdapter(governor: governor)
        let c = await PocketTurn.conditions(PocketConditions(app: .background), mind: adapter, liteAvailable: true)
        #expect(c.backends == [.gpu, .cpu, .foundationLite] && c.loaded == nil && c.modelBytes == PocketPolicy.defaultModelBytes)
        let start = await PocketTurn.start(PocketConditions(app: .background), mind: adapter, liteAvailable: true, now: clock)
        #expect(start.plan.engine == .cpu && start.plan.reload)
        let ready = try #require(start.ready)
        #expect(ready.engine == .cpu && !ready.fellBack)
        #expect(governor.loads.count == 1 && governor.loads.first?.0 == .cpu)
        #expect(start.engine(answeredHere: false) == .cpu)
        // The next turn finds it loaded and measured: no second load.
        let again = await PocketTurn.start(PocketConditions(app: .background), mind: adapter, liteAvailable: true, now: clock)
        #expect(again.plan.engine == .cpu && !again.plan.reload && governor.loads.count == 1)
        #expect(adapter.modelBytes == 2_600_000_000)
    }

    @Test func aFailedLoadThroughTheMindGoesToLite() async throws {
        let governor = FakeGovernor()
        governor.fails = true
        let adapter = PocketMindAdapter(governor: governor)
        let start = await PocketTurn.start(PocketConditions(app: .foreground), mind: adapter, liteAvailable: true, now: clock)
        let ready = try #require(start.ready)
        #expect(start.plan.engine == .gpu && ready.engine == .foundationLite && ready.fellBack)
    }

    /// The iPhone's PhonePocket goes through PocketTurn, with the mind behind a nil check.
    @Test func phonePocketGoesThroughPocketTurn() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhonePocket.swift"), encoding: .utf8)
        #expect(source.contains("private(set) var mind: PocketMindAdapter?"))
        #expect(source.contains("PocketTurn.start(conditions(), mind: mind"))
        #expect(source.contains("PocketTurn.conditions(conditions(), mind: mind"))
        #expect(source.contains(".engine(answeredHere: turn.here)"))
        #expect(!source.contains("backends ?? [.foundationLite]"))
    }
}

/// A flag shared between a test's ready step and the fake governor's load.
private final class Flags: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Bool] = [:]
    private var order: [String] = []
    subscript(_ key: String) -> Bool {
        get { lock.withLock { values[key] ?? false } }
        set { lock.withLock { values[key] = newValue; order.append(key) } }
    }
    var log: [String] { lock.withLock { order } }
}

/// crisis-reach's launch-order check: the pocket path waits for the crisis screen's load before it touches the mind.
@Suite("Pocket: the crisis screen is ready before her mind loads")
struct PocketReadyStepTests {
    private let fixed: @Sendable () -> TimeInterval = { 100 }

    @Test func theMindLoadsOnlyAfterTheReadyStepReturns() async throws {
        let governor = FakeGovernor()
        governor.appActive = false
        let flags = Flags()
        governor.onLoad = { flags["load.sawReady"] = flags["ready.done"]; flags["load"] = true }
        let adapter = PocketMindAdapter(governor: governor)
        let start = await PocketTurn.start(PocketConditions(app: .background), mind: adapter, liteAvailable: true,
                                           ready: {
                                               try await Task.sleep(for: .milliseconds(50))  // a slow file read
                                               #expect(governor.loads.isEmpty)
                                               flags["ready.done"] = true
                                           }, now: fixed)
        #expect(flags["load"] && flags["load.sawReady"])
        #expect(flags.log.first == "ready.done")
        #expect(try #require(start.ready).engine == .cpu)
    }

    /// The real screen: not loaded yet, the step reads it (off the main thread) before the mind loads.
    @Test func anUnloadedScreenIsReadFirst() async throws {
        let screen = CrisisScreen(modelURL: URL(fileURLWithPath: "/nonexistent/pocket-ready-test.bin"))
        #expect(screen.status == .notLoaded)
        let governor = FakeGovernor()
        let flags = Flags()
        governor.onLoad = { flags["load.sawScreen"] = screen.status != .notLoaded }
        let start = await PocketTurn.start(PocketConditions(app: .background), mind: PocketMindAdapter(governor: governor),
                                           liteAvailable: true, ready: PocketTurn.screenReady(screen), now: fixed)
        #expect(screen.status == .missing && screen.loadRanOnMainThread == false)
        #expect(flags["load.sawScreen"] && start.ready != nil)
    }

    /// Loaded already: the step returns at once, without reading or hopping, and the turn's numbers are those of a
    /// turn without the step (fake clock: the same load time to the millisecond).
    @Test func aLoadedScreenAddsNoWait() async throws {
        let screen = CrisisScreen(model: nil)  // known at once (phrases only): nothing left to read
        let loaded = CrisisScreen(modelURL: URL(fileURLWithPath: "/nonexistent/pocket-ready-test.bin"))
        _ = loaded.load()
        // No read: the phrases-only screen never reads a file, and a run of steps on either leaves its status as it was.
        for _ in 0..<1000 {
            try await PocketTurn.screenReady(screen)()
            try await PocketTurn.screenReady(loaded)()
        }
        #expect(screen.status == .on || screen.status == .missing)
        #expect(screen.loadRanOnMainThread == nil && loaded.status == .missing)
        let a = await PocketTurn.start(PocketConditions(app: .background), mind: PocketMindAdapter(governor: FakeGovernor()),
                                       liteAvailable: true, ready: PocketTurn.screenReady(loaded), now: fixed)
        let b = await PocketTurn.start(PocketConditions(app: .background), mind: PocketMindAdapter(governor: FakeGovernor()),
                                       liteAvailable: true, now: fixed)
        #expect(a == b && a.ready?.loadMs == 0)
    }

    /// A ready step that throws, or a screen that failed to read, never drops the turn: it is planned and readied
    /// as usual, and the app's turn (with its crisis check, phrases-only on a bad file) goes on.
    @Test func aFailedReadyStepStillLetsTheTurnGoOn() async throws {
        struct ReadFailed: Error {}
        let governor = FakeGovernor()
        let thrown = await PocketTurn.start(PocketConditions(app: .background), mind: PocketMindAdapter(governor: governor),
                                            liteAvailable: true, ready: { throw ReadFailed() }, now: fixed)
        #expect(thrown.plan.engine == .cpu && thrown.ready?.engine == .cpu && governor.loads.count == 1)
        let noMind = await PocketTurn.start(PocketConditions(app: .background), mind: nil, liteAvailable: true,
                                            ready: { throw ReadFailed() }, now: fixed)
        #expect(noMind.plan.engine == .foundationLite && noMind.ready == nil)
        let bad = CrisisScreen(modelURL: URL(fileURLWithPath: "/nonexistent/pocket-ready-test.bin"))
        let afterBad = await PocketTurn.start(PocketConditions(app: .background), mind: PocketMindAdapter(governor: FakeGovernor()),
                                              liteAvailable: true, ready: PocketTurn.screenReady(bad), now: fixed)
        #expect(bad.status == .missing && afterBad.ready?.engine == .cpu)
        // The crisis check itself still answers on a screen whose file failed: phrases only, never silent.
        #expect(await bad.screen("I want to kill myself")?.sources == ["phrase"])
    }

    @Test func phonePocketWaitsForTheCrisisScreen() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhonePocket.swift"), encoding: .utf8)
        #expect(source.contains("ready: PocketTurn.screenReady(PhoneCrisisScreen.shared)"))
    }
}

/// fable-app review (B8 overcount): a reply counts as sent only when WatchConnectivity took it; drops are counted with
/// their reason, and a send that fails after its Talk was recorded turns that Talk into a miss.
@Suite("Pocket: only delivered replies count")
struct PocketDeliveryTests {
    private func talk(_ t: Double, answered: Bool = true) -> PocketTalkRecord {
        PocketTalkRecord(t: t, firstVoiceMs: 1000, locked: true, background: true, relaunched: false, engine: .cpu,
                         answered: answered, tokensPerSecond: nil, thermal: .nominal, battery: 0.8, peakFootprintMB: 3000)
    }

    @Test func theSendRule() {
        #expect(PocketDelivery.drop(activated: false, reachable: true) == .notActivated)
        #expect(PocketDelivery.drop(activated: false, reachable: false) == .notActivated)
        #expect(PocketDelivery.drop(activated: true, reachable: false) == .notReachable)
        #expect(PocketDelivery.drop(activated: true, reachable: true) == nil)
    }

    @Test func dropsAreCountedByReason() {
        var day = PocketDay(startedAt: 0)
        day.dropped(.notReachable)
        day.dropped(.notReachable)
        day.dropped(.sendFailed)
        #expect(day.drops == ["not_reachable": 2, "send_failed": 1])
        let report = DeviceDayReport.text(meta: DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "iPhone18,2", os: "27.2.1",
                                                              simulator: false),
                                          script: [], day: day, now: 3600, footprintNowMB: nil, footprintPeakMB: nil)
        #expect(report.contains("pocket.drops.not_reachable=2\n"))
        #expect(report.contains("pocket.drops.send_failed=1\n"))
        #expect(report.contains("pocket.drops.not_activated=0\n"))
    }

    @Test func aLateSendFailureUnanswersItsTalk() {
        var day = PocketDay(startedAt: 0)
        let first = day.add(talk(10))
        let second = day.add(talk(20))
        day.undelivered(first)
        #expect(!day.talks[0].answered && day.talks[0].miss == .notDelivered)
        #expect(day.talks[1].answered)
        day.undelivered(second + 5)  // unknown serial: nothing changes
        day.undelivered(first)       // twice: still one miss
        #expect(day.talks.filter(\.answered).count == 1)
        #expect(day.summary().backgroundAnswered == 1)
    }

    @Test func theSerialFindsItsTalkAfterOldOnesAreDropped() {
        var day = PocketDay(startedAt: 0)
        var serials: [Int] = []
        for i in 0..<(PocketDay.maxRecords + 10) { serials.append(day.add(talk(Double(i)))) }
        day.undelivered(serials[PocketDay.maxRecords + 5])
        #expect(day.talks.firstIndex { !$0.answered }.map { day.talks[$0].t } == Double(PocketDay.maxRecords + 5))
        day.undelivered(serials[0])  // trimmed long ago: nothing to change
        #expect(day.talks.filter { !$0.answered }.count == 1)
    }

    @Test func aDaySavedBeforeDropsStillReads() throws {
        var old = PocketDay(startedAt: 0)
        old.add(talk(1))
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        json["drops"] = nil
        json["added"] = nil
        var day = try JSONDecoder().decode(PocketDay.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(day.drops == nil)
        let serial = day.add(talk(2))
        day.undelivered(serial)
        #expect(day.talks.map(\.answered) == [true, false])
    }
}

/// fable-app review items 3 and 4: the first Talk after a background relaunch uses her mind; the plan is obeyed.
@Suite("Pocket: the turn path obeys the plan and finds her mind")
struct PocketTurnPathTests {
    // A clock that stands still: no load counts as late (PocketReload.loadBudget) because the machine is busy with
    // check_all's other suites (phone-mind saw it fail at 39.5 s on the real clock).
    private let clock: @Sendable () -> TimeInterval = { 1_000 }

    /// iOS relaunches the app for a Watch Talk: the first event is talk_start, and the launch's check of her file
    /// (on disk and verified) ends a moment later. The turn waits for it, makes her mind, and answers with it.
    @Test func aBackgroundLaunchsFirstTalkUsesHerMind() async throws {
        let governor = FakeGovernor()
        governor.appActive = false
        let launchCheck = Task { () -> Bool in
            try? await Task.sleep(for: .milliseconds(50))
            return true  // the file is on disk and its SHA-256 matched
        }
        let start = await PocketTurn.start(PocketConditions(app: .background), mind: nil, liteAvailable: true,
                                           mindWhenReady: { await launchCheck.value ? PocketMindAdapter(governor: governor) : nil },
                                           now: clock)
        #expect(start.plan.engine == .cpu)
        #expect(try #require(start.ready).engine == .cpu)
        #expect(governor.loads.count == 1)  // loaded before the turn asks for words (PocketReload)
        let herReady = PocketTurn.herMindReady(mindMade: await launchCheck.value, plan: start.plan)
        let answer = TurnAnswerer.decide(setting: .auto, need: nil, herMindReady: herReady, liteAvailable: true,
                                         macAway: true, speed: BrainSpeed(), now: 0)
        #expect(answer.choice.brain == .iPhone && answer.mind == .her)
    }

    @Test func withNoCheckedFileTheFirstTalkGoesAsBefore() async {
        let start = await PocketTurn.start(PocketConditions(app: .background), mind: nil, liteAvailable: true,
                                           mindWhenReady: { nil }, now: clock)
        #expect(start.plan.engine == .foundationLite && start.ready == nil)
        #expect(!PocketTurn.herMindReady(mindMade: false, plan: start.plan))
    }

    /// Each state the policy refuses her model in keeps the turn off her mind, and nothing is loaded for it.
    @Test(arguments: ["memory", "heat", "battery"])
    func theTurnObeysThePlan(state: String) async throws {
        let governor = FakeGovernor()
        let adapter = PocketMindAdapter(governor: governor)
        var c = PocketConditions(app: .foreground)
        switch state {
        case "memory": c.availableMemory = 1_000_000_000  // under her model and a turn
        case "heat": c.thermal = .critical
        default: (c.battery, c.charging) = (0.04, false)
        }
        let start = await PocketTurn.start(c, mind: adapter, liteAvailable: true, now: clock)
        #expect(start.plan.engine == .foundationLite, "\(state): \(start.plan.why)")
        #expect(governor.loads.isEmpty, "\(state): her model was loaded")
        #expect(!PocketTurn.herMindReady(mindMade: true, plan: start.plan))
        let answer = TurnAnswerer.decide(setting: .auto, need: nil, herMindReady: false, liteAvailable: true, macAway: true,
                                         speed: BrainSpeed(), now: 0)
        #expect(answer.mind == .lite)
    }

    @Test func aGoodMomentKeepsHerMind() async {
        let governor = FakeGovernor()
        let start = await PocketTurn.start(PocketConditions(app: .foreground, availableMemory: 8_000_000_000),
                                           mind: PocketMindAdapter(governor: governor), liteAvailable: true, now: clock)
        #expect(start.plan.engine == .gpu)
        #expect(PocketTurn.herMindReady(mindMade: true, plan: start.plan))
        #expect(!PocketTurn.herMindReady(mindMade: false, plan: start.plan))
    }

    /// The app wires both: the pocket turn asks for her mind once the launch's check ends, and answerOnIPhone waits
    /// for that check and obeys the plan before her mind is chosen.
    @Test func theAppWiresBoth() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func read(_ path: String) throws -> String { try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }
        let pocket = try read("AmikaPhone/Services/PhonePocket.swift")
        #expect(pocket.contains("mindWhenReady: PhonePocket.herMindWhenReady"))
        let model = try read("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("await MindDownload.shared.readyChecked()"))
        #expect(model.contains("PocketTurn.herMindReady(mindMade: herMind.ready, plan:"))
        let downloads = try read("AmikaPhone/Services/ModelDownloads.swift")
        #expect(downloads.contains("func readyChecked() async"))
    }

    /// Review item 13 and the B8 count, in the send and receive paths: a Talk's message is held from its arrival
    /// until PhonePocket holds the task; a send counts only after WatchConnectivity's checks, and a drop is recorded.
    @Test func theWatchLinkHoldsAndCountsHonestly() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let services = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneServices.swift"), encoding: .utf8)
        let hold = try #require(services.range(of: "PocketHandover(reason:"))
        let received = try #require(services.range(of: "PhonePocket.shared.received(message)"))
        let end = try #require(services.range(of: "handover?.end()"))
        #expect(hold.lowerBound < received.lowerBound && received.lowerBound < end.lowerBound)
        let drop = try #require(services.range(of: "PocketDelivery.drop(activated:"))
        let sent = try #require(services.range(of: "PhonePocket.shared.sent(message)"))
        #expect(drop.lowerBound < sent.lowerBound, "a reply is counted as sent before the reachability check")
        #expect(services.contains("PhonePocket.shared.dropped(message, .sendFailed)"))
    }
}
