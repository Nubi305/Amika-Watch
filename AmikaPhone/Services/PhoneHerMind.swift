// Her brain on this iPhone (docs/PHONE_FIRST.md; phone-turn round 3). Written on Linux; compiled by the macOS CI.
// Once phone-ship's MindDownload has her GGUF downloaded and its SHA-256 checked, this makes her mind once:
// - PhoneMind (phone-mind: llama.cpp, MindGovernor) and phone-pocket's PhonePocket.attachMind(governor);
// - her memory: phone-memory's MemoryStore in Application Support/Memory, through MemoryStoreBrainMemory (D-352);
// - her turn: AmikaCore BrainOnIPhone.turn (her prompt, gates and memory, BrainSession), her model BrainMindModel on the
//   governor, and the bundled crisis screen PhoneCrisisScreen.shared as its BrainCrisisScreen.
// PhoneModel.answerOnIPhone asks `turn` (nil: not ready; Lite answers as before). Delete All: `wipe()`.
// Not measured: any of it on his iPhone (load time, first sound, memory).
import Foundation
import AmikaCore

/// Her memory on disk: Application Support/Memory/memory.sqlite3 (DeleteAll.Store.memory). His words are in it: kept
/// readable after first unlock (a Watch Talk with the phone locked recalls and files: HerMemoryFiles) and never backed up.
enum PhoneMemoryFiles {
    static func folder() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Memory", isDirectory: true)
    }

    /// Delete All: her memory of him goes, the folder with it (SQLite's side files too), and the words the stem caches
    /// still hold from it (MemoryRules.forgetCachedText; a store that is open forgets them itself).
    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder())
        try? FileManager.default.removeItem(at: inbox())  // a memory file "Open in Amika" was handed (sealed)
        MemoryRules.forgetCachedText()
        Task { @MainActor in PhoneSoul.deleteAll() }  // SOUL.md's edits and history too (docs/briefs/soul.md)
    }

    /// At launch, before her memory opens: an unsealed copy a killed export or import left beside it (review 15-2).
    static func sweepAtLaunch() {
        MemoryStore.sweepSnapshots(beside: folder().appendingPathComponent(HerMemoryFiles.fileName))
    }

    /// Where iOS puts its copy of a file opened in Amika (Info.plist: LSSupportsOpeningDocumentsInPlace false). They
    /// cannot reach it in Files, so it is deleted once read (AppNavigator.open) and at Delete All (review 15-3).
    static func inbox() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Inbox", isDirectory: true)
    }
}

/// iOS data protection for HerMemoryFiles: the folder made with the class and kept out of backups; opening is left to
/// iOS (it refuses a shut class itself; before the first unlock MemoryStore's open throws).
struct PhoneProtectedFolders: ProtectedFolders {
    /// A new folder gets the class as it is made; one that is there keeps its own (reprotect sets it again).
    func make(_ folder: URL, protection: DataProtection) throws {
        var folder = folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.protectionKey: Self.ios(protection)])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
    }

    func reprotect(_ folder: URL, protection: DataProtection) throws {
        try FileManager.default.setAttributes([.protectionKey: Self.ios(protection)], ofItemAtPath: folder.path)
    }

    func opening(_ file: URL) throws {}

    static func ios(_ protection: DataProtection) -> FileProtectionType {
        switch protection {
        case .complete: .complete
        case .completeUnlessOpen: .completeUnlessOpen
        case .completeUntilFirstUserAuthentication: .completeUntilFirstUserAuthentication
        case .none: .none
        }
    }
}

/// Her eyes' words as they stream in (on the look's own thread), read once the look returns.
final class LookWords: @unchecked Sendable {
    private let lock = NSLock()
    private var pieces: [String] = []
    func add(_ piece: String) { lock.lock(); pieces.append(piece); lock.unlock() }
    var text: String { lock.lock(); defer { lock.unlock() }; return pieces.joined() }
}

/// Her turn as her session kept it: set when her turn ends (on its own task), read once her reply has gone out.
final class HerTurnEnding: @unchecked Sendable {
    private let lock = NSLock()
    private var _kept: BrainKeptTurn?
    private var _cut = false
    private var _forgot: ForgetSaid?
    /// A spoken Forget's outcome (BrainPhoneTurnResult.forgot).
    var forgot: ForgetSaid? {
        get { lock.lock(); defer { lock.unlock() }; return _forgot }
        set { lock.lock(); _forgot = newValue; lock.unlock() }
    }
    var kept: BrainKeptTurn? {
        get { lock.lock(); defer { lock.unlock() }; return _kept }
        set { lock.lock(); _kept = newValue; lock.unlock() }
    }
    /// crash-hunt stall step 2: her mind's bound cut this reply (MindCut.wasCut on her session's events).
    var cut: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _cut }
        set { lock.lock(); _cut = newValue; lock.unlock() }
    }
}

#if canImport(MindLlama)
import MindLlama
import Observation
import os
import UIKit

@MainActor
@Observable
final class PhoneHerMind {
    static let shared = PhoneHerMind()

    /// Her turn, once her mind is made; nil until her GGUF is ready (Lite answers on the iPhone meanwhile).
    private(set) var turn: BrainPhoneTurn?
    @ObservationIgnored private var mind: PhoneMind?
    /// The mind her eyes are looking with now (stopLook cuts it).
    @ObservationIgnored private var looking: PhoneMind?
    @ObservationIgnored private var store: MemoryStore?
    /// Her learn call (BrainLearner, brain.py `_learn`): after a Talk's reply has gone out, in a quiet moment.
    @ObservationIgnored private(set) var learner: BrainLearner?
    private static let log = Logger(subsystem: "amika.phone", category: "her-mind")

    private init() {}

    var ready: Bool { turn != nil }
    /// Her fixed prefix as a request of one token (BrainPersona.primeRequest), for MindGovernor.prime after a load
    /// ahead (D-27836); nil until her mind is made, and made again with her character.
    @ObservationIgnored private(set) var primeRequest: MindRequest?
    /// Crash-hunt breaker (MindGovernor.stuck): a reply of hers told to stop still holds her engine; her turns go to
    /// the next rung until it leaves, rather than each waiting behind it for its whole bound.
    var engineStuck: Bool { mind?.governor.stuck ?? false }
    /// Her open memory, for Keep her memory's export (KeepMemoryViews.swift): one connection, not two.
    var openStore: MemoryStore? { store }
    @ObservationIgnored private var lettingGo = false
    /// Delete All's wipe is running (42-1): nothing of her is made again until it has ended.
    @ObservationIgnored private var wiping = false
    /// How many imports have let her memory go since launch: a turn that saw another count at its start and got no
    /// word from her was dropped by an import (PhoneModel.answerOnIPhone, KeepMemoryWords.turnDuringImport).
    @ObservationIgnored private(set) var imports = 0

    /// Keep her memory's import (PhoneMemoryKeeper.replace): her memory is let go before it is replaced, so nothing
    /// she holds in RAM (her name for them, her history, recall's caches, her learn queue) outlives it. Her turn in
    /// flight finishes first, on the memory that was there (finish, not stop: the import then replaces what it kept);
    /// a turn that comes after finds her memory closed and is not hers to answer (BrainPhoneTurn.memoryClosed, as at
    /// Delete All); what waits for her learn call is dropped (learned into the imported memory it would mix the two).
    /// Lite answers until `takeBack`.
    func letGo() async {
        lettingGo = true
        imports += 1
        let old = turn
        turn = nil
        await old?.settled()
        let learner = learner
        self.learner = nil
        await learner?.wipe()
        store?.close()
        store = nil
    }

    /// After the import, or when it failed: her turn, her learner and her memory made again from the rows now there.
    /// SOUL.md changed (a Save, Undo or Reset): her turn is made again from the new soul at the next prepare; her
    /// model stays loaded (only her prompt's prefix is read again).
    func soulChanged() {
        guard !wiping else { return }
        turn = nil
        prepareIfReady()
    }

    func takeBack() {
        lettingGo = false
        prepareIfReady()
    }

    /// Settings > Her mind changed (mind-up): her turn in flight finishes on the model it began on; then her learner
    /// pauses (what waits for its learn call stays in its file, and the next learner reads it) and the model goes, so
    /// two never sit in memory together. The chosen mind is made at once if its file is here and checked, else after
    /// its download. Her memory stays open.
    func mindChanged() async {
        guard !wiping else { return }
        let old = turn
        turn = nil
        await old?.settled()
        let learner = learner
        self.learner = nil
        await learner?.pause()
        releaseMind()
        prepareIfReady()
    }

    /// Her model goes now (review-63): unloaded before the next mind's governor reads the memory free, not when the
    /// last task holding the old governor ends. A learn call still inside it keeps it until it ends (release is false).
    private func releaseMind() {
        if let mind, !mind.governor.release() { Self.log.notice("her mind: old model busy, it goes when its call ends") }
        PhonePocket.shared.attachMind(nil)
        mind = nil
    }

    /// Makes her mind if her model file is there and checked and it is not made yet. Cheap when it is: called before
    /// each turn and when the download ends.
    func prepareIfReady() {
        // 42-1: never while Delete All runs (`wiping`), nor before one the app was killed in has finished: her mind is
        // not made again on the memory being deleted.
        guard turn == nil, !lettingGo, !wiping, !DeleteAll.Unfinished.pending(.standard), let file = MindDownload.shared.file, let sha = MindDownload.shared.mind?.files.first?.sha256 else { return }
        // crash-hunt: the app died inside her mind's work on the CPU too, on this build: her mind stays off until the
        // next build; Lite, the Mac or the fixed line answers, and the crisis card needs no mind (R-022).
        guard PhoneMind.crashGuard.rung != .off else { return Self.log.error("her mind: off on this build after crashes") }
        // crash-shield: in Safe Mode her mind is not started (Lite, the Mac or Safe Mode's line answers; crisis works).
        guard AppCrashShield.allows(.mind) else { return Self.log.notice("her mind: resting in Safe Mode") }
        // her character from SOUL.md (PhoneSoul): the bundled persona until the person changes it
        guard let persona = PhoneSoul.persona() ?? (try? BrainPersona.bundled(.main)) else { return Self.log.error("her mind: no persona in the app") }
        // Before his first unlock since the phone started: her memory is shut. Lite answers; the next turn retries.
        guard let store = memory() else { return Self.log.error("her mind: memory store not opened") }  // never his words or a path
        // The memory guard (mind-up, review-63) is not here: making her mind loads nothing. Her governor asks it before
        // every load of the file (PhoneMind's loadCheck): the first reply, and each reload after an idle unload.
        let mind = mind ?? PhoneMind(model: PhoneMind.Model(path: file.path, sha256: sha))
        self.mind = mind
        primeRequest = persona.primeRequest()
        PhonePocket.shared.attachMind(mind.governor)
        let model = BrainMindModel(mind.governor, prefixCount: persona.prefixMessages) { @Sendable messages, prefix in
            MindRequest(messages: messages.map { MindMessage(role: $0.role, content: $0.content) }, prefixCount: prefix,
                        sampling: .her(seed: UInt32.random(in: 0...UInt32.max)))
        }
        self.store = store
        // What waited for her learn call before a suspension or a relaunch is in her memory folder (item 15).
        let learner = BrainLearner(mind: MindGovernorLearnMind(mind.governor), store: store,
                                   file: LearnQueueFile(folder: PhoneMemoryFiles.folder()), learnsHisWords: Self.learnsHisWords)
        self.learner = learner
        // The "She learned" card in Chat (MemoryViews.swift): what a turn kept, after its learn call.
        Task { await learner.setOnKept { card in Task { @MainActor in MemoryLearnedCards.shared.add(card) } } }
        // a crisis verdict that takes a turn back takes its card with it (memory-see MS-4)
        Task { await learner.setOnTakenBack { ids in Task { @MainActor in MemoryLearnedCards.shared.takenBack(ids) } } }
        watchForeground()
        // Made for a Watch turn in the background: it waits for the foreground.
        let inFront = UIApplication.shared.applicationState == .active
        Task { if inFront { await learner.resume() } else { await learner.pause() } }
        // A prompt over her context is asked again with less history (review fable-app item 13), not dropped.
        // crash-hunt stall step 2: a reply with no first token, or no new one, within her bound is cut (MindBound).
        let bounded = BoundedBrainModel(model, bound: MindBound.onDevice)
        let fitting = BrainFittingModel(bounded, prefixCount: persona.prefixMessages)
        // bar-fix: a turn marker or a line of her prompt ends her reply there, before Chat, her voice and her memory.
        let hers = ReplyStopModel(fitting, stop: ReplyStop(persona: persona), careEpisode: { SpeaksFirstPhone.book.startedEpisode(at: Date()) })
        // Round 10: his words are learned from by her learner once the turn's verdict is final (a flagged turn
        // teaches her nothing, also when the flag came after her keep).
        turn = BrainOnIPhone.turn(persona: persona, store: store, model: hers, screen: PhoneCrisisScreen.shared,
                                  learnsAtKeep: false) { @Sendable in
            BrainClock.at(Date(), timeZone: .current)
        }
        Self.log.info("her mind: ready")
    }

    /// Her checkup (PhoneCheckup): her model alone, once her file is there and checked; nil otherwise. The checkup
    /// asks it directly, never her turn, her memory, her learner or her history (docs/briefs/checkup.md item 3).
    func mindForCheckup() -> PhoneMind? {
        // Her turn and learner, if this is the first to make them, are made outside the checkup's seal: the Task {}
        // that resumes her learner would carry it, and her real learn queue would be asked and its facts refused
        // (review B1; BrainLearner also leaves its queue alone when sealed). Only the checkup's own work is sealed.
        CheckupSeal.$active.withValue(false) { prepareIfReady() }
        return mind
    }

    /// Her memory, opened once and shared by her turn and the memory screen (MemoryViews.swift): two connections
    /// would each keep their own index of the facts, and a Forget on one would not reach the other's recall.
    func memory() -> MemoryStore? {
        if let store { return store }
        guard !lettingGo else { return nil }  // an import is replacing her memory (letGo): not opened beside it
        guard !wiping else { return nil }  // Delete All: the memory screen does not open her files while they go
        do {
            store = try HerMemoryFiles.open(folder: PhoneMemoryFiles.folder(), files: PhoneProtectedFolders(), reprotectFailed: {
                Self.log.error("her mind: memory folder's protection not set again")  // never a path; the store still opens
            })
        } catch {
            Self.log.error("her mind: memory store not opened")  // never his words or a path
        }
        if let store { PhoneForget.listen(store) }  // memory-see: every Forget reaches Chat, her history, the queue
        return store
    }

    @ObservationIgnored private var watching: [NSObjectProtocol] = []

    /// Her learn call runs in the foreground only (the GPU is not hers in the background): leaving it stops a call
    /// with its retry unspent, the exchange waiting on disk; coming back asks what waits after the quiet.
    private func watchForeground() {
        guard watching.isEmpty else { return }
        let center = NotificationCenter.default
        watching = [
            center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { @Sendable _ in
                Task { @MainActor in await PhoneHerMind.shared.learner?.pause() }
            },
            center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { @Sendable _ in
                Task { @MainActor in await PhoneHerMind.shared.learner?.resume() }
            },
        ]
    }

    /// He is talking (any turn, typed, spoken or from the Watch): her learn call stops, nothing of it is stored.
    func heard() async {
        guard let learner else { return }
        _ = await Deadline.value(within: AwaitBound.learnerNote) { () async -> Bool? in await learner.turnStarted(); return true }  // review-62
    }

    /// Her Talk's reply has gone out: the turn her session kept is learned from later, unless the crisis screen
    /// flagged it (BrainLearner.turnEnded).
    func replied(_ kept: BrainKeptTurn?, verdict: CareNotice?) async {
        guard let learner else { return }
        // review-62: the turn's end never waits for good on her memory's write; it goes on behind the turn.
        _ = await Deadline.value(within: AwaitBound.learnerKeep) { () async -> Bool? in await learner.turnEnded(kept, verdict: verdict); return true }
    }

    /// Round 10: the Watch's Stop came after her turn ended here; her session cut it to `kept` (nil: forgotten). Her
    /// learn call gets only that (BrainLearner.heardCut).
    func heardCut(_ turnId: String, kept: BrainKeptTurn?) async {
        await learner?.heardCut(turnId, kept: kept)
    }

    /// crisis-late (D-67001): turn `turnId` was flagged after it went on (its 2 s wait, or the reply's second read):
    /// her learner learns nothing of it and takes back what it taught her (BrainLearner.flaggedLate).
    func flaggedLate(_ turnId: String, _ care: CareNotice) async {
        await learner?.flaggedLate(turnId, turnOnly: !care.startsEpisode, fixedLine: care.answersWithTheFixedLine)
    }

    /// Share to Amika: the turn carries shared data in her context; only their own words are learned. Awaited before
    /// the turn runs: its exchange is marked withheld (BrainLearner.withhold), and the step its keep runs in the keep's
    /// own callback is returned (BrainLearner.withheldAtKeep: owed no more once kept, so an app kill queues nothing).
    func withhold(_ turnId: String) async -> @Sendable (String) -> Void {
        guard let learner, let store else { return { _ in } }
        await learner.withhold(turnId)
        return { turn in BrainLearner.withheldAtKeep(turn, store: store, learnsHisWords: Self.learnsHisWords) }
    }

    /// The app's keep does not run learn_from (MemoryStoreBrainMemory `learnsAtKeep` false): the learner learns his words.
    nonisolated static let learnsHisWords = true

    // MARK: Her eyes (docs/briefs/phone-look.md)

    /// What her mind holds in memory now (nil: not loaded): her eyes' memory check counts it as room.
    var residentBytes: Int64? { mind?.governor.residentBytes }

    /// Her eyes on `pixels`: the describe request (LookOnPhone.describeAsk) through her governor. Her words, nil when
    /// Stop cut it; throws a LookTrouble when she cannot look (no mind, no eyes, too little memory) and her engine's
    /// own error otherwise (LookTrouble.of reads it as a plain line). The picture is dropped when this returns.
    func look(_ pixels: LookPixels) async throws -> String? {
        prepareIfReady()
        guard let mind else { throw LookTrouble.noMind }
        guard MindDownload.shared.eyesFit else { throw LookTrouble.otherMind }  // mind-up's bigger mind has no eyes
        guard let eyes = MindDownload.shared.eyesFile else { throw LookTrouble.noEyes(bytes: MindDownload.shared.eyes?.bytes ?? 0) }
        if let trouble = LookMemory.trouble(availableBytes: PhonePocket.availableMemory(), residentBytes: mind.governor.residentBytes) {
            throw trouble
        }
        var sampling = MindSampling(temperature: 0, maxTokens: LookOnPhone.describeTokens)
        sampling.seed = 1
        let request = MindRequest(messages: [MindMessage(role: "user", content: MindLook.marker + "\n" + LookOnPhone.describeAsk)],
                                  prefixCount: 0, sampling: sampling, image: pixels)
        let words = LookWords()
        looking = mind
        defer { looking = nil }
        let (_, stop) = try await mind.look(request, projector: eyes.path) { piece in words.add(piece); return true }
        return stop == .stopped ? nil : words.text
    }

    /// Stop while she looks (Chat's Stop, Delete All): her eyes' reply ends at its next step.
    func stopLook() { looking?.stop() }

    /// Delete All: her memory of him goes (the store closed, then its files), and her turn with its history. Her mind
    /// (the model) stays loaded. Its weights hold nothing of his, but its state does: her persona carries his name and
    /// city, and the KV cache her last prompt. That goes with PhoneMindFiles.deleteAll, which PhoneModel's Delete All
    /// calls: the prefix files, and every mind alive forgets its prompt (phone-mind's MindGovernor.forget, review P-2).
    /// Round 38-C: the learner's wipe ends before her files go, so nothing of his is written back after them (its
    /// learn queue file was saved again when a call in flight ended between the files going and a wipe started on a
    /// task of its own; killed then, it stayed). Once its wipe has ended, nothing of the old learner writes: every
    /// write of a call in flight reads the epoch the wipe moved. Then the store closes and the files go.
    func wipe() async {
        wiping = true  // 42-1: for the whole wipe, prepareIfReady makes nothing
        defer { wiping = false }
        turn = nil
        let learner = learner
        let store = store
        self.learner = nil
        self.store = nil
        await learner?.wipe()  // what waits is dropped and its queue file removed; a call in flight stores nothing
        store?.close()
        releaseMind()  // Delete All puts her back on her current mind (MindDownload.wipe): the 12B's model is not reused
        MemoryLearnedCards.shared.clear()
        PhoneMemoryFiles.deleteAll()
    }

    /// her-messages step 5: her mind as a drafter of texts to the people they chose; nil when her mind is not made.
    /// `inFront`: the app is in front now (in the background she drafts only when her model is already loaded).
    func textDrafter(inFront: Bool) -> HerMessagesMindDraft? {
        mind.map { HerMessagesMindDraft($0.governor, inFront: { inFront }) }
    }
}

#else
/// Without llama.cpp linked there is no mind of hers here: Lite answers on the iPhone, as before.
@MainActor
final class PhoneHerMind {
    static let shared = PhoneHerMind()
    var turn: BrainPhoneTurn? { nil }
    var ready: Bool { false }
    var engineStuck: Bool { false }
    var learner: BrainLearner? { nil }
    private var store: MemoryStore?
    private var lettingGo = false
    /// The memory screen's connection, for Keep her memory too: one connection, not two (KeepMemoryViews).
    var openStore: MemoryStore? { store }
    var imports: Int { 0 }
    func letGo() async {
        lettingGo = true
        store?.close()
        store = nil
    }
    func soulChanged() {}  // no mind of hers here: nothing to make again

    func takeBack() { lettingGo = false }
    func mindChanged() async {}  // no mind of hers here to change
    func prepareIfReady() {}
    let primeRequest: MindRequest? = nil  // no mind of hers here: nothing to read ahead
    func textDrafter(inFront: Bool) -> HerMessagesMindDraft? { nil }
    func heard() async {}
    func replied(_ kept: BrainKeptTurn?, verdict: CareNotice?) async {}
    func heardCut(_ turnId: String, kept: BrainKeptTurn?) async {}
    func flaggedLate(_ turnId: String, _ care: CareNotice) async {}
    func withhold(_ turnId: String) async -> @Sendable (String) -> Void { { _ in } }
    var residentBytes: Int64? { nil }
    func look(_ pixels: LookPixels) async throws -> String? { throw LookTrouble.noMind }
    func stopLook() {}
    /// Her memory as the memory screen reads it (a Mac's import or an earlier build may have filled it).
    func memory() -> MemoryStore? {
        if store == nil, !lettingGo {
            store = try? HerMemoryFiles.open(folder: PhoneMemoryFiles.folder(), files: PhoneProtectedFolders(), reprotectFailed: {})
            if let store { PhoneForget.listen(store) }
        }
        return store
    }
    func wipe() async {
        store?.close()
        store = nil
        MemoryLearnedCards.shared.clear()
        PhoneMemoryFiles.deleteAll()
    }
}
#endif
