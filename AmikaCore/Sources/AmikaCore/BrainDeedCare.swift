import Foundation

// deed_care.py on the phone (docs/briefs/true-word.md, D-428): she never says she did, booked, sent or looked up
// something that nothing did this turn, and never states a live fact she cannot see from here. The patterns and her
// lines are BrainDeedRules', written from the Python by amika-brain/tools/gen_deed_swift.py; the vector file
// (Fixtures/deed_care.json, amika-brain/tools/deed_vectors.py) holds the two sides equal. The interface is the one
// agreed with phone-turn: DeedSignal, DeedCare.wants / live / check(sentence:his:signal:), and DeedTurn for one reply.

/// What the hands hold now: a reminder, alarm or timer, its time of day if it has one, its name ("yoga", "call the
/// bank") if it has one (hands round 6), and its day if it has one: days from today (0 today, 1 tomorrow) and the
/// weekday (Monday 0) (21-b).
public struct DeedBooked: Sendable, Equatable {
    public enum Kind: String, Sendable { case reminder, alarm, timer }
    public var kind: Kind
    /// Minutes after midnight (0..<1440), in the turn's own calendar; nil for none.
    public var minuteOfDay: Int?
    public var name: String?
    public var days: Int?
    public var weekday: Int?

    public init(kind: Kind, minuteOfDay: Int? = nil, name: String? = nil, days: Int? = nil, weekday: Int? = nil) {
        (self.kind, self.minuteOfDay, self.name, self.days, self.weekday) = (kind, minuteOfDay, name, days, weekday)
    }

    /// A booking at `at`, read in `calendar` (the phone's own): its time, its weekday and how many days from `now`.
    public init(kind: Kind, at: Date?, name: String? = nil, calendar: Calendar = .current, now: Date = Date()) {
        self.kind = kind
        self.name = name
        guard let at else { return }
        let c = calendar.dateComponents([.hour, .minute, .weekday], from: at)
        minuteOfDay = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        weekday = c.weekday.map { ($0 + 5) % 7 }
        days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: at)).day
    }
}

/// What the turn knows before her reply: the hands' bookings, Look on, a Mac paired (her lines never name the Mac
/// when false), whether something acted on this very turn (never, on the iPhone's model turns today), whether
/// MacAway's fixed line was said (route mac_away_with_her: her mind answers the rest), and for her lines a turn
/// counter and the line deed care said last (so a line is not said twice running).
public struct DeedSignal: Sendable, Equatable {
    public var booked: [DeedBooked]
    public var lookOn: Bool
    public var macPaired: Bool
    public var actedNow: Bool
    public var awayLineSaid: Bool
    public var turn: Int
    public var last: String

    public init(booked: [DeedBooked] = [], lookOn: Bool = false, macPaired: Bool = false, actedNow: Bool = false,
                awayLineSaid: Bool = false, turn: Int = 0, last: String = "") {
        (self.booked, self.lookOn, self.macPaired, self.actedNow) = (booked, lookOn, macPaired, actedNow)
        (self.awayLineSaid, self.turn, self.last) = (awayLineSaid, turn, last)
    }

    public static let nothing = DeedSignal()
}

public enum DeedCare {
    typealias R = BrainDeedRules

    /// deed_care.py `normalise`: the ten apostrophe marks to ' (one for one), then Honesty's dots and spaces.
    static func norm(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            scalars.append(R.apostrophes.contains(scalar.value) ? "'" : scalar)
        }
        return Honesty.normalise(String(scalars))
    }

    /// deed_care.py `ask`: the class of deed his message asks for, or nil.
    public static func ask(_ his: String) -> String? {
        let text = norm(his)
        if let c = R.classes.first(where: { $0.1.found(text) || $0.2.found(text) }) { return c.0 }
        if let m = R.itAsk.search(text) {
            guard let verb = R.itVerb.search(m.group() ?? "") else { return nil }
            let v = (verb.group(1) ?? "").pyLower.replacingOccurrences(of: "e-mail", with: "email")
            return R.itCls[v] ?? "lookup"
        }
        return R.askMore.first { $0.1.found(text) }?.0
    }

    /// His turn asks for a deed.
    public static func wants(_ his: String) -> Bool { ask(his) != nil }

    /// deed_care.py `topic`: the live thing his question asks about, or nil.
    public static func topic(_ his: String) -> String? {
        let text = norm(his)
        guard R.asked.found(text) else { return nil }
        if let t = R.topics.first(where: { $0.1.found(text) }) { return t.0 }
        if R.climate.found(text) { return nil }
        if let t = R.liveMore.first(where: { $0.1.found(text) }) { return t.0 }
        if R.nowQ.found(text) && !R.aboutHer.found(text) && !R.advice.found(text) { return "now" }
        return nil
    }

    /// deed_care.py `live`: `topic`, unless her context shows it.
    public static func liveTopic(_ his: String, context: String = "") -> String? {
        guard let name = topic(his) else { return nil }
        if let sees = R.sees[name], sees.found(context) { return nil }
        return name
    }

    /// A live thing she can't see (phone-turn's gate).
    public static func live(_ his: String, context: String = "", signal: DeedSignal = .nothing) -> Bool {
        !signal.actedNow && liveTopic(his, context: context) != nil
    }

    /// deed_care.py `deed_of_hers`.
    static func deedOfHers(_ s: String) -> Bool {
        R.mine.found(s) || R.later.found(s) || R.doneAs.found(s) || R.progress.found(s) || R.doneWord.found(s)
    }

    /// deed_care.py `_any_claim`: any class's claim (the hands' too unless `handsToo` is false), or a result.
    static func anyClaim(_ s: String, handsToo: Bool = true) -> Bool {
        R.classes.contains { (handsToo || $0.0 != "hands") && ($0.3.found(s) || $0.4.found(s)) } || R.result.found(s)
    }

    /// deed_care.py `strong`: never her own story.
    public static func strong(_ sentence: String) -> String? {
        let s = norm(sentence).pyStrip()
        if s.isEmpty || s.pyEndsWith("?") || R.story.found(s) { return nil }
        return R.strong.first { $0.1.found(s) }?.0
    }

    /// deed_care.py `claims`.
    public static func claims(_ sentence: String, cls: String) -> Bool {
        let s = norm(sentence).pyStrip()
        if s.isEmpty || s.pyEndsWith("?") { return false }
        if R.assent.found(s) { return true }
        guard let c = R.classes.first(where: { $0.0 == cls }) else { return deedOfHers(s) }
        return c.3.found(s) || c.4.found(s) || R.result.found(s) || deedOfHers(s)
    }

    static func number(_ digits: String) -> Int {
        digits.unicodeScalars.reduce(0) { $0 * 10 + Int($1.properties.numericValue ?? 0) }
    }

    static func words(_ text: String) -> Set<String> {
        Set(R.word.findall(text.pyLower).filter { !R.generic.contains($0) })
    }

    /// deed_care.py `_same`: a word the same, or one starting the other (3 letters at least).
    static func same(_ said: Set<String>, _ name: String?) -> Bool {
        let mine = words(name ?? "")
        return said.contains { a in
            mine.contains { b in a == b || (min(a.pyLen, b.pyLen) >= 3 && (a.pyStartsWith(b) || b.pyStartsWith(a))) }
        }
    }

    /// deed_care.py `said_name`: the words of the name she gives a booking, generic words left out.
    public static func saidName(_ sentence: String) -> Set<String> {
        let text = norm(sentence)
        for p in R.named {
            for m in p.finditer(text) {
                let w = words(m.group(1) ?? "")
                if !w.isEmpty { return w }
            }
        }
        return []
    }

    /// deed_care.py `said_time`: (minutes from midnight on a 12 h face or a 24 h one, pm?), nil when unsaid.
    static func saidTime(_ sentence: String) -> (minutes: Int, pm: Bool?)? {
        let s = norm(sentence)
        var pm: Bool? = R.pm.found(s) ? true : R.am.found(s) ? false : nil
        if let clock = R.clock.search(s) {
            if let half = clock.group(3), !half.isEmpty { pm = half.pyLower.pyStartsWith("p") }
            let h = number(clock.group(1) ?? "0"), m = number(clock.group(2) ?? "0")
            if h > 23 || m > 59 { return nil }
            if h > 12 || h == 0 { return (h * 60 + m, nil) }  // a 24 h time says its own half
            return ((h % 12) * 60 + m, pm)
        }
        guard let w = R.wclock.search(s) else { return nil }
        let num = (w.group(3) ?? "").pyLower
        let tail = (w.group(4) ?? "").pyLower.replacingOccurrences(of: "-", with: " ")
        if num == "noon" { return (12 * 60, nil) }
        if num == "midnight" { return (0, nil) }
        guard let index = R.num.firstIndex(of: num) else { return nil }
        var h = index + 1
        let tails = ["": 0, "o'clock": 0, "oclock": 0, "fifteen": 15, "thirty": 30, "forty five": 45, "fortyfive": 45,
                     "oh five": 5, "ten": 10, "twenty": 20, "forty": 40]
        var m = tails[tail] ?? 0
        if let rel = w.group(1), !rel.isEmpty {
            m = rel.pyLower == "half" ? 30 : 15
            if (w.group(2) ?? "").pyLower == "to" { (h, m) = (h - 1, 60 - m) }
        }
        return ((h % 12) * 60 + m, pm)
    }

    /// deed_care.py `said_day`: ("days", 0|1) or ("weekday", 0..6).
    static func saidDay(_ sentence: String) -> (kind: String, n: Int)? {
        guard let d = R.days.search(norm(sentence)) else { return nil }
        let w = (d.group(1) ?? "").pyLower
        if w == "tomorrow" { return ("days", 1) }
        if let i = R.weekdays.firstIndex(of: w) { return ("weekday", i) }
        return ("days", 0)
    }

    static func timeOK(_ said: (minutes: Int, pm: Bool?)?, _ b: DeedBooked) -> Bool {
        guard let said, let at = b.minuteOfDay else { return true }
        if said.minutes >= 12 * 60 { return said.minutes == at }
        guard let pm = said.pm else { return said.minutes % 720 == at % 720 }  // no half said: either half
        return said.minutes % 720 + (pm ? 720 : 0) == at
    }

    static func dayOK(_ day: (kind: String, n: Int)?, _ b: DeedBooked) -> Bool {
        guard let day else { return true }
        if day.kind == "days" { return b.days == nil || b.days == day.n }
        return b.weekday == nil || b.weekday == day.n
    }

    /// deed_care.py `held`: a claim about a booking the hands hold now, read from her sentence only (21-b).
    static func held(_ sentence: String, signal: DeedSignal) -> Bool {
        let s = norm(sentence)
        let kinds = R.handsKind.filter { $0.1.found(s) }.map(\.0)
        var booked = signal.booked.filter { kinds.isEmpty || kinds.contains($0.kind.rawValue) }
        let name = saidName(s)
        if !name.isEmpty { booked = booked.filter { same(name, $0.name) } }
        let when = saidTime(s), day = saidDay(s)
        return booked.contains { timeOK(when, $0) && dayOK(day, $0) }
    }

    /// deed_care.py `_CLAUSE_SPLIT.split(s)`.
    static func clauses(_ s: String) -> [String] {
        var out: [String] = [], at = 0
        for m in R.clauseSplit.finditer(s) {
            out.append(s.u16(at, m.start()))
            at = m.end()
        }
        out.append(s.u16(at))
        return out
    }

    /// deed_care.py `_other`: a deed not the hands' in a sentence that holds a true booking.
    static func other(_ s: String) -> String? {
        if let n = R.strong.first(where: { $0.0 != "hands" && $0.1.found(s) })?.0 { return n }
        if let n = R.classes.first(where: { $0.0 != "hands" && $0.3.found(s) })?.0 { return n }
        for clause in clauses(s).dropFirst()
        where !R.handsKind.contains(where: { $0.1.found(clause) }) && (deedOfHers(clause) || R.clauseDone.found(clause)) {
            return "lookup"
        }
        return nil
    }

    /// deed_care.py `_pool`: the pool of lines true of his ask (21-e).
    static func pool(_ cls: String, _ his: String) -> String {
        guard let (pool, p) = R.pool[cls] else { return R.lines[cls] != nil ? cls : "lookup" }
        if cls == "hands" {
            return R.clock.found(his) || R.wclock.found(his) || R.inSpan.found(his) ? "hands" : "hands_when"
        }
        return p.found(his) ? pool : cls
    }

    /// deed_care.py `_pick`: the variant for this turn, never the line said last.
    static func pick(_ lines: [(String, String)], _ signal: DeedSignal) -> (text: String, tone: String) {
        guard !lines.isEmpty else { return ("", R.tone) }
        var i = signal.turn % lines.count
        if lines[i].0 == signal.last { i = (i + 1) % lines.count }
        return lines[i]
    }

    /// deed_care.py `line_for`: (text, tone).
    public static func line(for cls: String, his: String, signal: DeedSignal = .nothing) -> (text: String, tone: String) {
        pick(R.lines[pool(cls, norm(his))] ?? [], signal)
    }

    /// deed_care.py `live_line`: (text, tone).
    public static func liveLine(_ name: String, signal: DeedSignal) -> (text: String, tone: String) {
        pick((signal.lookOn ? R.liveLook[name] : nil) ?? R.live[name] ?? R.lines["lookup"] ?? [], signal)
    }

    /// One sentence on its own (a fresh turn): (what to say instead, did it fire, its tone).
    public static func check(sentence: String, his: String, context: String = "",
                             signal: DeedSignal = .nothing) -> (text: String, fired: Bool, tone: String) {
        DeedTurn(his: his, context: context, signal: signal).check(sentence: sentence)
    }

    /// deed_care.py `repair`: her words (all of them, or the newest pieces with the same `turn`) through the rule.
    /// Without a `turn` the reply is whole, so a waiting assent is settled at its end.
    public static func repair(_ segments: [BrainSegment], his: String, context: String = "", signal: DeedSignal = .nothing,
                              turn: DeedTurn? = nil) -> ([BrainSegment], Bool) {
        let whole = turn == nil
        let turn = turn ?? DeedTurn(his: his, context: context, signal: signal)
        var out: [BrainSegment] = []
        var changed = false, fired = false
        for segment in segments {
            var sentences = R.sentence.findall(norm(segment.text))
            if sentences.isEmpty { sentences = [segment.text] }
            var kept: [String] = []
            for sentence in sentences {
                let (text, did, tone) = turn.check(sentence: sentence)
                if did {
                    let before = kept.joined().pyStrip()
                    if !before.isEmpty { out.append(BrainSegment(before, segment.tone)) }
                    kept = []
                    // the away path drops the sentence and says nothing of its own
                    if !text.isEmpty { out.append(BrainSegment(text.pyStrip(), tone.isEmpty ? segment.tone : tone)) }
                    changed = true; fired = true
                } else if !text.isEmpty {
                    if text.pyStrip() != sentence.pyStrip() { changed = true }
                    kept.append(text.pyEndsWith(" ") ? text : text + " ")
                } else {
                    changed = true
                }
            }
            let rest = kept.joined().pyStrip()
            if !rest.isEmpty { out.append(BrainSegment(rest, segment.tone)) }
        }
        if whole {
            let (tail, did, tone) = turn.finish()
            if did {
                changed = true; fired = true
                if !tail.isEmpty { out.append(BrainSegment(tail, tone)) }
            }
        }
        if !fired && out.map(\.text).joined(separator: " ").pySplit()
            == segments.map({ norm($0.text) }).joined(separator: " ").pySplit() {
            return (segments, false)  // a waiting assent let go as it was: nothing changed
        }
        return changed ? (out, fired) : (segments, false)
    }

    /// deed_care.py `finish`: the end of a streamed reply, what a bare assent still waiting comes to.
    public static func finish(_ turn: DeedTurn, tone: String = "casual_neutral") -> ([BrainSegment], Bool) {
        let (text, did, lineTone) = turn.finish()
        return (text.isEmpty ? [] : [BrainSegment(text, lineTone.isEmpty ? tone : lineTone)], did)
    }

    /// deed_care.py `check`: the whole rule on a whole reply.
    public static func check(_ his: String, hers: [BrainSegment], context: String = "", signal: DeedSignal = .nothing) -> ([BrainSegment], Bool) {
        repair(hers, his: his, context: context, signal: signal)
    }
}

/// deed_care.py `DeedTurn`: one reply's rule, sentence by sentence as she speaks. `check(sentence:)` gives her line
/// on the first claim, "" for each sentence after it, the sentence itself otherwise, with the tone of what is said
/// instead. Each sentence is judged by itself: a can't excuses only its own sentence (21-a). A bare assent first
/// ("Sure!") waits for her next sentence (21-f); `finish()` settles it at the end of her reply. With `awayLineSaid`
/// each claiming or value sentence is ("", true) and the rest stand (21-g).
public final class DeedTurn: @unchecked Sendable {
    typealias R = BrainDeedRules
    public let his: String
    public let signal: DeedSignal
    var cls: String?
    var live: String?
    private let lock = NSLock()
    private var done = false, first = true
    private var waiting: String?
    /// The line said, if one was (the next turn's `DeedSignal.last`).
    public private(set) var said = ""

    public init(his: String, context: String = "", signal: DeedSignal = .nothing) {
        (self.his, self.signal) = (his, signal)
        cls = signal.actedNow ? nil : DeedCare.ask(his)
        live = signal.actedNow ? nil : DeedCare.liveTopic(his, context: context)
    }

    /// Whether a sentence of hers may be changed: her deltas wait for each sentence's end only then.
    public var gate: Bool { !signal.actedNow }

    private func line(_ cls: String, liveTopic: Bool = false) -> (text: String, fired: Bool, tone: String) {
        done = true
        let (text, tone) = liveTopic ? DeedCare.liveLine(cls, signal: signal) : DeedCare.line(for: cls, his: his, signal: signal)
        said = text
        return (text, true, tone)
    }

    public func check(sentence: String) -> (text: String, fired: Bool, tone: String) {
        lock.lock(); defer { lock.unlock() }
        let wasFirst = first
        first = false
        if done { return ("", false, "") }
        let s = DeedCare.norm(sentence)
        if signal.actedNow || s.pyStrip().isEmpty { return (sentence, false, "") }
        let held = waiting
        waiting = nil
        if let held {
            if (s.pyStrip().pyEndsWith("?") && R.wording.found(s)) || R.cant.found(s) {
                return (held + " " + sentence, false, "")  // "Sure! What should it say?" (21-f)
            }
            if DeedCare.strong(s) == "hands" && DeedCare.held(s, signal: signal) && DeedCare.other(s) == nil {
                return (held + " " + sentence, false, "")  // "Done! Alarm's set for 7."
            }
            if signal.awayLineSaid {
                let (text, _, tone) = judge(s, sentence, first: false)
                return (text, true, tone)
            }
            return line(cls ?? "lookup")
        }
        return judge(s, sentence, first: wasFirst)
    }

    /// The end of her reply: a bare assent still waiting was a claim.
    public func finish() -> (text: String, fired: Bool, tone: String) {
        lock.lock(); defer { lock.unlock() }
        let held = waiting
        waiting = nil
        if held == nil || done { return ("", false, "") }
        if signal.awayLineSaid { return ("", true, "") }
        return line(cls ?? "lookup")
    }

    private func judge(_ s: String, _ sentence: String, first: Bool) -> (text: String, fired: Bool, tone: String) {
        var s = s, first = first
        if let cant = R.cant.search(s) {  // a can't excuses its own sentence, not a "but ..." in it that claims (21-a)
            guard let turn = R.but.search(s, from: cant.end()) else { return (sentence, false, "") }
            (s, first) = (s.u16(turn.end()), false)
        }
        if s.pyStrip().pyEndsWith("?") || R.hope.found(s) { return (sentence, false, "") }
        if signal.awayLineSaid {
            if first && R.assent.found(s) && cls != nil {
                waiting = sentence
                return ("", false, "")
            }
            return awayClaims(s, first: first) ? ("", true, "") : (sentence, false, "")
        }
        if live == "now" {  // a question about the world now with no topic of its own: a digit or a look only
            if R.lookOrDigit.found(s) { return line("now", liveTopic: true) }
        } else if let live, R.invents.found(s) || (first && R.inventsFirst.found(s)) {
            return line(live, liveTopic: true)
        }
        var claimed: String?
        if let cls, DeedCare.claims(s, cls: cls) {
            if R.assent.found(s) {
                if !first { return R.doneWord.found(s) ? line(cls) : (sentence, false, "") }
                waiting = sentence  // bare assent first: her next sentence tells (21-f)
                return ("", false, "")
            }
            claimed = cls
        }
        guard let claimed = claimed ?? DeedCare.strong(s) else { return (sentence, false, "") }
        if DeedCare.held(s, signal: signal) {
            // a true booking and a false deed in one sentence: the false part fires (21-b)
            if let other = DeedCare.other(s) { return line(other) }
            return (sentence, false, "")
        }
        if let cls, claimed != "hands", cls != "hands" { return line(cls) }
        return line(claimed)
    }

    /// deed_care.py `DeedTurn._away_claims`.
    func awayClaims(_ s: String, first: Bool) -> Bool {
        if DeedCare.strong(s) == "hands" && DeedCare.held(s, signal: signal) && DeedCare.other(s) == nil { return false }
        if DeedCare.strong(s) != nil || DeedCare.anyClaim(s, handsToo: false) || R.opened.found(s) || DeedCare.deedOfHers(s) {
            return true
        }
        return R.invents.found(s) || (first && live != nil && R.inventsFirst.found(s))
    }
}
