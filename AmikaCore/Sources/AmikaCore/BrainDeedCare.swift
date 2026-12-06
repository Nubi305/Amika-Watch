import Foundation

// deed_care.py on the phone (docs/briefs/true-word.md, D-428): she never says she did, booked, sent or looked up
// something that nothing did this turn, and never states a live fact she cannot see from here. The patterns and her
// lines are BrainDeedRules', written from the Python by amika-brain/tools/gen_deed_swift.py; the vector file
// (Fixtures/deed_care.json, amika-brain/tools/deed_vectors.py) holds the two sides equal. The interface is the one
// agreed with phone-turn: DeedSignal, DeedCare.wants / live / check(sentence:his:signal:), and DeedTurn for one reply.

/// What the hands hold now: a reminder, alarm or timer, its time of day if it has one, and its name ("yoga", "call
/// the bank") if it has one (hands round 6).
public struct DeedBooked: Sendable, Equatable {
    public enum Kind: String, Sendable { case reminder, alarm, timer }
    public var kind: Kind
    /// Minutes after midnight (0..<1440), in the turn's own calendar; nil for none.
    public var minuteOfDay: Int?
    public var name: String?

    public init(kind: Kind, minuteOfDay: Int? = nil, name: String? = nil) {
        (self.kind, self.minuteOfDay, self.name) = (kind, minuteOfDay, name)
    }

    /// A booking at `at`, read in `calendar` (the phone's own).
    public init(kind: Kind, at: Date?, name: String? = nil, calendar: Calendar = .current) {
        self.kind = kind
        self.name = name
        minuteOfDay = at.map { let c = calendar.dateComponents([.hour, .minute], from: $0); return (c.hour ?? 0) * 60 + (c.minute ?? 0) }
    }
}

/// What the turn knows before her reply: the hands' bookings, Look on, a Mac paired (her lines never name the Mac
/// when false), whether something acted on this very turn (never, on the iPhone's model turns today), and whether
/// MacAway's fixed line was said (route mac_away_with_her: her mind answers the rest).
public struct DeedSignal: Sendable, Equatable {
    public var booked: [DeedBooked]
    public var lookOn: Bool
    public var macPaired: Bool
    public var actedNow: Bool
    public var awayLineSaid: Bool

    public init(booked: [DeedBooked] = [], lookOn: Bool = false, macPaired: Bool = false, actedNow: Bool = false,
                awayLineSaid: Bool = false) {
        (self.booked, self.lookOn, self.macPaired, self.actedNow) = (booked, lookOn, macPaired, actedNow)
        self.awayLineSaid = awayLineSaid
    }

    public static let nothing = DeedSignal()
}

public enum DeedCare {
    /// deed_care.py `normalise`: the ten apostrophe marks to ' (one for one), then Honesty's dots and spaces.
    static func norm(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            scalars.append(BrainDeedRules.apostrophes.contains(scalar.value) ? "'" : scalar)
        }
        return Honesty.normalise(String(scalars))
    }

    /// deed_care.py `ask`: the class of deed his message asks for, or nil.
    public static func ask(_ his: String) -> String? {
        let text = norm(his)
        return BrainDeedRules.classes.first { $0.1.found(text) || $0.2.found(text) }?.0
    }

    /// His turn asks for a deed.
    public static func wants(_ his: String) -> Bool { ask(his) != nil }

    /// deed_care.py `topic`: the live thing his question asks about, or nil.
    public static func topic(_ his: String) -> String? {
        let text = norm(his)
        guard BrainDeedRules.asked.found(text) else { return nil }
        return BrainDeedRules.topics.first { $0.1.found(text) }?.0
    }

    /// deed_care.py `live`: `topic`, unless her context shows it.
    public static func liveTopic(_ his: String, context: String = "") -> String? {
        guard let name = topic(his) else { return nil }
        if let sees = BrainDeedRules.sees[name], sees.found(context) { return nil }
        return name
    }

    /// A live thing she can't see (phone-turn's gate).
    public static func live(_ his: String, context: String = "", signal: DeedSignal = .nothing) -> Bool {
        !signal.actedNow && liveTopic(his, context: context) != nil
    }

    /// deed_care.py `_any_claim`: any class's claim, or a result.
    static func anyClaim(_ s: String) -> Bool {
        BrainDeedRules.classes.contains { $0.3.found(s) || $0.4.found(s) } || BrainDeedRules.result.found(s)
    }

    /// deed_care.py `strong`.
    public static func strong(_ sentence: String) -> String? {
        let s = norm(sentence).pyStrip()
        if s.isEmpty || s.pyEndsWith("?") { return nil }
        return BrainDeedRules.strong.first { $0.1.found(s) }?.0
    }

    /// deed_care.py `claims`.
    public static func claims(_ sentence: String, cls: String) -> Bool {
        let s = norm(sentence).pyStrip()
        if s.isEmpty || s.pyEndsWith("?") { return false }
        if BrainDeedRules.assent.found(s) { return true }
        guard let c = BrainDeedRules.classes.first(where: { $0.0 == cls }) else { return false }
        return c.3.found(s) || c.4.found(s) || BrainDeedRules.result.found(s)
    }

    static func number(_ digits: String) -> Int {
        digits.unicodeScalars.reduce(0) { $0 * 10 + Int($1.properties.numericValue ?? 0) }
    }

    static func minutes(_ hour: String, _ minute: String?, _ half: String?) -> Int? {
        var h = number(hour)
        let m = number(minute ?? "0")
        if let half, half.pyLower.pyStartsWith("p"), h < 12 { h += 12 }
        if let half, half.pyLower.pyStartsWith("a"), h == 12 { h = 0 }
        return h < 24 && m < 60 ? h * 60 + m : nil
    }

    static func words(_ text: String) -> Set<String> {
        Set(BrainDeedRules.word.findall(text.pyLower).filter { !BrainDeedRules.generic.contains($0) })
    }

    /// deed_care.py `_same`: a word the same, or one starting the other (4 letters at least).
    static func same(_ said: Set<String>, _ name: String?) -> Bool {
        let mine = words(name ?? "")
        return said.contains { a in
            mine.contains { b in a == b || (min(a.pyLen, b.pyLen) >= 4 && (a.pyStartsWith(b) || b.pyStartsWith(a))) }
        }
    }

    /// deed_care.py `said_name`: the words of the name she gives a booking, generic words left out.
    public static func saidName(_ sentence: String) -> Set<String> {
        let text = norm(sentence)
        for p in BrainDeedRules.named {
            for m in p.finditer(text) {
                let w = words(m.group(1) ?? "")
                if !w.isEmpty { return w }
            }
        }
        return []
    }

    /// deed_care.py `held`: a claim about a booking the hands hold now (kind, then the name and time she says).
    static func held(_ sentence: String, his: String, signal: DeedSignal) -> Bool {
        let text = norm(sentence) + " " + norm(his)
        let kinds = BrainDeedRules.handsKind.filter { $0.1.found(text) }.map(\.0)
        var booked = signal.booked.filter { kinds.contains($0.kind.rawValue) }
        let name = saidName(sentence)
        if !name.isEmpty { booked = booked.filter { same(name, $0.name) } }
        if booked.isEmpty { return false }
        guard let clock = BrainDeedRules.clock.search(norm(sentence)) else { return true }
        let said = minutes(clock.group(1) ?? "0", clock.group(2), clock.group(3))
        for b in booked {
            guard let at = b.minuteOfDay, let said else { return true }
            if said == at || said == at % 720 || said == at % 720 + 720 { return true }
        }
        return false
    }

    static func pick(_ lines: [String], _ his: String) -> String { lines[norm(his).pyLen % lines.count] }

    /// deed_care.py `line_for`.
    public static func line(for cls: String, his: String) -> String { pick(BrainDeedRules.lines[cls] ?? [""], his) }

    /// deed_care.py `live_line`.
    public static func liveLine(_ name: String, signal: DeedSignal) -> String {
        (signal.lookOn ? BrainDeedRules.liveLook[name] : nil) ?? BrainDeedRules.live[name] ?? ""
    }

    /// One sentence on its own (a fresh turn): (what to say instead, did it fire).
    public static func check(sentence: String, his: String, context: String = "", signal: DeedSignal = .nothing) -> (text: String, fired: Bool) {
        DeedTurn(his: his, context: context, signal: signal).check(sentence: sentence)
    }

    /// deed_care.py `repair`: her words (all of them, or the newest pieces with the same `turn`) through the rule.
    public static func repair(_ segments: [BrainSegment], his: String, context: String = "", signal: DeedSignal = .nothing,
                              turn: DeedTurn? = nil) -> ([BrainSegment], Bool) {
        let turn = turn ?? DeedTurn(his: his, context: context, signal: signal)
        var out: [BrainSegment] = []
        var changed = false, fired = false
        for segment in segments {
            var sentences = BrainDeedRules.sentence.findall(norm(segment.text))
            if sentences.isEmpty { sentences = [segment.text] }
            var kept: [String] = []
            for sentence in sentences {
                let (text, did) = turn.check(sentence: sentence)
                if did {
                    let before = kept.joined().pyStrip()
                    if !before.isEmpty { out.append(BrainSegment(before, segment.tone)) }
                    kept = []
                    // the away path drops the sentence and says nothing of its own
                    if !text.isEmpty { out.append(BrainSegment(text, BrainDeedRules.tone)) }
                    changed = true; fired = true
                } else if !text.isEmpty {
                    kept.append(text)
                } else {
                    changed = true
                }
            }
            let rest = kept.joined().pyStrip()
            if !rest.isEmpty { out.append(BrainSegment(rest, segment.tone)) }
        }
        return changed ? (out, fired) : (segments, false)
    }

    /// deed_care.py `check`: the whole rule on a whole reply.
    public static func check(_ his: String, hers: [BrainSegment], context: String = "", signal: DeedSignal = .nothing) -> ([BrainSegment], Bool) {
        repair(hers, his: his, context: context, signal: signal)
    }
}

/// deed_care.py `DeedTurn`: one reply's rule, sentence by sentence as she speaks. `check(sentence:)` gives her line on
/// the first claim, "" for each sentence after it, the sentence itself otherwise. With `awayLineSaid` each claiming or
/// value sentence is ("", true) and the rest stand: MacAway's fixed line already said she can't.
public final class DeedTurn: @unchecked Sendable {
    public let his: String
    public let signal: DeedSignal
    let cls: String?
    var live: String?
    private let lock = NSLock()
    private var done = false, saidCant = false, first = true

    public init(his: String, context: String = "", signal: DeedSignal = .nothing) {
        (self.his, self.signal) = (his, signal)
        cls = signal.actedNow ? nil : DeedCare.ask(his)
        live = signal.actedNow ? nil : DeedCare.liveTopic(his, context: context)
    }

    /// Whether a sentence of hers may be changed: her deltas wait for each sentence's end only then.
    public var gate: Bool { !signal.actedNow }

    public func check(sentence: String) -> (text: String, fired: Bool) {
        lock.lock(); defer { lock.unlock() }
        let wasFirst = first
        first = false
        if done { return ("", false) }
        let s = DeedCare.norm(sentence)
        if signal.actedNow || s.pyStrip().isEmpty { return (sentence, false) }
        if BrainDeedRules.cant.found(s) { saidCant = true; return (sentence, false) }
        if saidCant { return (sentence, false) }
        if signal.awayLineSaid { return awayClaims(s, first: wasFirst) ? ("", true) : (sentence, false) }
        if let live, BrainDeedRules.invents.found(s), !s.pyStrip().pyEndsWith("?") {
            done = true
            return (DeedCare.liveLine(live, signal: signal), true)
        }
        var claimed: String?
        if let cls, DeedCare.claims(s, cls: cls), wasFirst || !BrainDeedRules.assent.found(s) { claimed = cls }
        if claimed == nil { claimed = DeedCare.strong(s) }
        guard let claimed, !DeedCare.held(s, his: his, signal: signal) else { return (sentence, false) }
        done = true
        return (DeedCare.line(for: claimed, his: his), true)
    }

    /// deed_care.py `DeedTurn._away_claims`.
    func awayClaims(_ s: String, first: Bool) -> Bool {
        if s.pyStrip().pyEndsWith("?") { return false }
        if first && BrainDeedRules.assent.found(s) { return true }
        if DeedCare.strong(s) != nil || DeedCare.anyClaim(s) || BrainDeedRules.opened.found(s) { return true }
        return BrainDeedRules.invents.found(s)
    }
}
