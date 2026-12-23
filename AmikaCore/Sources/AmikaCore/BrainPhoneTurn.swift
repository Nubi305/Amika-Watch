import Foundation

// One Talk on the phone, end to end, as the Bridge's /talk runs it (amika-watch-bridge bridge/app.py:130-140): his
// words are screened first, the context line is built with CRISIS_NOTE when the screen flags them and MEDICAL_NOTE for
// a medical question (BrainContextLine.build), then her turn runs (BrainSession). The card he is shown comes back with
// her reply. docs/briefs/phone-turn.md.

/// The crisis screen her turn asks before the model call (crisis-reach's on-device screen conforms to it). Its
/// verdict on his words alone: the card that is due, or nil. A verdict of kind "crisis" puts CRISIS_NOTE in her
/// context (openamika.py `build_context_line`), so her crisis care stays with him and names help (crisis_care.py);
/// her reply is never judged by it.
public protocol BrainCrisisScreen: AnyObject {
    func screen(_ text: String) async -> CareNotice?
}

/// The phrase backstop as a screen (backstop.py through CrisisBackstop): what the Bridge's /talk uses for CRISIS_NOTE
/// today. `cardEnabled`: his crisis-card switch (AmikaSettings.crisisCard); off, his words are not read.
public final class BrainPhraseScreen: BrainCrisisScreen {
    public let cardEnabled: Bool

    public init(cardEnabled: Bool = true) { self.cardEnabled = cardEnabled }

    public func screen(_ text: String) async -> CareNotice? { CrisisBackstop.care(forUserText: text, cardEnabled: cardEnabled) }
}

/// What one Talk gave: her turn, the line her context had, and the card (with the medical note) the app shows.
public struct BrainPhoneTurnResult: Sendable {
    public var turn: BrainTurnResult
    public var contextLine: String
    public var care: CareNotice?
    /// What came of a spoken Forget (`snapshots(closing:)`); nil: an ordinary turn.
    public var forgot: ForgetSaid?
}

public final class BrainPhoneTurn {
    public let session: BrainSession
    public let screen: BrainCrisisScreen

    /// Her turns one after another on `session` (B-4).
    let chain = BrainTurnChain()

    /// speaks-first: run on her turn chain as each turn of theirs begins, before their words reach her session (the app
    /// files there the lines of hers that have rung: SpeaksFirstBook.fileRung). Set once, before her first turn.
    public var hisTurnBegins: (@Sendable (BrainSession) -> Void)?

    /// care-after: whether turn `turnId` is in the care episode after a flagged one (SpeaksFirstBook.careEpisode(turn:at:)).
    /// Her memory is asked too (BrainMemory.inCare). Set once, before her first turn.
    public var inCare: (@Sendable (String) -> Bool)?

    /// care-after: the emergency number the help card shows ("" where it has none), said after the help line on a flagged
    /// turn (CareReply.emergency). nil: the card's own words with no number. Set once, before her first turn.
    public var emergency: (@Sendable () -> String)?

    /// care-after: whether she asks how they are on this turn (SpeaksFirstBook's ledger, `askDue`). nil: her memory
    /// says (BrainMemory.careAsks). Set once, before her first turn.
    public var careAsks: (@Sendable (String) -> Bool)?
    /// care-after: her reply to a turn of theirs, as she said it (SpeaksFirstBook.herReply). Set once.
    public var herReply: (@Sendable (String) -> Void)?

    public init(session: BrainSession, screen: BrainCrisisScreen) { (self.session, self.screen) = (session, screen) }

    /// What he heard of her reply `turnId`, when the app knows better than her stream did (the Watch played less):
    /// applied after her turn has ended on the session. Words he did not hear leave her history and memory.
    public func heard(_ turnId: String, words: Int) {
        let box = UncheckedBox(self)
        let asked = MemoryRules.turnEpoch ?? MemoryRules.forgets
        chain.then { await MemoryRules.forgettingAgainIfEmptied(since: asked) { () -> Void in box.value.session.heard(turnId, words: words) } }
    }

    /// The same cut, for the app once the relay ended (a Stop while she still spoke a reply her model had finished):
    /// her turn as he heard it once it is cut, nil when nothing of it stays (D-2: her learn call gets only that).
    /// `words` nil: a Watch that sends no count (an older build) stopped it: her first sentence is kept (round 10).
    /// It runs on its caller's executor (nonisolated(nonsending)): the app calls it on the main actor with her turn
    /// held there, which a plain nonisolated async call would send off it (compile run 47566985901, Swift 6).
    nonisolated(nonsending)
    public func heardKept(_ turnId: String, words: Int?) async -> BrainKeptTurn? {
        let box = UncheckedBox(self)
        let kept = HeardKept()
        await chain.then {
            let session = box.value.session
            let what = session.heard(turnId, words: words ?? session.firstSentenceWords(turnId))
            kept.set(what == .dropped ? nil : box.value.session.kept(turnId))
        }.value
        return kept.value
    }

    /// Message E: her words of turn `turnId` were taken back by a flag: her history and her memory keep the care line she
    /// said instead, so the mind's own words cannot come back in her next prompt.
    public func saidInstead(_ turnId: String, _ line: String) {
        let box = UncheckedBox(self)
        chain.then { box.value.session.said(turnId, instead: line, tone: BrainCrisisCare.stay.tone) }
    }

    /// memory-see: a Forget (the screen's or "Forget that") took these turns: her history loses them after the turn
    /// that is running, in order with her turns (BrainSession.forget).
    public func forget(_ gone: MemoryForgotten) {
        let box = UncheckedBox(self)
        chain.then { box.value.session.forget(gone) }
    }

    /// Her memory was closed (Delete All) since this turn object was made: a turn still waiting is not hers to answer.
    var memoryClosed: Bool { (session.memory as? MemoryStoreBrainMemory)?.store.isClosed ?? false }

    /// Every turn and cut queued so far has run. On its caller's executor (the app awaits it on the main actor with
    /// her turn held there; see heardKept).
    nonisolated(nonsending)
    public func settled() async { await chain.settled() }

    /// `includeHealth`: his Health Context switch. `extra`: the day parts (`BrainContextLine.dayParts`).
    /// `medicalQuestion`: nil asks `MedicalRule.isMedical` of his words, as /talk does.
    public func talk(_ text: String, context: BrainTalkContext, includeHealth: Bool = false, extra: [String] = [],
                     medicalQuestion: Bool? = nil, turnId: String = UUID().uuidString,
                     listener: ((BrainEvent) -> Void)? = nil) async -> BrainPhoneTurnResult {
        await talk(text, verdict: await screen.screen(text), context: context, includeHealth: includeHealth, extra: extra,
                   medicalQuestion: medicalQuestion, turnId: turnId, listener: listener)
    }

    /// The same Talk with the screen's verdict already made: the phone screens once per turn, before the hands and her
    /// brain, and gives both the one verdict (a flagged turn books nothing; she answers with CRISIS_NOTE).
    public func talk(_ text: String, verdict care: CareNotice?, context: BrainTalkContext, includeHealth: Bool = false,
                     extra: [String] = [], medicalQuestion: Bool? = nil, turnId: String = UUID().uuidString,
                     listener: ((BrainEvent) -> Void)? = nil) async -> BrainPhoneTurnResult {
        // Delete All (or a store closed, a memory warning) since this turn was asked: what its gates stem is not kept
        // (MemoryRules.turnEpoch), and the caches are emptied again when it ends (review fable-core rounds 5 and 7).
        let asked = MemoryRules.turnEpoch ?? MemoryRules.forgets
        chain.yieldAside()  // speaks-first: a line she writes ahead gives way to them
        return await MemoryRules.forgettingAgainIfEmptied(since: asked) {
            hisTurnBegins?(session)
            let medical = medicalQuestion ?? MedicalRule.isMedical(text)
            // D-27848: the screen's verdict goes to her brain as a value; the note in her line is only for her mind to read
            let flagged = care?.kind == "crisis"
            let line = BrainContextLine.build(context, includeHealth: includeHealth, extra: extra, medicalQuestion: medical,
                                              crisis: flagged)
            let turn = await session.turn(text, context: line, crisis: flagged, turnId: turnId, inCare: inCare?(turnId) ?? false,
                                          careAsks: careAsks?(turnId), emergency: emergency?() ?? "",
                                          turnOnly: care?.startsEpisode == false, fixedLine: care?.answersWithTheFixedLine ?? true,
                                          listener: listener)
            if let said = turn.kept?.reply { herReply?(said) }
            return BrainPhoneTurnResult(turn: turn, contextLine: line, care: medical ? CrisisBackstop.withMedicalNote(care) : care)
        }
    }
}

private final class HeardKept: @unchecked Sendable {
    private let lock = NSLock()
    private var turn: BrainKeptTurn?
    var value: BrainKeptTurn? { lock.lock(); defer { lock.unlock() }; return turn }
    func set(_ t: BrainKeptTurn?) { lock.lock(); turn = t; lock.unlock() }
}
