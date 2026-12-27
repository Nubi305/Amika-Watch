import Foundation

// Her learn call on the iPhone (phone-turn round 5; brain.py `_archive` → `_learn_later` → `_learn`, ollama.py `facts`).
// After a Talk is kept, in a quiet moment, her mind is asked what the exchange says about him (MemoryLearnCall's prompt,
// JSON only, greedy, at most MemoryLearnCall.maxTokens); what parses goes to MemoryStore.learnInferred(said: his words).
// brain.py's rules, kept here:
// - only a Talk her memory kept (`_archive`: kind "talk", after add_turn and learn_from wrote; a failed write learns nothing);
// - after `learn_idle_s` (20 s) of quiet; oldest exchange first, one at a time;
// - a new message stops the call in flight at once and nothing of it is stored; the exchange stays queued and is asked
//   again after that turn (`_stop_learning` from `_drop_unprotected` and barge-in);
// - a reply that is not JSON, not an object or has no list stores nothing (`facts` returns []); the exchange is done;
// - the model failing drops what is queued (`_to_learn.clear()`); a wipe drops it all (`epoch`).
// The phone's own rule (the lead's round 5): a turn the crisis screen flagged is never learned from.
// The phone's own queue (item 15): what waits is saved in her memory folder (LearnQueueFile), so a suspension, the app
// being killed or a relaunch loses nothing; it is asked in the foreground once her mind is loaded (`resume`). A call
// cut by a new turn goes back on the queue and is asked once more; cut again, it is dropped and counted. Leaving the
// foreground (`pause`) stops a call without spending its retry.

/// The model side of one learn call: `prompt` as the only user message, no persona, JSON grammar, greedy, at most
/// `maxTokens`. `keepGoing` is asked after every token; false stops the reply. `cut()` ends a call that is reading
/// its prompt, where no token is asked about (round 6: a 187-token prompt takes 4.5 s to read on the runner proxy).
public protocol BrainLearnMind: AnyObject, Sendable {
    func learn(prompt: String, maxTokens: Int, keepGoing: @escaping @Sendable () -> Bool) throws -> BrainLearnReply
    func cut()
}

public extension BrainLearnMind {
    func cut() {}
}

/// What one learn call gave, with its cost (prompt tokens read, the part of them from the cache, the time).
public struct BrainLearnReply: Sendable, Equatable {
    public var text: String
    public var promptTokens: Int
    public var cachedTokens: Int
    public var seconds: Double
    /// Prompt tokens read for this call (llama.cpp's n_p_eval), and tokens it wrote.
    public var readTokens: Int
    public var generatedTokens: Int
    /// Why the model stopped (nil: not known). `.stopped` that the learner did not ask for is the governor's cut
    /// (resign-active): the exchange goes back on the queue (fable-review-core D-1). `.length`: cut at maxTokens.
    public var stop: MindStop?

    public init(text: String, promptTokens: Int = 0, cachedTokens: Int = 0, seconds: Double = 0, readTokens: Int = 0,
                generatedTokens: Int = 0, stop: MindStop? = nil) {
        (self.text, self.promptTokens, self.cachedTokens, self.seconds) = (text, promptTokens, cachedTokens, seconds)
        (self.readTokens, self.generatedTokens, self.stop) = (readTokens, generatedTokens, stop)
    }
}

/// What the learner did, for the log and the report (counts only, never his words).
public struct BrainLearnCounts: Sendable, Equatable {
    public var asked = 0
    public var factsStored = 0
    public var malformed = 0
    public var stopped = 0
    public var failed = 0
    public var skippedCrisis = 0
    public var skippedNotKept = 0
    /// Cut by a new turn on its retry too: dropped (item 15).
    public var droppedAfterCut = 0
    /// More waiting than LearnQueueFile.cap: the oldest dropped.
    public var droppedOverCap = 0
    /// Facts and threads taken back from the turn before a crisis turn (round 3, C-2).
    public var takenBack = 0
    /// The governor cut the call (resign-active), not he: the exchange waits as it was (D-1).
    public var cutByPhone = 0
    /// The reply reached maxTokens before its JSON closed: nothing stored, the exchange done (asking again, greedy,
    /// gives the same).
    public var cutAtLength = 0
    public var promptTokens = 0
    public var seconds = 0.0

    public init() {}
}

extension MemoryLearnCall {
    /// ollama.py `facts`' parse with the failure told apart: nil when the reply is not a JSON object with a "facts"
    /// list (it stores nothing and is counted); else its strings, at most five (MemoryLearnCall.parse).
    public static func parseChecked(_ raw: String) -> [String]? {
        checked(raw)
    }
}

public actor BrainLearner {
    typealias Exchange = LearnQueueFile.Entry

    private let mind: BrainLearnMind
    private let store: MemoryStore
    private let idle: Duration
    private let now: @Sendable () -> Date
    private let zone: TimeZone
    private let file: LearnQueueFile?
    private let learnsHisWords: Bool
    /// Saved on every change (not in init: what is loaded is already on disk).
    private var queue: [Exchange] = [] { didSet { file?.save(queue) } }
    private var running: Task<Void, Never>?
    private var last: Task<Void, Never>?
    private var stop = LearnStop()
    private var epoch = 0
    public private(set) var counts = BrainLearnCounts()
    /// Told after each learn call whose turn kept something (the Chat's "She learned" card). Never their words in a log.
    private var onKept: (@Sendable (MemoryLearnedCard) -> Void)?
    public func setOnKept(_ tell: (@Sendable (MemoryLearnedCard) -> Void)?) { onKept = tell }
    /// Told the turns a crisis verdict took back (memory-see MS-4): a "She learned" card on one of them goes.
    private var onTakenBack: (@Sendable ([String]) -> Void)?
    public func setOnTakenBack(_ tell: (@Sendable ([String]) -> Void)?) { onTakenBack = tell }
    /// The last few learn calls' own times (BrainLearnReply.seconds).
    private var callSeconds: [Double] = []
    private let asksTheMind: Bool

    /// `idle`: brain.py `learn_idle_s`, 20 s of quiet before the call.
    /// `file`: where the queue is kept between launches (nil: in memory only). What it holds is loaded here and
    /// asked after `resume()`. `learnsHisWords`: her keep did not run `learn_from` (MemoryStoreBrainMemory
    /// `learnsAtKeep` false, the app): it runs here once the verdict is in, for a Talk not flagged (round 10).
    /// `asksTheMind` false (the app): no learn call. What they told her is read from their own words (MemoryKnows); the
    /// call kept questions, guessed a "he" and made likings out of one question (memory-knows, docs/MEMORY_MAX.md). The
    /// queue still waits out the quiet, so a crisis verdict or a Forget takes an exchange back before its card is told.
    public init(mind: BrainLearnMind, store: MemoryStore, idle: Duration = .seconds(20),
                now: @escaping @Sendable () -> Date = { Date() }, zone: TimeZone = .current, file: LearnQueueFile? = nil,
                learnsHisWords: Bool = false, asksTheMind: Bool = true) {
        self.asksTheMind = asksTheMind
        (self.mind, self.store, self.idle, self.now, self.zone, self.file) = (mind, store, idle, now, zone, file)
        self.learnsHisWords = learnsHisWords
        let loaded = file?.load() ?? []
        queue = loaded.filter { !store.wasForgotten(turnId: $0.turnId) && !store.isCare(turnId: $0.turnId) }
        // didSet does not run in init: a forgotten turn's words (or a flagged moment's) leave the file now, not at the next change.
        if queue.count != loaded.count { file?.save(queue) }
    }

    /// Her mind is loaded and the app is in front (a launch, a return from the background): what waits is asked
    /// after `idle` of quiet.
    public func resume() {
        // A resume from inside her checkup (a Task {} started there carries the seal) leaves what waits untouched: the
        // sealed store would refuse each fact after its exchange left the queue, and the person's words would be lost.
        // The next resume outside the checkup asks them (review B1).
        guard !CheckupSeal.active else { return }
        paused = false
        if learnsHisWords && !owedLearned { learnOwedAtLaunch() }
        if !queue.isEmpty { learnLater() }
    }

    /// The first resume after a launch has learned what was owed (fable-review-core round 8).
    private var owedLearned = false

    /// Turns kept before the app ended whose turnEnded never came: what his words state is learned now, and the
    /// exchange is queued for her learn call. A crisis verdict for one that comes later still takes it back (the
    /// take-back record, within the pair window).
    private func learnOwedAtLaunch() {
        owedLearned = true
        for turn in (try? store.owedTurns()) ?? [] {
            guard (try? store.learnOwed(turnId: turn.turnId)) == true, turn.kind == "talk" else { continue }
            if !queue.contains(where: { $0.turnId == turn.turnId }) {
                queue.append(Exchange(turnId: turn.turnId, user: turn.userText, reply: turn.replyText))
            }
        }
        if queue.count > LearnQueueFile.cap {
            counts.droppedOverCap += queue.count - LearnQueueFile.cap
            queue.removeFirst(queue.count - LearnQueueFile.cap)
        }
    }

    /// The app leaves the foreground: a call in flight stops and stores nothing, and its exchange waits on disk with
    /// its retry unspent (the phone, not he, cut it).
    public func pause() async {
        paused = true
        await stopLearning(spendsRetry: false)
    }

    /// Out of the foreground: turns are still queued (and saved), none is asked until `resume`.
    private var paused = false

    /// Turns taken back as the turn before a flagged one (round 11): their own end, if it comes later, learns nothing.
    private var pairedOut: [String] = []

    /// Share to Amika (hands-more; the lead's review of 050f522, MUST 2): turns that carried shared data in her
    /// context. Her reply may hold it, so her learn call reads only his own words (her reply left empty).
    private var withheld: [String] = []

    /// A turn that carried shared data: his own words are learned now, at its keep (owed no more, so a relaunch
    /// before its end queues nothing: `learnOwedAtLaunch`), and at its end or a cut her learn call reads his words only.
    /// A crisis verdict that comes later still takes back what his words taught her (the take-back record).
    public func withholdExchange(_ turnId: String) {
        withhold(turnId)
        Self.withheldAtKeep(turnId, store: store, learnsHisWords: learnsHisWords)
    }

    /// The lead's re-review of c61a7a5, NIT: the exchange is marked withheld before the turn runs (awaited), so its end
    /// and a cut queue only his words, whenever the keep's own step runs.
    public func withhold(_ turnId: String) {
        withheld = Array((withheld + [turnId]).suffix(16))
        // already queued (marked late): her reply leaves it, his words stay
        if queue.contains(where: { $0.turnId == turnId && !$0.reply.isEmpty }) {
            queue = queue.map { $0.turnId == turnId ? Exchange(turnId: $0.turnId, user: $0.user, reply: "", cuts: $0.cuts) : $0 }
        }
    }

    /// withholdExchange's store step, run synchronously in the keep's own callback (no hop to a task): the turn is owed
    /// no more as soon as it is kept, so a relaunch after an app kill finds nothing owed to queue (`learnOwedAtLaunch`).
    /// `learnsHisWords`: his words are learned now; else the mark is cleared (her keep already learned them).
    public nonisolated static func withheldAtKeep(_ turnId: String, store: MemoryStore, learnsHisWords: Bool) {
        if learnsHisWords { _ = try? store.learnOwed(turnId: turnId) } else { try? store.clearOwed(turnId: turnId) }
    }

    /// Her turn ended and its reply went out: `kept` is the turn her session kept (nil when she said nothing), `verdict`
    /// the turn's one crisis verdict. A kept Talk that was not flagged is queued, and the learn call is asked after
    /// `idle` of quiet.
    public func turnEnded(_ kept: BrainKeptTurn?, verdict: CareNotice?) {
        guard !CheckupSeal.active else { return }  // her checkup's turns teach her nothing (CheckupSeal)
        defer { if !queue.isEmpty { learnLater() } }  // what waited from before this turn is asked in the next quiet
        if verdict?.kind == "crisis" {
            // The screen reads the turn before with this one (fable-review-core C1): neither half of a flagged pair
            // is learned from, so the turn before leaves the queue too.
            let before = turnBefore(kept?.turnId)
            let waiting = queue.count
            // care-after: so does everything they said in the hour before the flag, and since (MemoryStore.flagTurn).
            // Not for a flag only a model gave (CareNotice.answersWithTheFixedLine): this turn and the one before it, no more.
            if verdict?.answersWithTheFixedLine == true {
                let around = kept.flatMap { try? store.flagTurn(turnId: $0.turnId, turnOnly: verdict?.startsEpisode == false) }
                counts.takenBack += around?.takenBack ?? 0
            } else if let kept {
                try? store.markFlagged(turnId: kept.turnId)  // its words are shown on no screen (memory-see)
                try? store.clearOwed(turnId: kept.turnId)
                counts.takenBack += (try? store.takeBack(turnId: kept.turnId)) ?? 0
            }
            queue.removeAll { $0.turnId == kept?.turnId || $0.turnId == before?.turnId || store.isCare(turnId: $0.turnId) }
            counts.skippedCrisis += 1 + (waiting - queue.count)
            // Round 3 (C-2): the screen pairs turns up to CrisisScreen.pairWindow apart, the learn call runs after
            // `idle`: the turn before may have been learned from already. What it taught her is taken back: what its
            // rules and its learn call wrote, from her memory's take-back record (round 6: per write, each fact and
            // thread with its state before; kept in her memory file, so a relaunch between keeps it). A key written
            // over since by another turn is that turn's and stays. Round 10: the flagged turn itself teaches her
            // nothing; a verdict that came later than its keep (the Bridge's card) finds what that keep wrote.
            // Round 10 (lead's decision, fable-review-core): the turn before is taken back on every crisis verdict
            // within the pair window, the phone's screen and the Bridge's card alike. A disclosure that builds over two
            // turns, plain words last, would otherwise leave the first turn's words as a fact; the record restores
            // what was there before, so a fact known before the pair keeps its first time and text.
            // (`flagTurn` above did it for `kept`: marked, so its words are shown on no screen, owed no more, taken back.)
            if let before {
                // Round 11 (fable-review-core 11-1): the turn before may still be owed (kept, its own end not yet
                // come): owed no more, and never queued when its end comes later.
                try? store.markFlagged(turnId: before.turnId)
                try? store.clearOwed(turnId: before.turnId)
                counts.takenBack += (try? store.takeBack(turnId: before.turnId)) ?? 0
                pairedOut = Array((pairedOut + [before.turnId]).suffix(16))
            }
            // The card that offered what they taught her goes with it (memory-see MS-4).
            let back = Array(Set([kept?.turnId, before?.turnId].compactMap { $0 } + store.lateCareTurns())).sorted()
            if let onTakenBack, !back.isEmpty { onTakenBack(back) }
            return
        }
        guard let kept, kept.kind == "talk" else { return }
        // The turn before a flagged turn, whose own end came after that verdict, and a turn of the care episode after one
        // (care-after): nothing of it is learned.
        if pairedOut.contains(kept.turnId) || store.isCare(turnId: kept.turnId) {
            try? store.clearOwed(turnId: kept.turnId)
            counts.skippedCrisis += 1
            return
        }
        // `_archive` learns only after its writes: a turn her memory does not have (a full disk) is not learned from.
        guard ((try? store.recentTurns(8)) ?? []).contains(where: { $0.turnId == kept.turnId }) else {
            counts.skippedNotKept += 1
            return
        }
        // What his words state, at the turn's own time (a crisis pair takes it back by that time), now that the
        // verdict is in. A failed write learns nothing more, as a failed keep.
        if learnsHisWords { _ = try? store.learnOwed(turnId: kept.turnId) }  // owed since its keep (round 8)
        // shared data in her context: her learn call reads his words only, never her reply (the re-review of c61a7a5:
        // "Remember that X" on a share turn is learned)
        queue.append(Exchange(turnId: kept.turnId, user: kept.text, reply: withheld.contains(kept.turnId) ? "" : kept.reply))
        if queue.count > LearnQueueFile.cap {
            counts.droppedOverCap += queue.count - LearnQueueFile.cap
            queue.removeFirst(queue.count - LearnQueueFile.cap)
        }
    }

    /// crisis-late (D-67001, audit hole 1 and hole 11's last part): the crisis verdict on turn `turnId` came after the
    /// turn had gone on with the phrase backstop's (its reply may already have been read twice and handed here). The
    /// turn and the one the screen paired it with are learned from no more: a call in flight on either stops and
    /// stores nothing, the queue drops them, what they taught her is taken back, and an end that comes later learns
    /// nothing (as `turnEnded` with a crisis verdict).
    /// `fixedLine` false (CareNotice.answersWithTheFixedLine): a flag only a model gave takes back those two turns only.
    public func flaggedLate(_ turnId: String, turnOnly: Bool = false, fixedLine: Bool = true) async {
        let before = turnBefore(turnId)
        // care-after: the hour before the flagged turn, and what they said since, are learned from no more either
        let around = fixedLine ? try? store.flagTurn(turnId: turnId, turnOnly: turnOnly) : nil
        counts.takenBack += around?.takenBack ?? 0
        let ids = Set([turnId, before?.turnId].compactMap { $0 } + (around?.ids ?? []))
        if running != nil, let first = queue.first?.turnId, ids.contains(first) { await stopLearning(spendsRetry: false) }
        let waiting = queue.count
        queue.removeAll { ids.contains($0.turnId) }
        counts.skippedCrisis += waiting - queue.count
        for id in ids {
            if id == turnId || id == before?.turnId { try? store.markFlagged(turnId: id) }
            try? store.clearOwed(turnId: id)
            counts.takenBack += (try? store.takeBack(turnId: id)) ?? 0
            if id == turnId || id == before?.turnId { pairedOut = Array((pairedOut.filter { $0 != id } + [id]).suffix(16)) }
        }
        if let onTakenBack { onTakenBack(ids.sorted()) }
        if !queue.isEmpty { learnLater() }
    }

    /// The person forgot a fact on the memory screen (MemoryStore.forget): its turns are gone from her memory, and
    /// an exchange still waiting for her learn call on one of them goes too (its words are in the queue file). A call
    /// in flight on one stops and stores nothing.
    public func forgot(turnIds: [String]) async {
        let ids = Set(turnIds)
        guard !ids.isEmpty else { return }
        if running != nil, let first = queue.first?.turnId, ids.contains(first) {
            await stopLearning(spendsRetry: false)
        }
        queue.removeAll { ids.contains($0.turnId) }
        if !queue.isEmpty { learnLater() }
    }

    /// Round 10: a Stop on the Watch came after her turn had ended here (the Watch still played her reply), and her
    /// session cut the turn to what he heard: `kept` is it now (nil: he heard none of it and it was forgotten). Her
    /// learn call gets only that: a queued exchange takes the cut reply, or leaves the queue; a call in flight on it
    /// stops and stores nothing (it is asked again with the cut reply, its retry unspent); a call already made on the
    /// whole reply has its facts taken back and, while anything of hers stays, the cut exchange is asked again.
    public func heardCut(_ turnId: String, kept: BrainKeptTurn?) async {
        if running != nil, queue.first?.turnId == turnId { await stopLearning(spendsRetry: false) }
        let reply = withheld.contains(turnId) ? "" : kept.map(\.reply) ?? ""  // a share turn: his words only
        if let i = queue.firstIndex(where: { $0.turnId == turnId }) {
            if kept == nil {
                queue.remove(at: i)
            } else if queue[i].reply != reply {
                queue[i].reply = reply
            }
        } else if store.canTakeBack(turnId: turnId, source: "mind") {
            counts.takenBack += (try? store.takeBack(turnId: turnId, source: "mind")) ?? 0
            if let kept, kept.kind == "talk" { queue.append(Exchange(turnId: turnId, user: kept.text, reply: reply)) }
        }
        if !queue.isEmpty { learnLater() }
    }

    /// The turn her memory kept just before `turnId` (the newest kept turn when this one was not kept), when it came
    /// within CrisisScreen.pairWindow: an older one was not read with this turn (round 3's nit: a turn queued for hours
    /// was dropped unlearned).
    private func turnBefore(_ turnId: String?) -> MemoryTurn? {
        let recent = (try? store.recentTurns(8)) ?? []
        let before: MemoryTurn?
        if let turnId, let i = recent.firstIndex(where: { $0.turnId == turnId }) {
            before = i > 0 ? recent[i - 1] : nil
        } else {
            before = recent.last
        }
        guard let before, now().timeIntervalSince1970 - before.at <= CrisisScreen.pairWindow else { return nil }
        return before
    }

    /// He is talking (a new turn, typed, spoken or from the Watch; a barge-in): the mind is his. The call in flight
    /// stops and stores nothing; what is queued waits for the next quiet moment.
    public func turnStarted() async {
        await stopLearning()
    }

    /// Delete All: nothing queued is learned, and nothing in flight is stored.
    public func wipe() async {
        epoch += 1
        queue.removeAll()
        pairedOut.removeAll()
        await stopLearning()
    }

    /// For tests: waits until no learn call is running or winding down after a stop.
    public func settled() async {
        while let last {
            await last.value
            if self.last == last { self.last = nil }
        }
    }

    var queued: Int { queue.count }
    /// Finding 15 (learning while the app is in the background; the lead decides its wiring with phone-pocket): the
    /// app was given `window` seconds of background time to learn in (a background task it asked for). What waits is
    /// asked one after another, with no quiet wait (he is not using the phone), each only while what is left of the
    /// window covers a call (`expectedCallSeconds`); the rest waits, saved, as before. Returns when it stops. He
    /// talking cuts it as any call (`turnStarted`); the window running out early is `backgroundEnded`. Not measured:
    /// whether her mind can run in the background at all on his iPhone (F-phone-01: no GPU there), and its time.
    public func learnInBackground(window: Double) async {
        guard running == nil, !queue.isEmpty, window > 0 else { return }
        let stop = LearnStop()
        self.stop = stop
        let epoch = epoch
        let task = Task { await self.learn(epoch: epoch, stop: stop, window: window) }
        running = task
        last = task
        await task.value
    }

    /// The background time ran out (the task's expiration): the call in flight stops and stores nothing, and its
    /// exchange waits as it was, its retry unspent (the phone, not he, cut it).
    public func backgroundEnded() async {
        await stopLearning(spendsRetry: false)
    }

    /// What one learn call is expected to take: half again the mean of the last few, or `firstCallSeconds` before any.
    public var expectedCallSeconds: Double {
        guard !callSeconds.isEmpty else { return Self.firstCallSeconds }
        return 1.5 * callSeconds.reduce(0, +) / Double(callSeconds.count)
    }

    /// Before any call was timed: the slowest learn call of memory-long run 47527457310 (Linux runner, swift: mean
    /// 10.14 s, max 15.69 s; F-phone-32), rounded up. On his iPhone: not measured.
    public static let firstCallSeconds = 16.0

    /// For tests: what waits, in order.
    func queuedExchanges() -> [LearnQueueFile.Entry] { queue }

    /// The call in flight stops. The mind's cut (the call may be reading its prompt: no token comes to stop it there)
    /// runs on a thread of its own, never on the cooperative pool (F-ci-107: a cut that waits, as MindGovernor.stop
    /// can behind a model load, held a pool thread); the caller waits for it, so his turn starts after it.
    private func stopLearning(spendsRetry: Bool = true) async {
        stop.spendsRetry = spendsRetry
        stop.set()
        let cutting = running != nil
        running?.cancel()
        running = nil
        if cutting { await Self.waitOnItsOwnThread { [mind] in mind.cut() } }
    }

    /// Runs `work` on a new thread and waits for it without holding a pool thread (the learn call and its cut block
    /// for as long as the model reads).
    static func onItsOwnThread<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { done in
            let thread = Thread { done.resume(with: Result { try work() }) }
            thread.qualityOfService = .utility
            thread.start()
        }
    }

    static func waitOnItsOwnThread(_ work: @escaping @Sendable () -> Void) async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            let thread = Thread { work(); done.resume() }
            thread.qualityOfService = .utility
            thread.start()
        }
    }

    private func learnLater() {
        guard running == nil, !paused, !CheckupSeal.active else { return }  // sealed: it waits for the next turn (resume)
        let stop = LearnStop()
        self.stop = stop
        let epoch = epoch
        let task = Task { await self.learn(epoch: epoch, stop: stop) }
        running = task
        last = task
    }

    private func learn(epoch: Int, stop: LearnStop, window: Double? = nil) async {
        defer { if self.stop === stop { running = nil } }
        if window == nil {
            do { try await Task.sleep(for: idle) } catch { return }
        }
        let started = ContinuousClock.now
        var spent = 0.0  // the calls' own seconds in this window
        while let first = queue.first, epoch == self.epoch, !stop.isSet {
            if let window, asksTheMind {
                // Finding 15: a call starts only when what is left of the window covers it, so it is not cut at the
                // window's end (a cut call stores nothing and its time is lost).
                let elapsed = (ContinuousClock.now - started).components
                let wall = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
                guard window - max(spent, wall) >= expectedCallSeconds else { break }
            }
            if !asksTheMind {
                queue.removeFirst()
                tellKept(first.turnId)
                continue
            }
            let prompt = MemoryLearnCall.prompt(userText: first.user, replyText: first.reply, now: now(), zone: zone)
            let mind = mind
            counts.asked += 1
            let reply: BrainLearnReply
            do {
                reply = try await Self.onItsOwnThread {
                    try mind.learn(prompt: prompt, maxTokens: MemoryLearnCall.maxTokens) { !stop.isSet }
                }
            } catch {
                if stop.isSet || epoch != self.epoch { counts.stopped += 1; cutShort(first, stop, epoch); return }
                counts.failed += 1  // the model is busy or gone: her memory keeps what the rules found
                queue.removeAll()
                return
            }
            counts.promptTokens += reply.promptTokens
            counts.seconds += reply.seconds
            spent += reply.seconds
            callSeconds = Array((callSeconds + [reply.seconds]).suffix(8))
            if stop.isSet || epoch != self.epoch { counts.stopped += 1; cutShort(first, stop, epoch); return }  // nothing stored
            if reply.stop == .stopped { counts.cutByPhone += 1; return }  // the governor's cut: it waits as it was (D-1)
            // It left the queue during the call (a crisis verdict paired it with the turn after, `turnEnded`): nothing
            // of it is stored, and the exchange now first is not taken for it (crash-proof: removeFirst() on an
            // emptied queue trapped, and on a longer one dropped the wrong exchange and stored the flagged pair's).
            guard queue.first?.turnId == first.turnId else { continue }
            queue.removeFirst()
            if reply.stop == .length, MemoryLearnCall.parseChecked(reply.text) == nil { counts.cutAtLength += 1; continue }
            guard let parsed = MemoryLearnCall.parseChecked(reply.text) else { counts.malformed += 1; continue }
            let found = MemoryLearnCall.his(parsed, said: first.user)  // another's fact is filed under them or dropped
            let at = store.clock()
            // Forgotten meanwhile (the screen, or "Forget that"), or a flag came around it (care-after): checked and
            // stored under one hold of the store's
            // lock, so a Forget cannot land between the two (review finding 8).
            let stored: Int? = store.lock.withLock {
                if store.wasForgotten(turnId: first.turnId) || store.isCare(turnId: first.turnId) { return nil }
                if found.isEmpty { return 0 }
                return try? store.learnInferred(found.map(MemoryJSON.string), at: at, said: first.user, turnId: first.turnId)
            }
            guard let stored else { continue }
            counts.factsStored += stored
            // The "She learned" card (memory-see): what this turn told her, if anything.
            tellKept(first.turnId)
        }
    }

    private func tellKept(_ turnId: String) {
        if let onKept, let card = try? store.learnedCard(turnId: turnId) { onKept(card) }
    }
}

extension BrainLearner {
    /// A call on `exchange` was stopped: by a new turn, it goes back to wait for one retry, and a second cut drops it;
    /// by the app leaving the foreground, it waits as it was. A wipe (another epoch) has dropped it already.
    fileprivate func cutShort(_ exchange: Exchange, _ stop: LearnStop, _ epoch: Int) {
        guard epoch == self.epoch, stop.spendsRetry, let i = queue.firstIndex(where: { $0.turnId == exchange.turnId }) else { return }
        if queue[i].cuts >= 1 {
            queue.remove(at: i)
            counts.droppedAfterCut += 1
        } else {
            queue[i].cuts += 1
        }
    }
}

/// The stop flag a learn call reads after every token (brain.py's `threading.Event`).
final class LearnStop: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false
    private var _spendsRetry = true
    /// Whether this stop counts as a cut of the exchange (a new turn) or not (the app left the foreground).
    var spendsRetry: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _spendsRetry }
        set { lock.lock(); _spendsRetry = newValue; lock.unlock() }
    }
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return flag }
    func set() { lock.lock(); flag = true; lock.unlock() }
}

/// The learn call on her mind's governor (phone-mind): the prompt as the only user message, no persona and no prefix
/// to reuse (D-074: `facts` is asked without her persona), JSON grammar, greedy (MindSampling.json, ollama.py's
/// format "json" at temperature 0), at most `maxTokens`. The governor runs one reply at a time: her next turn waits for
/// a learn call to stop (BrainLearner.turnStarted cuts it, also while it reads its prompt).
public final class MindGovernorLearnMind: BrainLearnMind, @unchecked Sendable {
    public let governor: MindGovernor
    private let clock: @Sendable () -> Date
    private let lock = NSLock()
    /// The running learn call's ticket (MindGovernor.ticket): its cut stops that reply and no other.
    private var ticket: MindTicket?

    public init(_ governor: MindGovernor, clock: @escaping @Sendable () -> Date = { Date() }) {
        (self.governor, self.clock) = (governor, clock)
    }

    public static func request(_ prompt: String, maxTokens: Int) -> MindRequest {
        MindRequest(messages: [MindMessage(role: "user", content: prompt)], prefixCount: 0, sampling: .json(maxTokens: maxTokens))
    }

    public func learn(prompt: String, maxTokens: Int, keepGoing: @escaping @Sendable () -> Bool) throws -> BrainLearnReply {
        let start = clock()
        var text = ""
        let ticket = governor.ticket()
        lock.lock(); self.ticket = ticket; lock.unlock()
        // fable-review-core B-5: a stop asked through `keepGoing` alone (no cut) reaches the prompt read too. A
        // watcher on a thread of its own reads it while the call is in the governor and cuts through `cut()`, which
        // does nothing once the call is out.
        let done = LearnStop()
        let watcher = Thread { [weak self] in
            while !done.isSet {
                if !keepGoing() { self?.cut() }  // again until the call is out: it may not be in the engine yet
                usleep(10_000)
            }
        }
        watcher.start()
        defer {
            done.set()
            lock.lock(); self.ticket = nil; lock.unlock()
        }
        let (counts, why) = try governor.reply(Self.request(prompt, maxTokens: maxTokens), ticket: ticket) { token in
            text += token
            return keepGoing()
        }
        return BrainLearnReply(text: text, promptTokens: counts.promptTokens, cachedTokens: counts.cachedTokens,
                               seconds: clock().timeIntervalSince(start), readTokens: counts.readTokens,
                               generatedTokens: counts.generatedTokens, stop: why)
    }

    /// He is talking while the learn call is in the governor: MindGovernor.stop(ticket) (phone-mind 24466ba), which
    /// reaches llama.cpp's abort callback (MindLlamaEngine) when the call is in the engine, so a prompt being read is
    /// cut too, and ends it before it reads anything when it still waits or loads. Round 6, learn-cost run 47537903977
    /// (Linux, 4 threads, the runner proxy, median of 10; measured with the untargeted stop): her first token 2,180 ms
    /// later than with no learn call with the per-token stop alone, 24 ms later with this. The ticket names this call
    /// only: a cut while it waits behind another reply leaves that reply whole, and a cut after it ended does nothing.
    public func cut() {
        lock.lock(); let ticket = ticket; lock.unlock()
        if let ticket { governor.stop(ticket) }
    }
}
