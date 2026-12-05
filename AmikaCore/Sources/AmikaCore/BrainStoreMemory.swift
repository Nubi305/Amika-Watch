import Foundation

// Her turn's memory (BrainMemory) on phone-memory's MemoryStore, as brain.py uses memory.py: `recall(text,
// max_turns, note=, mark=)` before the model, `recent_turns(max_turns)` at a restart, and on a kept turn
// `add_turn`, then for a Talk `learn_from` and `stated_name` (brain.py `_archive`, `_restore`).
//
// The adapter is written against BrainMemoryBackend, whose requirements are MemoryStore's own signatures
// (origin/claude/v15-phone-memory 074fe1c), so this branch builds without phone-memory's code. At integration the
// conformance is three empty extensions (docs/briefs/phone-turn.md):
//
//     extension MemoryStore: BrainMemoryBackend {}
//     extension MemoryRecall: BrainRecallShape {}
//     extension MemoryTurn: BrainStoredTurnShape {}
//
// and `BrainStoreMemory(store, statedName: MemoryRules.statedName)`.

/// What a recall gives (MemoryStore's `MemoryRecall`).
public protocol BrainRecallShape {
    var followUp: String { get }
    func block() -> String
}

/// One kept turn as the store gives it back (MemoryStore's `MemoryTurn`).
public protocol BrainStoredTurnShape {
    var turnId: String { get }
    var kind: String { get }
    var userText: String { get }
    var replyText: String { get }
    var replyRaw: String { get }
}

/// The store her turn needs (MemoryStore's signatures, word for word).
public protocol BrainMemoryBackend: AnyObject {
    associatedtype Recall: BrainRecallShape
    associatedtype StoredTurn: BrainStoredTurnShape

    func recall(_ message: String, skipRecent: Int, maxFacts: Int, maxMoments: Int, budgetTokens: Int?, note: Bool,
                mark: Bool) throws -> Recall
    func recentTurns(_ count: Int) throws -> [StoredTurn]
    func addTurn(turnId: String, userText: String, replyText: String, replyRaw: String, kind: String, at: Double?) throws
    func learnFrom(_ userText: String, at: Double?) throws -> Int
}

public final class BrainStoreMemory<Store: BrainMemoryBackend>: BrainMemory {
    public let store: Store
    let statedName: (String) -> String
    /// What went wrong last (a type name, never his words): memory.py's failures are logged, not spoken.
    public private(set) var lastFailure: String?

    /// `statedName`: memory.py `stated_name` (phone-memory's `MemoryRules.statedName`).
    public init(_ store: Store, statedName: @escaping (String) -> String) {
        (self.store, self.statedName) = (store, statedName)
    }

    /// `store.recall(text, max_turns, note=, mark=)`: the newest `maxTurns` turns are in her history already. A store
    /// that fails gives her nothing to remember for this turn (amika-brain ends the turn with an error instead).
    public func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool) -> BrainRecalled {
        do {
            let got = try store.recall(text, skipRecent: maxTurns, maxFacts: 12, maxMoments: 2, budgetTokens: nil, note: note, mark: mark)
            return BrainRecalled(block: got.block(), followUp: got.followUp)
        } catch {
            lastFailure = String(describing: type(of: error))
            return BrainRecalled()
        }
    }

    /// `_restore`: the newest turns, oldest first, with her tagged reply and the turn's kind.
    public func recentTurns(_ maxTurns: Int) -> [BrainKeptTurn] {
        do {
            return try store.recentTurns(maxTurns).map {
                BrainKeptTurn(turnId: $0.turnId, text: $0.userText, reply: $0.replyText, raw: $0.replyRaw, kind: $0.kind)
            }
        } catch {
            lastFailure = String(describing: type(of: error))
            return []
        }
    }

    /// `_archive`: the turn filed, then for a Talk what he said learned and the name he stated taken. A write that
    /// fails is not spoken and takes no name (brain.py: "a full disk must not take her voice away").
    public func keep(_ turn: BrainKeptTurn) -> String {
        do {
            try store.addTurn(turnId: turn.turnId, userText: turn.text, replyText: turn.reply, replyRaw: turn.raw, kind: turn.kind, at: nil)
            guard turn.kind == "talk" else { return "" }
            _ = try store.learnFrom(turn.text, at: nil)
            return statedName(turn.text)
        } catch {
            lastFailure = String(describing: type(of: error))
            return ""
        }
    }
}
