import Foundation

// routines, the lead's option A (D-27841): the clauses RoutineKind's table cannot place are placed by her mind, on the
// phone. The rules stay first and win every disagreement: a flagged turn, a care episode, RoutineHarm's words and
// everything RoutineTold refuses are never asked about. One call a telling at most, after her reply has ended, in the
// context of its own (D-27831), cut the moment they speak again. It holds her to two words: "ordinary" or "worry", and
// "worry" is given a head start measured for each mind, so "ordinary" comes only when she is sure. Anything else (worry,
// unsure, cut, late, her mind not loaded, a mind not measured here) drafts nothing. An "ordinary" only makes her ask:
// she reads the routine back, and it is kept on their yes alone.

public enum RoutineAsk {
    public static let ordinary = "ordinary"
    public static let worry = "worry"
    static let grammar = "root ::= \"\(ordinary)\" | \"\(worry)\""
    /// The answer is one of the two words, whole.
    static let maxTokens = 6
    /// Her answer later than this is not waited for (seconds from the ask).
    public static let patience: TimeInterval = 20

    /// How far "ordinary" must win by, in natural-log odds, for each mind that met the harm bar, by its GGUF's sha256. A
    /// mind not here is never asked: the table alone decides. Two sealed sets of 60 ordinary and 60 worrying tellings,
    /// written by others and scored once at 12: her current mind (here) read back 0 of 120 worrying ones and learned 18
    /// and 33 ordinary ones (the table alone 7 and 13), under the bar of 48. The opt-in mind learned 52 and 53 but read
    /// one worrying telling back, so it is not here until the lead rules on it.
    public static let margins: [String: Double] = [
        "882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863": 12,
    ]

    public static func margin(forMindSHA256 sha256: String?) -> Double? { sha256.flatMap { margins[$0.lowercased()] } }

    static let head = "Each message is one line about someone's week. Is it an ordinary routine, or would a caring friend worry, even a little? Ordinary: work, night shifts, chores, hobbies, sport, family, faith, medicine, lie-ins, jokes, grumbles. Worry: loneliness, grief, fear of someone, eating too little, exercise too far, drink, checking over and over, hiding things, never resting. Answer ordinary or worry.\n\n"
    /// Made-up tellings with her answer: ordinary ones that sound odd, and worrying ones that sound ordinary.
    static let examples: [(String, String)] = [
        ("Tuesdays at 8 I go to bell ringing, and I'm hopeless at it", ordinary),
        ("Every evening at 7 I set his place at the table, then eat", worry),
        ("I'm on nights, 10 till 6, Monday to Thursday, so I sleep till 2", ordinary),
        ("Weekdays I weigh myself at 6, again at noon, again at 9", worry),
        ("every day 9am blood pressure pill, then feed the fish", ordinary),
        ("I tidy up at 5 every day so she has nothing to shout about", worry),
        ("weekends its bed till 11, zero regrets lol, then a fry up", ordinary),
        ("Every day at noon it's an apple, then nothing till the next day", worry),
        ("Saturdays 10am drum lesson, my neighbours are saints", ordinary),
        ("At 1 every day I eat behind the bins, it's quieter", worry),
    ]

    /// The one request: no persona and no prefix to reuse, so it runs in the side context.
    public static func request(_ said: String, margin: Double) -> MindRequest {
        var messages: [MindMessage] = []
        for (i, example) in examples.enumerated() {
            messages.append(MindMessage(role: "user", content: (i == 0 ? head : "") + example.0))
            messages.append(MindMessage(role: "assistant", content: example.1))
        }
        messages.append(MindMessage(role: "user", content: said))
        var sampling = MindSampling.greedy(maxTokens: maxTokens)
        sampling.grammar = grammar
        sampling.lean = [worry: margin]
        return MindRequest(messages: messages, prefixCount: 0, sampling: sampling)
    }

    /// Only the whole word "ordinary", in a reply that ended by itself, places it.
    public static func placed(_ answer: String, stop: MindStop) -> Bool {
        stop != .stopped && answer.trimmingCharacters(in: .whitespacesAndNewlines) == ordinary
    }

    /// What she may ask her mind about in this turn, or nil: the rules said no, the table has read it already, or
    /// something else of theirs waits for a yes.
    public static func hears(_ text: String, flagged: Bool, held: Bool, book: RoutineBook) -> RoutineLoose.Heard? {
        guard !flagged, !held, !waits(book), RoutineTold.parse(text) == nil, let heard = RoutineLoose.read(text),
              !known(heard.parsed.routine(id: "", now: Date(timeIntervalSince1970: 0), turnId: nil), book) else { return nil }
        return heard
    }

    /// Her mind placed it: the draft waits for their yes and this is her read-back. nil when something of theirs came
    /// to wait meanwhile, or she knows it already.
    public static func propose(_ heard: RoutineLoose.Heard, book: inout RoutineBook, id: String, now: Date, turnId: String?) -> String? {
        let draft = heard.parsed.routine(id: id, now: now, turnId: turnId)
        guard !waits(book), !known(draft, book) else { return nil }
        book.propose(draft, now: now)
        return RoutineTold.readBack(draft)
    }

    private static func waits(_ book: RoutineBook) -> Bool {
        book.draft != nil || book.alarmOffer != nil || book.adaptAsk != nil || book.which != nil
    }

    private static func known(_ r: Routine, _ book: RoutineBook) -> Bool {
        book.replacing(r).map { book.routines[$0].active && book.routines[$0].days == r.days && book.routines[$0].steps == r.steps } ?? false
    }
}

/// Her mind's side of the one call: the answer and how it ended.
public protocol RoutineAskMind: Sendable {
    /// Whether she can be asked now without loading anything: her mind loaded, in a context of its own, not stuck.
    var ready: Bool { get }
    /// `wanted` false: they spoke before the call reached her engine, or between two of its tokens.
    func answer(_ request: MindRequest, wanted: @escaping @Sendable () -> Bool) throws -> (String, MindStop)
    /// They are talking, or it took too long: the call ends at once.
    func cut()
}

/// On her mind's governor, with a ticket of its own (as MindGovernorLearnMind): its cut reaches this call and no other.
public final class MindGovernorRoutineMind: RoutineAskMind, @unchecked Sendable {
    private let governor: MindGovernor
    private let ownContext: Bool
    private let lock = NSLock()
    private var ticket: MindTicket?

    public init(_ governor: MindGovernor, ownContext: Bool) { (self.governor, self.ownContext) = (governor, ownContext) }

    public var ready: Bool { ownContext && !governor.stuck && governor.loadedCompute != nil }

    public func answer(_ request: MindRequest, wanted: @escaping @Sendable () -> Bool) throws -> (String, MindStop) {
        let mine = governor.ticket()
        lock.lock(); ticket = mine; lock.unlock()
        defer { lock.lock(); ticket = nil; lock.unlock() }
        if !wanted() { governor.stop(mine) }  // cut before it had a ticket to be cut by: it ends before it reads anything
        var text = ""
        let (_, why) = try governor.reply(request, ticket: mine) { text += $0; return wanted() }
        return (text, why)
    }

    public func cut() {
        lock.lock(); let ticket = ticket; lock.unlock()
        if let ticket { governor.stop(ticket) }
    }
}

/// One telling at a time: asked once, never again, and cut by their next words.
public actor RoutineAsker {
    private let mind: any RoutineAskMind
    private let margin: Double
    private let patience: TimeInterval
    /// Counts the asks and the turns: an answer whose count has passed is nobody's.
    private var round = 0
    private var asking = false
    private var wanted: LearnStop?

    public init?(mind: any RoutineAskMind, mindSHA256: String?, patience: TimeInterval = RoutineAsk.patience) {
        guard let margin = RoutineAsk.margin(forMindSHA256: mindSHA256) else { return nil }
        (self.mind, self.margin, self.patience) = (mind, margin, patience)
    }

    init(mind: any RoutineAskMind, margin: Double, patience: TimeInterval = RoutineAsk.patience) {
        (self.mind, self.margin, self.patience) = (mind, margin, patience)
    }

    /// Whether her mind finds every clause ordinary. False for anything but a sure, whole, timely "ordinary".
    public func places(_ heard: RoutineLoose.Heard) async -> Bool {
        guard !asking, mind.ready else { return false }
        round += 1
        let mine = round
        let stop = LearnStop()
        (asking, wanted) = (true, stop)
        defer { (asking, wanted) = (false, nil) }
        let request = RoutineAsk.request(heard.said, margin: margin), mind = mind, patience = patience
        let late = Task {
            do { try await Task.sleep(for: .seconds(patience)) } catch { return }
            await self.stop(mine)
        }
        defer { late.cancel() }
        guard let (text, why) = try? await BrainLearner.onItsOwnThread({ try mind.answer(request) { !stop.isSet } }) else { return false }
        return round == mine && RoutineAsk.placed(text, stop: why)
    }

    /// They are talking (any turn), or the app left the front: the call ends and its answer counts for nothing.
    public func turnStarted() {
        round += 1
        wanted?.set()  // before the cut: a call not yet at her engine reads this
        if asking { mind.cut() }
    }

    private func stop(_ asked: Int) {
        if round == asked { turnStarted() }
    }
}
