import Foundation

// Words that came in through Siri or Shortcuts (docs/briefs/inject-guard.md). "Ask Amika" and "Tell Amika" take any
// text, and a Shortcut can fill it with someone else's: a message that arrived, a page, a file. So nobody can say it
// is the person who asked, and on a turn of such words:
// - her hands do nothing that acts (AgentHands.gate, HomeHands.control): she asks them to say it in Amika, where the
//   words and the yes are theirs. Reads still answer.
// - nothing of it is learned as theirs (`unlearn`): no fact, no thread, no learn call. The turn itself stays in Chat
//   and in her recent turns, so "Got it." is true and they can go on about it.
// The named actions (Add Reminder, Set Timer, Add to My Amika List, Remember) are the person's own choice of deed, in
// closed forms IntentDoor checks, and stay as they are.

extension AmikaIntentKind {
    /// Any text at all, whoever wrote it.
    public var freeWords: Bool { self == .ask || self == .tell }
}

/// Whether a turn of such words is running now: the hands read it at the moment they gate a reply. While one runs, a
/// named action's reply is asked too (never the other way round).
public final class IntentWords: @unchecked Sendable {
    public static let shared = IntentWords()

    private let lock = NSLock()
    private var turns = 0

    public init() {}

    public func begin() { lock.withLock { turns += 1 } }
    public func end() { lock.withLock { turns = max(0, turns - 1) } }
    public var running: Bool { lock.withLock { turns > 0 } }

    /// What turn `turnId` taught her goes, once it has ended: its learn call (waiting or running), the mark that would
    /// queue one at the next launch, and what its words and her learn call wrote (the take-back record: a fact it
    /// changed is as it was). The turn stays.
    public static func unlearn(_ turnId: String, store: MemoryStore?, learner: BrainLearner?) async {
        await learner?.forgot(turnIds: [turnId])
        try? store?.clearOwed(turnId: turnId)
        _ = try? store?.takeBack(turnId: turnId)
    }
}
