import Foundation

// Her turn's memory on her MemoryStore (the lead's decision): one BrainMemory for the character eval (AmikaPhoneTurnKit)
// and the app, so what the eval scores is what the phone runs. brain.py's side: `_archive` (add the turn; for a Talk,
// learn what their words state and take the name they give), `recall` and `recent_turns` on memory.py.

/// BrainSession's memory over a MemoryStore, as brain.py uses memory.py.
public final class MemoryStoreBrainMemory: BrainMemory {
    public let store: MemoryStore

    public init(store: MemoryStore) { self.store = store }

    /// memory.py `recall`, skipping the turns already in her history. A store that cannot be read gives nothing to
    /// recall: she still answers from this session.
    public func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool) -> BrainRecalled {
        guard let found = try? store.recall(text, skipRecent: maxTurns, note: note, mark: mark) else { return BrainRecalled() }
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
    public func keep(_ turn: BrainKeptTurn) -> String { (try? keepOrThrow(turn)) ?? "" }

    /// memory.py `cut_turn` (barge-in, Stop): a failed write keeps the whole reply, as brain.py logs and goes on.
    public func cut(_ turnId: String, reply: String, raw: String) { try? store.cutTurn(turnId: turnId, replyText: reply, replyRaw: raw) }

    /// memory.py `drop_turn`.
    public func drop(_ turnId: String) { try? store.dropTurn(turnId: turnId) }

    /// brain.py `_archive`'s writes, their failure thrown: `add_turn`; for a Talk, `learn_from` their words; the name they
    /// stated (`stated_name`, "" when none). `at`: the store's time for the turn (its clock's now when nil).
    @discardableResult
    public func keepOrThrow(_ turn: BrainKeptTurn, at: Double? = nil) throws -> String {
        // One time for the turn and what his words taught her: a crisis pair takes them back by it (MemoryStore.takeBack).
        let at = at ?? store.clock()
        try store.addTurn(turnId: turn.turnId, userText: turn.text, replyText: turn.reply, replyRaw: turn.raw, kind: turn.kind, at: at)
        guard turn.kind == "talk" else { return "" }
        _ = try store.learnFrom(turn.text, at: at)
        return MemoryRules.statedName(turn.text)
    }
}
