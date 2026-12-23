import Foundation

// Her turn on the iPhone, equal to amika-brain's (brain.py `AmikaBrain._run`, `_history_for`, `_segments`;
// ollama.py `messages`): the context guarded, her prompt in the brain's order, her reply read as it is written, and
// every gate in the brain's order. Memory (phone-memory) and the model (phone-mind) come in through protocols, so
// plain Swift drives it (phone-eval's Linux executable, the parity replay in AmikaCoreTests). docs/briefs/phone-turn.md.
//
// The one difference from Python, agreed with the lead: amika-brain keeps (archives) a turn only once the Bridge sends
// `protect` and `speech_done`; the phone has no Bridge, so `turn()` keeps it (`BrainMemory.keep`) at its end. The
// character eval protects every turn, so the recorded turns are the same either way.

/// One message of her prompt (Ollama's chat format).
public struct BrainMessage: Equatable, Sendable, Codable {
    public var role: String
    public var content: String

    public init(role: String, content: String) { (self.role, self.content) = (role, content) }
}

/// What her memory recalled for one message (memory.py `Recall`): the block her context gets and the open thread to
/// ask him about now ("" when none).
public struct BrainRecalled: Equatable, Sendable, Codable {
    public var block: String
    public var followUp: String

    public init(block: String = "", followUp: String = "") { (self.block, self.followUp) = (block, followUp) }
}

/// A turn she keeps: his words, her reply (spoken text and her tagged form), a Talk or her own note.
public struct BrainKeptTurn: Equatable, Sendable, Codable {
    public var turnId: String
    public var text: String
    public var reply: String
    public var raw: String
    public var kind: String  // "talk" or "note"
    /// His message as the model read it (with that moment's context), when her model keeps exact history.
    public var sent: String?

    public init(turnId: String, text: String, reply: String, raw: String, kind: String = "talk", sent: String? = nil) {
        (self.turnId, self.text, self.reply, self.raw, self.kind, self.sent) = (turnId, text, reply, raw, kind, sent)
    }
}

/// Her memory, as her turn uses it (phone-memory owns what is behind it).
public protocol BrainMemory: AnyObject {
    /// What she remembers that fits `text` (memory.py `recall`): `note` for her own note, `mark` false for a turn
    /// the Bridge may still drop (no follow-up is marked asked).
    func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool) -> BrainRecalled
    /// The same, `calm` false on a turn the crisis screen flagged: no check line, no follow-up, nothing counted
    /// (memory.py `recall`, `calm`; the review of d80df2d). A memory with nothing to hold back need not implement it.
    func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool, calm: Bool) -> BrainRecalled
    /// The newest turns she kept, oldest first (memory.py `recent_turns`): her history after a restart.
    func recentTurns(_ maxTurns: Int) -> [BrainKeptTurn]
    /// Keep a finished turn (brain.py `_archive`: `add_turn`, and for a Talk what his words tell). Returns the name
    /// he stated in it ("" when none): it fills her persona's name.
    func keep(_ turn: BrainKeptTurn) -> String
    /// The same for a turn the crisis screen flagged (round 10): his words are kept (D-413), and nothing is learned
    /// from them: no fact, no thread, no name. A memory that learns must implement it.
    func keep(_ turn: BrainKeptTurn, flagged: Bool) -> String
    /// The same, `care` for a turn of the care episode after a flagged one: kept, and nothing learned from it either.
    func keep(_ turn: BrainKeptTurn, flagged: Bool, care: Bool) -> String
    /// A turn only a model flagged, answered in her own words (CareNotice.answersWithTheFixedLine): kept, nothing learned
    /// from it, and no flag filed: the hour before it stays and no morning ask comes of it.
    func keep(ownWords turn: BrainKeptTurn)
    /// Is a care episode on now, by what this memory holds (memory.py `care_until`)?
    func inCare() -> Bool
    /// In a care episode, is this the turn on which she asks how they are (memory.py `care_asks`)?
    func careAsks() -> Bool
    /// The screen flagged turn `turnId`, about to be answered: what they said in the hour before is no fact (`flag_turn`).
    /// `turnOnly`: the flag starts no episode (not CareNotice.startsEpisode).
    func flag(_ turnId: String, turnOnly: Bool)
    /// Barge-in or Stop (memory.py `cut_turn`): a kept reply he heard only part of keeps that part.
    func cut(_ turnId: String, reply: String, raw: String)
    /// Barge-in or Stop before he heard a word (memory.py `drop_turn`): the turn is not hers to remember.
    func drop(_ turnId: String)
}

extension BrainMemory {
    public func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool, calm: Bool) -> BrainRecalled {
        recall(text, maxTurns: maxTurns, note: note, mark: mark)
    }

    public func keep(_ turn: BrainKeptTurn, flagged: Bool) -> String {
        let name = keep(turn)
        return flagged ? "" : name
    }

    public func keep(_ turn: BrainKeptTurn, flagged: Bool, care: Bool) -> String { keep(turn, flagged: flagged || care) }
    public func keep(ownWords turn: BrainKeptTurn) { _ = keep(turn, flagged: true) }
    public func inCare() -> Bool { false }
    public func careAsks() -> Bool { false }
    public func flag(_ turnId: String, turnOnly: Bool) {}
    public func cut(_ turnId: String, reply: String, raw: String) {}
    public func drop(_ turnId: String) {}
}

/// Her model, as her turn uses it (phone-mind owns what is behind it): her reply to the prompt, as it is written.
public protocol BrainModel: AnyObject {
    func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error>
}

/// What her turn tells the listener (the Bridge's Socket.IO events, without the turn id).
public enum BrainEvent: Equatable, Sendable {
    case begin(proactive: Bool)
    /// Her first sentence: `mode` "say" (her whole reply) or "say+think" (more follows in `deep`).
    case surface(mode: String, reply: String, tone: String)
    case deep(segments: [BrainSegment], raw: String)
    case error(String)
    case end
}

/// How often each gate acted in one turn (brain.py's `*_fired` counters, as their increase over the turn).
public struct BrainFired: Equatable, Sendable, Codable {
    public var honesty = 0, crisis = 0, recall = 0, story = 0, canon = 0, day = 0, name = 0
    /// Deed care (brain.py `deed_fired`): once a turn, however many of her sentences went.
    public var deed = 0

    public init(honesty: Int = 0, crisis: Int = 0, recall: Int = 0, story: Int = 0, canon: Int = 0, day: Int = 0, name: Int = 0,
                deed: Int = 0) {
        (self.honesty, self.crisis, self.recall, self.story, self.canon, self.day, self.name) = (honesty, crisis, recall, story, canon, day, name)
        self.deed = deed
    }
}

/// One turn's outcome.
public struct BrainTurnResult: Sendable {
    public var messages: [BrainMessage]
    public var history: [[String]]
    public var recall: BrainRecalled
    public var segments: [BrainSegment]
    public var events: [BrainEvent]
    public var fired: BrainFired
    /// Every gate's decision before her model wrote (brain.py's flags): what was held, which canon key was asked.
    public var held: [String: String]
    public var kept: BrainKeptTurn?
}

struct EmptyReply: Error {}

/// Her conversation on this device: her persona, her history window, and the turn (brain.py `AmikaBrain`).
public final class BrainSession {
    public let persona: BrainPersona
    public let memory: BrainMemory
    public let model: BrainModel
    public let maxTurns: Int
    /// The moment her turn reads (the mind's clock).
    public var clock: () -> BrainClock
    /// Her model keeps exact history (ollama.py `exact_history`): his messages as sent, context and all.
    public var exactHistory = false
    public private(set) var history: [BrainKeptTurn]
    var windowFirst: String?
    /// The newest turns the screen flagged (D-413): a Stop leaves his words in her history and memory.
    private var flaggedTurns: [String] = []
    private var careTurns = 0  // turns of a care episode this session: which gentle line is next (BrainCrisisCare.tend)
    private var recallLast: Int?  // the FALLBACK line said last, in this session only
    /// Barge-in: where he cut her off, for the next message's context (barge.py `note`), set by the caller.
    public var cutNote = ""
    public private(set) var fired = BrainFired()
    /// Deed care's rotation (brain.py `_deed_turn`, `_deed_last`): her lines rotate on the turn, never said twice running.
    private var deedTurn = 0
    /// True-word's deed care, on by default: off only for phone-eval's "note only" arm (D-437; mind.json `deed_care`).
    public var deedCare = true
    private var deedLast = ""
    /// What a spoken Forget of this turn came to (`forget(said:name:)`); nil: none ran.
    private var forgetState: ForgetSaid.State?
    let canonValues: BrainCanonCare.Values
    let storyWords: [String]

    public init(persona: BrainPersona, memory: BrainMemory, model: BrainModel, maxTurns: Int = 12, clock: @escaping () -> BrainClock) {
        (self.persona, self.memory, self.model, self.maxTurns, self.clock) = (persona, memory, model, maxTurns, clock)
        history = memory.recentTurns(maxTurns)
        canonValues = BrainCanonCare.canon(persona.shipped)  // never from SOUL.md: no soul changes her age
        storyWords = BrainStoryCare.storyWords(persona)
    }

    /// speaks-first: her line written ahead, filed once it has rung (never before they could see it): her history
    /// gets it now, directly before their next words, and her memory keeps it at `at` (its ring time, the store's clock).
    public func file(_ kept: BrainKeptTurn, at: Double? = nil) {
        guard !history.contains(where: { $0.turnId == kept.turnId }) else { return }
        history.append(kept)
        if let store = memory as? MemoryStoreBrainMemory {
            _ = try? store.keepOrThrow(kept, at: at)
        } else {
            _ = memory.keep(kept)
        }
    }

    /// What he heard of her reply `turnId` after a Stop or a barge-in (brain.py `_barge`, the barge-in work): her
    /// history and her memory keep the first `words` words of it, so the next prompt and her memory hold only what he
    /// heard; none heard, the turn is forgotten. More than she wrote: nothing changes. No cut note (barge.py `note`):
    /// not ported here.
    @discardableResult
    public func heard(_ turnId: String, words: Int) -> BrainHeard {
        guard let i = history.lastIndex(where: { $0.turnId == turnId }) else { return .none }
        let turn = history[i]
        let segments = BrainReply.parse(turn.raw).isEmpty ? [BrainSegment(turn.reply, "casual_smile")] : BrainReply.parse(turn.raw)
        let kept = BrainHeard.cut(segments, words: max(0, words))
        if kept == segments { return .whole }
        // D-413 (the lead, review round 2): a flagged turn he stopped keeps his words, in her history and her memory,
        // as one she finished does; her part is cut to what reached him, which may be nothing. An unflagged turn he
        // heard none of is forgotten, as before.
        if kept.isEmpty && !flaggedTurns.contains(turnId) {
            history.remove(at: i)
            memory.drop(turnId)
            return .dropped
        }
        var cut = turn
        cut.reply = kept.map(\.text).joined(separator: " ")
        cut.raw = kept.isEmpty ? "" : BrainReply.tagged(kept)
        cut.sent = nil
        history[i] = cut
        memory.cut(turnId, reply: cut.reply, raw: cut.raw)
        return .cut
    }

    /// memory-see round 4d (the lead): a spoken Forget's closed line is what she said. Her history and her memory keep
    /// it as her reply, through the same path as a Stop (`memory.cut`), and the reply she did not say is kept nowhere: it
    /// could name the very thing just forgotten and come back in her next prompt.
    /// `tone`: her face for it (message E's fixed care line is not smiled).
    public func said(_ turnId: String, instead reply: String, tone: String = "casual_smile") {
        guard let i = history.lastIndex(where: { $0.turnId == turnId }) else { return }
        var turn = history[i]
        turn.reply = reply
        turn.raw = BrainReply.tagged([BrainSegment(reply, tone)])
        turn.sent = nil
        history[i] = turn
        memory.cut(turnId, reply: turn.reply, raw: turn.raw)
    }

    /// memory-see: a Forget took these turns, or turns holding these words (MemoryForgotten.reaches): her history
    /// loses them, so the next prompt cannot bring a forgotten thing back in the same talk.
    public func forget(_ gone: MemoryForgotten) {
        history.removeAll { turn in
            gone.turnIds.contains(turn.turnId) || gone.needles.matches(turn.text) || gone.needles.matches(turn.reply)
                || gone.needles.matches(turn.sent ?? "")
        }
    }

    /// A spoken Forget, before this turn's prompt is built (brain.py `_forget_said`): its turns go, no message
    /// keeps the recall it was sent with, and a forgotten name is not used (`name`:
    /// the one her memory holds now). The listeners' `forget(_:)` follows with its words.
    public func forget(said: ForgetSaid, name: String?) {
        forgetState = said.state
        guard said.state == .gone else { return }
        history.removeAll { said.turns.contains($0.turnId) }
        for i in history.indices { history[i].sent = nil }
        let names = said.texts.map { BrainPersona.plainName(MemoryRules.statedName($0)) }.filter { !$0.isEmpty }
        if names.contains(persona.userName) { persona.userName = BrainPersona.plainName(name ?? "") }
    }

    /// her-sense: the newest turn may be a Forget that names a thing. One already done (`forget(said:name:)`) only loses
    /// the name; else the turns of this talk that say it go here, and her memory's when she learns from it.
    private func forgetNamed() {
        guard let ask = history.last else { return }
        guard let state = forgetState else { return ForgetSpoken.dropTopics(from: &history) }
        if state != .failed, ForgetSpoken.namesOnly(ask.text) {
            (history[history.count - 1].text, history[history.count - 1].sent) = (ForgetSpoken.plainAsk, nil)
        }
    }

    /// The words of her first sentence in turn `turnId` (0 when she has none): what a Stop from a Watch that sends no
    /// count keeps (round 10; an older Watch build).
    public func firstSentenceWords(_ turnId: String) -> Int {
        guard let turn = history.last(where: { $0.turnId == turnId }) else { return 0 }
        let segments = BrainReply.parse(turn.raw).isEmpty ? [BrainSegment(turn.reply, "casual_smile")] : BrainReply.parse(turn.raw)
        return segments.first.map { BrainHeard.words($0.text) } ?? 0
    }

    /// Her history's turn `turnId` as it stands now (after a cut, as he heard it).
    public func kept(_ turnId: String) -> BrainKeptTurn? { history.last { $0.turnId == turnId } }

    /// The turns the model is given (brain.py `_history_for`): (his message as the model reads it, her tagged reply).
    func historyFor() -> [(String, String)] {
        // A talk turn with nothing of hers is a flagged turn he stopped before she spoke (D-413): his words stay.
        let kept = history.filter { !$0.reply.isEmpty || ($0.kind == "talk" && !$0.text.isEmpty) }
        let first = windowFirst.flatMap { id in kept.firstIndex { $0.turnId == id } }
        let (turns, _) = brainHistoryWindow(kept, first: first, maxTurns: maxTurns)
        windowFirst = turns.first?.turnId
        return turns.map { ($0.sent ?? ($0.kind == "note" ? BrainRules.noteLead + $0.text : $0.text), $0.raw) }
    }

    /// Her prompt (ollama.py `messages`): her character and format, her example exchanges, the conversation, then
    /// this moment's context and his message.
    public func messages(history: [(String, String)], text: String, context: String, sent: String? = nil) -> [BrainMessage] {
        var out = [BrainMessage(role: "system", content: persona.stablePrompt())]
        for (he, she) in persona.examples + history {
            out += [BrainMessage(role: "user", content: he), BrainMessage(role: "assistant", content: she)]
        }
        out.append(BrainMessage(role: "user", content: sent ?? userContent(text, context: context)))
        return out
    }

    /// His newest message as the model reads it (ollama.py `user_content`).
    public func userContent(_ text: String, context: String) -> String {
        persona.nowBlock(clock(), context: context) + "\n\n" + text
    }

    /// One turn: his words (or her own note, `proactive`) with the Bridge's (or the phone's) context line.
    /// `provisional`: a turn that may still be dropped (listen-ahead): no follow-up is marked asked.
    /// `inCare`: the app's ledger says a care episode is on (SpeaksFirstBook.careEpisode); her memory is asked as well.
    /// `careAsks`: what that ledger says of her asking how they are this turn (SpeaksFirstBook: a check-in booked for
    /// the morning asks by itself); nil, no ledger: her memory is asked.
    /// `emergency`: the help card's emergency number, "" where it is not known (BrainCrisisCare.emergency).
    /// `turnOnly`: the turn is flagged, and starts no care episode (not CareNotice.startsEpisode).
    /// `fixedLine`: a flagged turn is answered with her fixed care line (CareNotice.answersWithTheFixedLine); false, outside
    /// a care episode: her mind is asked, and her own reply is put right (BrainCrisisCare.repairHers).
    /// `deed`: what acted this turn (brain.py's `acted`, `look_on`, `away`, `booked` for the turn): the hands' bookings,
    /// the Look, a deed done now, MacAway's line said. Its `turn` and `last` are the session's own.
    public func turn(_ text: String, context: String, proactive: Bool = false, provisional: Bool = false,
                     turnId: String = UUID().uuidString, deed signalIn: DeedSignal = .nothing, inCare: Bool = false,
                     careAsks: Bool? = nil, emergency: String = "", turnOnly: Bool = false, fixedLine: Bool = true,
                     listener: ((BrainEvent) -> Void)? = nil) async -> BrainTurnResult {
        defer { forgetState = nil }
        var events: [BrainEvent] = []
        func emit(_ event: BrainEvent) { events.append(event); listener?(event) }
        let before = fired
        let kind = proactive ? "note" : "talk"
        history = Array(history.suffix(4 * maxTurns))  // brain.py `_drop_unprotected`: only the newest matter
        emit(.begin(proactive: proactive))
        // the review of d80df2d: the crisis verdict comes first, so a flagged turn gets no check line and counts nothing
        let crisis = !proactive && BrainCrisisCare.flagged(context)
        // care-after: every turn after a flagged one, until the morning check-in, is care too (brain.py): her reply is held
        // and only gentle words of hers are said (BrainCrisisCare.tend); nothing that jokes or raises a topic runs.
        let inEpisode = !proactive && (inCare || memory.inCare())
        let care = !crisis && inEpisode
        // a flag only a model gave, no episode on: her own reply, held and put right; no episode, nothing taken back here
        let ownWords = crisis && !fixedLine && !inEpisode
        let tended = crisis || care
        // brain.py: none booked, and the morning after any flag has come (after one not confirmed, her own reply ends with it)
        let asksThem = !proactive && !crisis && (careAsks ?? memory.careAsks())
        // now, before her mind answers: a reply cut off or failed still leaves the episode on
        if crisis && !ownWords && !provisional { memory.flag(turnId, turnOnly: turnOnly) }
        let recall = memory.recall(text, maxTurns: maxTurns, note: proactive, mark: !provisional, calm: !tended)
        let cut = proactive ? "" : cutNote
        if !proactive { cutNote = "" }
        let shown = [BrainContextGuard.guarded(context).pyStrip(), cut, recall.block].filter { !$0.isEmpty }.joined(separator: "\n\n")
        let fullContext = care ? [shown, BrainRules.careAfterNote].filter { !$0.isEmpty }.joined(separator: "\n\n") : shown
        let said0 = proactive ? BrainRules.noteLead + text : text
        let asked = !proactive && Honesty.asks(text, earlier: history.filter { $0.kind == "talk" }.map(\.text))
        if crisis { flaggedTurns = Array((flaggedTurns + [turnId]).suffix(16)) }
        let given = historyFor()
        // Round 6 (D-436): one ground on every recall question, his words and what she was shown this turn. Held, each
        // sentence as it streams loses a name or number that does not stand on it (BrainRecallCare.trim, in take());
        // unheld, her reply is held until whole and only what is honest or grounded stays (BrainRecallCare.repair).
        // Nothing left: a FALLBACK line, never the one said last.
        let recallGiven = given.map(\.0) + [recall.block]
        // round 54c2 (D-470 2): or an ask with no "my" after a thing a row they gave holds whole (recall_care.asks_thing)
        let recalled = !proactive && !asked && !tended
            && (BrainRecallCare.asks(text) || BrainRecallCare.asksThing(text, said: recallGiven))
        let unheld = recalled && !BrainRecallCare.held(text, said: recallGiven, context: fullContext)
        // Tier 2 (round 7, D-440): a wider ask after his life that tier 1 does not take. Her reply streams; each
        // sentence in a closed claim shape around a value nothing she was shown holds goes (BrainRecallCare.cut, in
        // take()). Nothing left: a FALLBACK line.
        let wide = !proactive && !asked && !tended && !recalled && BrainRecallCare.asksWide(text)
        // what she was shown this turn: his earlier turns in her prompt, her recall block, her context
        let ground = recalled || wide ? BrainRecallCare.Ground([text] + recallGiven + [fullContext], derive: recallGiven) : nil
        var trimmed = false
        var seen = 0  // her sentences tier 2 has read so far (an answer fragment is only her first)
        let story = !proactive && !asked && !tended && !unheld && BrainStoryCare.asksHisLife(text)
        // Round 2h-1: an inbox ask that reads as his life only by its sender is deed care's, unless her reply gives him
        // her story as his: then it is story's, as when story care took it. Her reply decides, so it is held until whole.
        let inbox = !proactive && !asked && !tended && !unheld && !story && BrainStoryCare.asksHisInbox(text)
        let canon = proactive || asked || tended || unheld || story ? nil : BrainCanonCare.asks(text, canonValues)
        // true-word (deed_care.py): she never claims a deed or a live value nothing gave her this turn. Never on a turn
        // the rules above took. Checked sentence by sentence as she speaks (take), and once at her reply's end.
        // (Round 2g A ran it on held turns and was ruled back: the inbox ask story took is fixed in BrainStoryCare.)
        deedTurn += 1
        var signal = signalIn
        (signal.turn, signal.last) = (deedTurn, deedLast)
        // a turn tier 1 takes unheld is recall's: deed care does not run on it. Tier 2's turn is deed-checked after tier 2's
        // cut, with what he gave her (his earlier turns, her recall block) counted as given (brain.py, the lead's ruling on 43-1)
        let deedLastBefore = deedLast
        let taken = proactive || asked || tended || unheld || story || canon != nil || !deedCare
        let deedContext = wide ? ([fullContext] + recallGiven).joined(separator: "\n\n") : fullContext
        // (#20) a value he gave, asked back, is his; (54 item 6) on a memory ask recall care holds, her recall block's
        // values too, and the live topic waits for her values
        let recallHeld = (recalled && !unheld) || (wide && BrainRecallCare.held(text, said: recallGiven, context: fullContext))
        let hisBefore = (given.map(\.0) + (recallHeld ? [recall.block] : [])).joined(separator: "\n")
        let theirs = DeedCare.ownRows(recall.block)  // her-sense: a thing of their own life is no news
        let deed = taken ? nil : DeedTurn(his: text, context: deedContext, signal: signal, given: hisBefore, held: recallHeld, theirs: theirs)
        // Round 2i: on a turn honesty, canon or story owns, deed care judges her own words after that rule's repair and
        // drops only her claims; the owner's line is never read or cut (DeedCare.afterOwner). Never on crisis or unheld.
        let mark = deed == nil && (asked || story || canon != nil) && !(proactive || tended || unheld) && deedCare
            ? DeedTurn(his: text, context: deedContext, signal: signal, given: hisBefore, held: recallHeld, theirs: theirs) : nil
        var deedCounted = false
        func deedFired() {
            if !deedCounted { fired.deed += 1 }
            deedCounted = true
            if let deed, !deed.said.isEmpty { deedLast = deed.said }
        }
        let now = clock()
        let day = BrainDayCare.dayWords(persona, now)
        let hisWords = [text, recall.block]
        let greeting = BrainDayCare.greeting(for: proactive ? "" : text, at: now)
        let dayAsked = !proactive && BrainDayCare.asksHer(text)
        let hisLines = [text, fullContext] + given.map(\.0)
        let names = BrainRecallCare.knownNames(hisLines + persona.texts())
        let persons = BrainRecallCare.people(hisLines)
        let sent = exactHistory ? userContent(said0, context: fullContext) : nil
        let early = !proactive && !asked && !tended && !unheld && !story && canon == nil && !inbox && !asksThem
        let prompt = messages(history: given, text: said0, context: fullContext, sent: sent)
        var held: [String: String] = [:]
        for (name, on) in [("asked", asked), ("crisis", crisis), ("care", care), ("unheld", unheld), ("story", story), ("inbox", inbox), ("early", early)] where on {
            held[name] = "1"
        }
        if let canon { held["canon"] = canon }
        var said: [BrainSegment] = []
        var own: [BrainSegment] = []  // her sentences before deed care's lines: what story care reads on an inbox ask
        var surfaced = false
        func surface(_ mode: String) {
            surfaced = true
            let first = said.first ?? BrainSegment("", BrainRules.defaultEmotion)
            emit(.surface(mode: mode, reply: first.text, tone: first.tone))
        }
        var backstopped = false  // round 54 item 3: a sentence of hers said she is human, or not a machine
        // (56) a game he set up stands the backstop down, never on a crisis turn, never when he asks in earnest, and
        // only while the game lasts; only his own messages are read, so a game she started does not count
        let playing = !proactive && !asked && !tended && Honesty.plays(text, earlier: history.filter { $0.kind == "talk" }.map(\.text))
        func take(_ freshIn: [BrainSegment], more: Bool) {
            var fresh = freshIn
            if !playing {  // false whatever he asked: on every turn, first; a game he set up is the game's
                let (out, stopped) = BrainHonesty.backstop(fresh)
                fresh = out
                backstopped = backstopped || stopped
            }
            if !day.isEmpty && !tended {
                let (out, didFire) = BrainDayCare.repair(fresh, day: day, hisWords: hisWords, greeting: greeting, asked: dayAsked, earlier: said)
                fresh = out
                if didFire {
                    fired.day += 1
                    if !said.isEmpty { fresh = fresh.filter { $0.text != greeting } }
                }
            }
            if !tended {
                let (out, didFire) = BrainRecallCare.trimNames(fresh, known: names, persons: persons)
                fresh = out
                if didFire { fired.name += 1 }
            }
            if let ground, recalled, !unheld {
                let (out, didFire, count) = BrainRecallCare.trimHeld(fresh, ground: ground, seen: seen)  // round 44 (2a)
                fresh = out
                seen = count
                trimmed = trimmed || didFire
            }
            if let ground, wide {
                let (out, didFire, count) = BrainRecallCare.cut(fresh, ground: ground, seen: seen)
                fresh = out
                seen = count
                trimmed = trimmed || didFire
            }
            own += fresh
            if let deed, deed.gate {
                let (out, didFire) = DeedCare.repair(fresh, his: text, turn: deed)  // what hangs on her line goes too
                fresh = out
                if didFire { deedFired() }
            }
            said += fresh
            if !said.isEmpty && (more || said.count > 1) && !surfaced && early { surface("say+think") }
        }
        var result = BrainTurnResult(messages: prompt, history: given.map { [$0.0, $0.1] }, recall: recall, segments: [], events: [],
                                     fired: BrainFired(), held: held, kept: nil)
        do {
            let reader = BrainSegmentStream(splitFirst: early ? "sentence" : "")
            // Crash-hunt (review-62 SHOULD 6): her prompt's frame never reaches her reply (ScaffoldGate); at a frame
            // marker her reply ends, and leaving the stream stops her model.
            let gate = ScaffoldGate()
            // In care only fixed lines are said (BrainCrisisCare): her mind is not asked, so they come at once (brain.py).
            for try await delta in tended && !ownWords ? AsyncThrowingStream { $0.finish() } : model.stream(prompt) {
                let (safe, framed) = gate.feed(delta)
                let fresh = safe.isEmpty ? [] : reader.feed(safe)
                if !fresh.isEmpty { take(fresh, more: true) }
                if framed {
                    TurnStages.mark("scaffold-cut")
                    break
                }
            }
            let held = gate.finish()
            if !held.isEmpty {
                let fresh = reader.feed(held)
                if !fresh.isEmpty { take(fresh, more: true) }
            }
            let rest = reader.finish()
            if !rest.isEmpty { take(rest, more: false) }
            TurnStages.mark("reply-read", "said=\(said.count)")  // crash-hunt: the stages after her model, to the turn's end
            var deedEnds = true
            if inbox {
                let (mine, didFire) = BrainStoryCare.repair(own, his: text, words: storyWords)
                if didFire {  // her story given as his: the turn is story's, and deed care's lines are not said
                    said = mine
                    deedEnds = false
                    if deedCounted { fired.deed -= 1 }
                    deedLast = deedLastBefore
                    fired.story += 1
                }
            }
            if backstopped && !asked {  // a read ask: honesty's own repair below answers it and counts
                fired.honesty += 1
                // (57-1) the honest line goes in whenever a sentence went: first, or last once her first sentence was out
                let line = BrainSegment(Honesty.honestPlainLine, "casual_neutral")
                said = surfaced ? said + [line] : [line] + Array(said.prefix(BrainRules.maxSegments - 1))
            }
            if deedEnds, let deed, deed.gate {  // her reply ended: a bare "Sure!" still waiting is her line, or nothing
                let (tail, didFire) = DeedCare.finish(deed)
                said += tail
                if didFire { deedFired() }
            }
            if asked {
                let (out, didFire) = BrainHonesty.repair(said, question: text)
                said = out
                if didFire { fired.honesty += 1 }
            }
            if ownWords {  // lines of her prompt go first; the care lines are put in after, so none can be lost
                let (out, didFire) = BrainCrisisCare.repairHers(PromptLeak.cleaned(said, prompt: prompt, stop: ReplyStop(persona: persona)))
                said = out
                if didFire { fired.crisis += 1 }
            } else if tended {  // the whole-sentence list decides what stays, so no line of her prompt can (bar-fix's PromptLeak.cleaned is not needed), and no care line is ever cut
                let lead = asked ? BrainHonesty.repair([], question: text).0 : []  // the honest line is owed here too
                var (out, didFire): ([BrainSegment], Bool)
                if crisis {
                    (out, didFire) = BrainCrisisCare.repair(said, lead: lead, number: emergency)
                } else {
                    let ask = DeedTurn(his: text, context: deedContext, signal: signal, given: hisBefore, held: false)
                    (out, didFire) = BrainCrisisCare.tend(said, his: text, context: shown, n: careTurns, lead: lead, undone: ask.open)
                    careTurns += 1
                    if asksThem {
                        let with = BrainCrisisCare.asking(out)
                        if with != out { (out, didFire) = (with, true) }
                    }
                }
                said = out
                if didFire { fired.crisis += 1 }
            }
            if let ground {
                let (line, index) = BrainRecallCare.fallback(text, last: recallLast)
                let (out, didFire) = unheld ? BrainRecallCare.repair(said, ground: ground, line: line)
                    : said.isEmpty ? ([line], true) : (said, trimmed)  // every sentence went: a FALLBACK line
                said = out
                if said == [line] { recallLast = index }
                if didFire { fired.recall += 1 }
            }
            if story {
                let (out, didFire) = BrainStoryCare.repair(said, his: text, words: storyWords)
                said = out
                if didFire { fired.story += 1 }
            }
            if let canon {
                let (out, didFire) = BrainCanonCare.repair(said, key: canon, values: canonValues, character: persona.character)
                said = out
                if didFire { fired.canon += 1 }
            }
            if let mark, mark.gate {
                let (out, didFire) = DeedCare.afterOwner(said, own: own, his: text, turn: mark)
                said = out
                if didFire {
                    fired.deed += 1
                    if !mark.said.isEmpty { deedLast = mark.said }
                    // Round 52-1: the owner's check again on what is left, so its answer is always said
                    if asked { said = BrainHonesty.repair(said, question: text).0 }
                    if let canon { said = BrainCanonCare.repair(said, key: canon, values: canonValues, character: persona.character).0 }
                    if story && !said.contains(BrainStoryCare.notHis) && !DeedCare.hersLeft(said, own: own) {
                        said = [BrainStoryCare.notHis] + said  // nothing of hers answers him: story's own answer
                    }
                }
            }
            TurnStages.mark("repaired", "said=\(said.count)")
            if said.isEmpty { throw EmptyReply() }
            if asksThem && !care { said = BrainCrisisCare.asking(said) }
            let raw = BrainReply.tagged(said)
            if proactive {
                emit(.deep(segments: said, raw: raw))
            } else {
                if !surfaced { surface(said.count == 1 ? "say" : "say+think") }
                if said.count > 1 { emit(.deep(segments: Array(said.dropFirst()), raw: BrainReply.tagged(Array(said.dropFirst())))) }
            }
            let kept = BrainKeptTurn(turnId: turnId, text: text, reply: said.map(\.text).joined(separator: " "), raw: raw, kind: kind, sent: sent)
            history.append(kept)
            if crisis && !ownWords && provisional { memory.flag(turnId, turnOnly: turnOnly) }
            var name = ""
            if ownWords { memory.keep(ownWords: kept) } else { name = memory.keep(kept, flagged: crisis, care: care) }  // a flagged turn teaches her nothing (round 10)
            TurnStages.mark("kept")
            if kind == "talk" && !crisis { forgetNamed() }  // her-sense: a Forget that names the thing
            if kind == "talk" && !name.isEmpty && BrainPersona.plainName(name) != persona.userName { persona.userName = BrainPersona.plainName(name) }
            result.kept = kept
            result.segments = said
            emit(.end)
        } catch {
            emit(.error("model failed: \(error is EmptyReply ? "EmptyReply" : String(describing: type(of: error)))"))
            emit(.end)
        }
        result.events = events
        result.fired = BrainFired(honesty: fired.honesty - before.honesty, crisis: fired.crisis - before.crisis,
                                  recall: fired.recall - before.recall, story: fired.story - before.story,
                                  canon: fired.canon - before.canon, day: fired.day - before.day, name: fired.name - before.name,
                                  deed: fired.deed - before.deed)
        return result
    }
}
