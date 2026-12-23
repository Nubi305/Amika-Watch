// The iPhone as her mind for live turns (docs/PHONE_BRAIN.md, decision D-70). Written on Linux; compiled and judged
// by the macOS CI (D-07). Everything that decides is AmikaCore's BrainChoice.swift (tested on Linux): who answers,
// her memory here, the stream, her rules, the label, the speed memory and the probe. This file keeps that state on
// the iPhone and calls Apple's on-device model (Foundation Models, free and on device: R-001).
// The on-device model runs on no CI runner and no simulator: nothing here has been measured on an iPhone.
import Foundation
import Observation
import AmikaCore
#if canImport(FoundationModels)
import FoundationModels
#endif

@MainActor
@Observable
final class PhoneBrain {
    static let shared = PhoneBrain()

    /// Settings > Her mind.
    private(set) var setting: BrainSetting
    /// The last turns of each mind (the Lab shows them; presence reads them too).
    private(set) var speed: BrainSpeed
    /// His core facts from the last good recall, for when the Mac is away.
    private(set) var cache: PhoneMemoryCache
    /// Turns answered here, waiting to be filed in her brain on the Mac.
    private(set) var outbox: PhoneTurnOutbox
    /// When the Bridge's probe was last asked (whatever came of it).
    private(set) var lastProbeAt: TimeInterval?

    /// His messages on this path, per session, oldest first: what the honesty rule reads for a role-play.
    @ObservationIgnored private var said: [String: [String]] = [:]
    @ObservationIgnored private var clocks: [String: BrainTurnClock] = [:]
    @ObservationIgnored private var uploading = false
    @ObservationIgnored private var probing = false
    @ObservationIgnored private var wipes = 0
    /// Delete All during a turn: nothing of that turn is filed after it (review fable-app item 12).
    @ObservationIgnored private var fence = WipeFence()
    @ObservationIgnored private var budget = LiteBudget()
    /// His last turn was about mail: "send it" next is mail too (MacNeed.of afterMail, D-422).
    @ObservationIgnored private var mailTurns = MailTurnMemory()
    #if canImport(FoundationModels)
    @ObservationIgnored private var held = HeldSession<LanguageModelSession>()
    #endif

    private init() {
        let defaults = UserDefaults.standard
        setting = BrainSetting(rawValue: defaults.string(forKey: BrainSetting.storageKey) ?? "") ?? .auto
        speed = BrainSpeed.decoded(defaults.data(forKey: BrainSpeed.storageKey))
        // His facts and his turns: in files out of backups (PhonePrivateFiles), moved once from UserDefaults.
        cache = PhonePrivateFiles.read(PrivateFiles.memoryCache, migrating: PhoneMemoryCache.storageKey)
            .flatMap { try? JSONDecoder().decode(PhoneMemoryCache.self, from: $0) } ?? PhoneMemoryCache()
        // Older than a week, or queued by an older build with no Mac set up: gone (Chat and her memory keep the turns).
        let opened = PhoneTurnOutbox.opened(PhonePrivateFiles.read(PrivateFiles.outbox, migrating: PhoneTurnOutbox.storageKey),
                                            macSetUp: Self.macSetUp)
        outbox = opened.outbox
        if opened.cleared { PhonePrivateFiles.write(PrivateFiles.outbox, nil) }
    }

    // MARK: - the choice

    func set(_ new: BrainSetting) {
        setting = new
        UserDefaults.standard.set(new.rawValue, forKey: BrainSetting.storageKey)
    }

    /// What only the Mac has for his words, with his turn before it (MailTurnMemory).
    func need(_ text: String?) -> MacNeed? {
        text.flatMap { MacNeed.of($0, afterMail: mailTurns.afterMail(now: Date().timeIntervalSince1970), policy: PhoneSoul.policy()) }
    }

    /// His turn's words are decided: whether it was about mail is kept for the next one.
    func decided(_ text: String) { mailTurns.saw(need(text), at: Date().timeIntervalSince1970) }

    func choose(text: String?, iPhoneAvailable: Bool, macAway: Bool) -> BrainChoice {
        BrainChoice.decide(setting: setting, need: need(text), iPhoneAvailable: iPhoneAvailable, macAway: macAway,
                           speed: speed, now: Date().timeIntervalSince1970)
    }

    /// Who answers this turn: her own mind once it is on this iPhone, else Lite or the Mac (AmikaCore TurnAnswerer).
    func answerer(text: String?, herMindReady: Bool, liteAvailable: Bool, macAway: Bool) -> TurnAnswerer {
        TurnAnswerer.decide(setting: setting, need: need(text), herMindReady: herMindReady, liteAvailable: liteAvailable,
                            macAway: macAway, speed: speed, now: Date().timeIntervalSince1970)
    }

    // MARK: - the stopwatch (one per turn, either mind)

    /// His message is whole: the turn's clock starts.
    func started(_ id: String, brain: BrainKind) {
        fence.start(id)
        clocks[id] = BrainTurnClock(brain: brain, startedAt: Date().timeIntervalSince1970)
        if clocks.count > 8, let oldest = clocks.min(by: { $0.value.startedAt < $1.value.startedAt })?.key { clocks[oldest] = nil }
    }

    /// Each talk_reply message of the turn: her first words and her first sound stop the clock.
    func heard(_ id: String, _ chunk: TalkReplyChunk) {
        guard var clock = clocks[id] else { return }
        let now = Date().timeIntervalSince1970
        if !chunk.textChunk.isEmpty, chunk.error.isEmpty { clock.word(at: now) }
        if chunk.audioChunk != nil { clock.sound(at: now) }
        clocks[id] = clock
    }

    /// The turn ended: its times go into the speed memory (a turn with no word of hers is not a speed).
    func ended(_ id: String) {
        guard let clock = clocks.removeValue(forKey: id), let sample = clock.sample else { return }
        speed.record(clock.brain, sample)
        saveSpeed()
    }

    /// This turn's clock is dropped: what it would measure is not her mind's speed (MacAway's fixed line).
    func untimed(_ id: String) { clocks[id] = nil }

    private func saveSpeed() { UserDefaults.standard.set(speed.encoded, forKey: BrainSpeed.storageKey) }

    // MARK: - her memory here

    /// What she remembers for `text`: her brain's recall through the Bridge within 300 ms, else his cached core facts.
    func memory(for text: String, client: BridgeClient?) async -> (PhoneMemory, BrainRecall?) {
        var recall: BrainRecall?
        if let client {
            recall = await Deadline.value(within: PhoneMemoryCache.recallBudget) { try? await client.brainRecall(text) }
        }
        if let recall, cache.update(from: recall, now: Date().timeIntervalSince1970) {
            PhonePrivateFiles.write(PrivateFiles.memoryCache, try? JSONEncoder().encode(cache))
        }
        return (PhoneMemory.forTurn(recall: recall, cache: cache), recall)
    }

    func earlier(_ sessionId: String) -> [String] { said[sessionId] ?? [] }

    func remember(_ text: String, sessionId: String) {
        said[sessionId, default: []].append(text)
        if said[sessionId]!.count > Honesty.rolePlayTurns { said[sessionId]!.removeFirst() }
        if said.count > 8, let any = said.keys.first(where: { $0 != sessionId }) { said[any] = nil }
    }

    // MARK: - the model

    /// The model's reply as it grows. Fails (throws) on a refusal or an error: the turn then goes to the Mac.
    func snapshots(for text: String, sessionId: String, persona: PersonaSummary, context: LiteContext,
                   memory: PhoneMemory, onCut: @escaping @Sendable () -> Void) -> AsyncThrowingStream<String, Error> {
        #if canImport(FoundationModels)
        let fresh = budget.beginTurn(sessionId: sessionId, now: Date().timeIntervalSince1970)
        if fresh || held.current == nil {
            held.hold(LanguageModelSession(instructions: PhonePrompt.build(persona: persona, context: context)))
        }
        guard let session = held.current else { return AsyncThrowingStream { $0.finish(throwing: LiteError.failed) } }
        let prompt = PhonePrompt.turn(text, time: context.time, memory: memory)
        let options = GenerationOptions(sampling: nil, temperature: nil, maximumResponseTokens: LiteBudget.maxReplyTokens)
        let used = ObjectIdentifier(session)  // a hung reply that ends during a later turn never drops that turn's session
        let (stream, output) = AsyncThrowingStream<String, Error>.makeStream()
        let task = Task { @MainActor [weak self] in
            do {
                for try await snapshot in session.streamResponse(to: prompt, options: options) {
                    output.yield(snapshot.content)
                }
                output.finish()
            } catch {
                self?.letGo(used)  // a refused, full or broken session is never reused
                output.finish(throwing: error)
            }
        }
        output.onTermination = { @Sendable [weak self] reason in
            task.cancel()
            // cut or stopped: the session may still be answering, and one that is takes no new prompt
            if case .cancelled = reason { Task { @MainActor in self?.letGo(used) } }
        }
        return MindBound.apple.stream(stream, onCut: onCut)  // crash-hunt: a model that never answers must not hold the turn for good
        #else
        return AsyncThrowingStream { $0.finish(throwing: LiteError.unavailable(.unknown)) }
        #endif
    }

    #if canImport(FoundationModels)
    private func letGo(_ used: ObjectIdentifier) {
        held.letGo(used)
    }
    #endif

    // MARK: - filing the turn in her brain

    /// False when Delete All (or Delete Lite Data) came after this turn began: nothing of it is kept.
    func current(_ id: String) -> Bool { fence.current(id) }

    /// A chunk of turn `id` goes out only while the turn is current (WipeFence.forward).
    func forward<T>(_ id: String, _ item: T, _ send: (T) -> Void) { fence.forward(id, item, send) }

    /// A Mac was set up on this iPhone (or a UI test's stand-in Bridge is).
    private static var macSetUp: Bool {
        PhoneWiring.uiTestBridge != nil || BridgePairing.isSetUp(saved: UserDefaults.standard.string(forKey: "amika.bridgeURL"))
    }

    /// Waits for the Mac; with none set up it is not queued.
    func file(_ turn: PhoneTurn) {
        guard fence.current(turn.turnId) else { return }  // a turn in flight at Delete All files nothing after it
        guard outbox.file(turn, macSetUp: Self.macSetUp) else { return }
        saveOutbox()
    }

    /// Message E: what waits for the Mac says what she said in the end, not words a flag took back.
    func replace(turnId: String, amika: String) {
        if outbox.replace(turnId: turnId, amika: amika) { saveOutbox() }
    }

    private func saveOutbox() { PhonePrivateFiles.write(PrivateFiles.outbox, outbox.isEmpty ? nil : try? JSONEncoder().encode(outbox)) }

    /// Sends what waits (POST /brain/turns). Her brain away: everything stays for the next try.
    func upload(client: BridgeClient?) async {
        guard let client, !uploading, !outbox.isEmpty else { return }
        uploading = true
        defer { uploading = false }
        let wipesBefore = wipes
        outbox.prune()
        let turns = outbox.drain()
        saveOutbox()
        let filed = try? await client.fileBrainTurns(turns)
        guard wipes == wipesBefore else { return }  // Delete All came meanwhile: these turns are gone
        let goneMeanwhile = forgotUploading
        forgotUploading = []
        if filed == nil {
            outbox.restore(turns)
            for gone in goneMeanwhile { outbox.forget(gone) }  // a Forget came while they were on their way
            saveOutbox()
        }
    }

    var uploadInFlight: Bool { uploading }
    private var forgotUploading: [MemoryForgotten] = []

    // MARK: - the probe

    /// Her brain's first token on the Mac for a fixed short prompt (POST /brain/probe), at most every 30 minutes.
    func probeIfDue(client: BridgeClient?, macReachable: Bool, talking: Bool) async {
        let now = Date().timeIntervalSince1970
        guard let client, !probing,
              BrainProbe.due(setting: setting, macReachable: macReachable, talking: talking, lastAskedAt: lastProbeAt, now: now) else { return }
        probing = true
        defer { probing = false }
        lastProbeAt = now
        let wipesBefore = wipes
        guard let result = try? await client.brainProbe(), result.probed, let ms = result.firstWordMs, wipes == wipesBefore else { return }
        speed.record(.mac, firstWordMs: ms, at: now, probe: true)
        saveSpeed()
    }

    // MARK: - Delete All, Delete Lite Data

    /// Everything this path keeps about him: his cached facts, the turns waiting, the speed memory, his messages.
    /// memory-see: a Forget takes its turns from the outbox for the Mac, its facts from the cached core facts, and its
    /// words from the honesty rule's list (PhoneForget).
    func forget(_ gone: MemoryForgotten) {
        if uploading { forgotUploading.append(gone) }
        if outbox.forget(gone) > 0 { saveOutbox() }
        if cache.forget(where: { gone.took($0) || gone.reaches(text: $0, at: Date().timeIntervalSince1970) }) {
            PhonePrivateFiles.write(PrivateFiles.memoryCache, try? JSONEncoder().encode(cache))
        }
        said = said.mapValues { texts in texts.filter { !gone.took($0) && !gone.needles.matches($0) && !gone.reaches(text: $0, at: Date().timeIntervalSince1970) } }
    }

    /// `settingToo`: Delete All (the setting goes back to Auto, as every setting goes back to its default).
    func wipe(settingToo: Bool = false) {
        wipes += 1
        fence.wipe()
        cache.wipe()
        outbox.wipe()
        speed.wipe()
        said = [:]
        clocks = [:]
        lastProbeAt = nil
        budget = LiteBudget()
        mailTurns.wipe()
        #if canImport(FoundationModels)
        held.hold(nil)
        #endif
        let defaults = UserDefaults.standard
        for key in [PhoneMemoryCache.storageKey, PhoneTurnOutbox.storageKey, BrainSpeed.storageKey] { defaults.removeObject(forKey: key) }
        for name in [PrivateFiles.memoryCache, PrivateFiles.outbox] { PhonePrivateFiles.file(name).remove() }
        if settingToo {
            setting = .auto
            defaults.removeObject(forKey: BrainSetting.storageKey)
        }
    }
}
