import Foundation

// Her turn's memory on her MemoryStore (the lead's decision): one BrainMemory for the character eval (AmikaPhoneTurnKit)
// and the app, so what the eval scores is what the phone runs. brain.py's side: `_archive` (add the turn; for a Talk,
// learn what their words state and take the name they give), `recall` and `recent_turns` on memory.py.

/// BrainSession's memory over a MemoryStore, as brain.py uses memory.py.
public final class MemoryStoreBrainMemory: BrainMemory {
    public let store: MemoryStore
    /// brain.py `_archive` learns from his words at the keep (true: the eval, parity). The app passes false (round 10):
    /// his words are learned from once the turn's crisis verdict is final (BrainLearner.turnEnded, `learnsHisWords`),
    /// so a turn flagged after its keep (the Bridge's card) has written nothing to take back.
    public let learnsAtKeep: Bool

    public init(store: MemoryStore, learnsAtKeep: Bool = true) { (self.store, self.learnsAtKeep) = (store, learnsAtKeep) }

    /// memory.py `recall`, skipping the turns already in her history. A store that cannot be read gives nothing to
    /// recall: she still answers from this session.
    public func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool) -> BrainRecalled {
        recall(text, maxTurns: maxTurns, note: note, mark: mark, calm: true)
    }

    /// `calm` false: a turn the crisis screen flagged (memory.py `recall`, `calm`).
    public func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool, calm: Bool) -> BrainRecalled {
        guard let found = try? store.recall(text, skipRecent: maxTurns, note: note, mark: mark, calm: calm) else { return BrainRecalled() }
        return BrainRecalled(block: found.block(), followUp: found.followUp)
    }

    /// Meaning's proposer (docs/MEANING.md, the wiring): nil, no proposals, is today's recall. The app sets it.
    public var proposer: (@Sendable (String, Duration) async -> [MemoryProposal])?

    public func proposals(for text: String, within: Duration) async -> [MemoryProposal] {
        await proposer?(text, within) ?? []
    }

    public func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool, proposed: [MemoryProposal]) -> BrainRecalled {
        guard let found = try? store.recall(text, skipRecent: maxTurns, note: note, mark: mark, proposed: proposed) else {
            return BrainRecalled()
        }
        return BrainRecalled(block: found.block(), followUp: found.followUp)
    }

    /// memory.py `recent_turns`, oldest first.
    public func recentTurns(_ maxTurns: Int) -> [BrainKeptTurn] {
        ((try? store.recentTurns(maxTurns)) ?? []).map {
            BrainKeptTurn(turnId: $0.turnId, text: $0.userText, reply: $0.replyText, raw: $0.replyRaw, kind: $0.kind)
        }
    }

    /// brain.py `_archive`: a full disk must not take her voice away, so a failed write keeps nothing and states no
    /// name, as there.
    public func keep(_ turn: BrainKeptTurn) -> String { keep(turn, flagged: false) }

    /// Round 10: a turn the crisis screen flagged keeps his words and teaches her nothing (`learn_from` is not run).
    public func keep(_ turn: BrainKeptTurn, flagged: Bool) -> String {
        (try? keepOrThrow(turn, flagged: flagged, learns: learnsAtKeep)) ?? ""
    }

    /// care-after: a turn of the care episode is kept too, and teaches her nothing.
    public func keep(_ turn: BrainKeptTurn, flagged: Bool, care: Bool) -> String {
        (try? keepOrThrow(turn, flagged: flagged, care: care, learns: learnsAtKeep)) ?? ""
    }

    /// A turn only a model flagged (CareNotice.answersWithTheFixedLine): kept, and nothing learned; the learner's end takes
    /// back what the turn before it taught (BrainLearner.turnEnded).
    public func keep(ownWords turn: BrainKeptTurn) { _ = try? keepOrThrow(turn, ownWords: true) }

    /// memory.py `care_until`: is a care episode on now?
    public func inCare() -> Bool { store.careUntil() != nil }

    /// speaks-up (D-27851): the dated things of today and tomorrow and an open thread, for her context.
    public func bearsToday(_ said: String) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = store.zone
        return SpeaksUpToday.block(store, now: Date(timeIntervalSince1970: store.clock()), calendar: calendar, said: said)
    }

    /// memory.py `care_asks`: is this the turn on which she asks how they are?
    public func careAsks() -> Bool { store.careAsks() }

    /// memory.py `flag_turn`, before her mind answers: a reply cut off or failed still leaves the episode on.
    public func flag(_ turnId: String, turnOnly: Bool) { _ = try? store.flagTurn(turnId: turnId, turnOnly: turnOnly) }

    /// memory.py `cut_turn` (barge-in, Stop): a failed write keeps the whole reply, as brain.py logs and goes on.
    public func cut(_ turnId: String, reply: String, raw: String) { try? store.cutTurn(turnId: turnId, replyText: reply, replyRaw: raw) }

    /// memory.py `drop_turn`.
    public func drop(_ turnId: String) { try? store.dropTurn(turnId: turnId) }

    /// brain.py `_archive`'s writes, their failure thrown: `add_turn`; for a Talk, `learn_from` their words; the name they
    /// stated (`stated_name`, "" when none). `at`: the store's time for the turn (its clock's now when nil).
    /// `flagged`: the crisis screen flagged the turn: it is kept, and nothing is learned from it, no name either.
    /// `care`: a turn of the care episode; asked of the store too (a flag that came while she answered).
    /// `ownWords`: flagged by a model alone: the same, and no flag is filed.
    /// `learns` false: `learn_from` waits for the verdict (the app's learner runs it); the name is still given.
    @discardableResult
    public func keepOrThrow(_ turn: BrainKeptTurn, at: Double? = nil, flagged: Bool = false, care: Bool = false, learns: Bool = true,
                            ownWords: Bool = false) throws -> String {
        // One time for the turn and what his words taught her: a crisis pair takes them back by it (MemoryStore.takeBack).
        let at = at ?? store.clock()
        // Learned later (`learns` false): owed, in the keep's own transaction (fable-review-core round 8).
        let care = turn.kind == "talk" && !flagged && (care || store.careUntil(at: at) != nil)
        try store.addTurn(turnId: turn.turnId, userText: turn.text, replyText: turn.reply, replyRaw: turn.raw, kind: turn.kind, at: at,
                          owed: turn.kind == "talk" && !flagged && !ownWords && !care && !learns)
        if turn.kind == "talk", flagged { try store.flagTurn(turnId: turn.turnId, turnOnly: nil) }  // told as the turn began (`flag`)
        if care { try store.markCare(turnId: turn.turnId) }
        guard turn.kind == "talk", !flagged, !ownWords, !care else { return "" }
        if learns { _ = try store.learnFrom(turn.text, at: at, turnId: turn.turnId) }
        return MemoryRules.statedName(turn.text)
    }
}
