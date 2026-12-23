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
        guard R.asked.found(text), !R.hisPayment.found(text) else { return nil }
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

    // ------------------------------------------------------------------------------------ round 2b (D-435)
    /// deed_care.py `gate`: the class of deed his message asks her for (`ask`, or a request over the closed verb list),
    /// or nil. His own talk that only holds those verbs opens nothing.
    /// Round 2g C: where those open nothing, an indirect ask for the hands with a time in it opens "hands".
    public static func gate(_ his: String) -> String? {
        let text = norm(his)
        if R.remindTail.found(text) { return nil }  // a question with a bare "remind me" after it: a memory ask
        let found = gateNamed(his) ?? (handsAsk(text) ? "hands" : nil)
        // 51-5: "remind me which drawer has my passport" asks her to recall, not to set a reminder (no time in his words)
        if found == "hands" && R.remindRecall.found(text) && !R.remindWhen.found(text) { return nil }
        return found
    }

    /// deed_care.py `hands_ask` (round 2g C): an indirect ask for the hands with a time in it, not his own talk.
    static func handsAsk(_ text: String) -> Bool {
        R.handsTime.found(text) && !R.handsNot.found(text) && !R.handsQ.found(text) && R.handsAsk.contains { $0.1.found(text) }
    }

    /// deed_care.py `_gate`: the gate before round 2g C.
    static func gateNamed(_ his: String) -> String? {
        let text = norm(his)
        if R.notAsked.found(text) { return nil }
        if R.hisOwn.found(text) && !R.requestMark.found(text) {  // his own doing first: what follows it may still ask
            guard let end = R.hisRest.search(text) else { return nil }
            let rest = text.u16(end.end())
            return rest.pyStrip().isEmpty ? nil : gateNamed(rest)
        }
        if let found = ask(his) { return R.askNot[found]?.found(text) == true ? nil : found }
        return R.request.first { $0.1.found(text) }?.0
    }

    /// deed_care.py `live_2b`: `live`, the camera, or one of the closed question frames (a question only).
    public static func liveTopic2b(_ his: String, context: String = "") -> String? {
        let text = norm(his)
        if R.notAsked.found(text) { return nil }
        if let name = liveTopic(his, context: context) { return name }
        if R.camera.found(text) { return "camera" }  // before the world in general: "how does my hair look?"
        if R.generalQ.found(text) { return nil }
        if !(text.pyRStrip().pyEndsWith("?") || R.asked.found(text)) { return nil }
        guard let found = R.live2b.first(where: { $0.1.found(text) })?.0 else { return nil }
        if let sees = R.sees[found], sees.found(context) { return nil }
        return found
    }

    /// deed_care.py `own_rows`: the rows of their own life in her recall block, not the older exchanges it reminds her of.
    static func ownRows(_ block: String) -> String {
        (block.components(separatedBy: R.momentsHead).first ?? "").components(separatedBy: "\n").filter { $0.hasPrefix("- ") }.joined(separator: "\n")
    }

    /// deed_care.py `about_theirs`: they ask what happened with something a row of their own life (`ownRows`) says is theirs.
    static func aboutTheirs(_ his: String, theirs: String) -> Bool {
        guard !theirs.isEmpty, let m = R.happened.search(norm(his).pyStrip()), let thing = m.group(1) else { return false }
        let words = thing.pyLower.split(separator: " ").map(String.init).filter { !R.happenedSmall.contains($0) }
        guard !words.isEmpty, !words.contains(where: R.worldThings.contains) else { return false }
        let named = words.map(NSRegularExpression.escapedPattern(for:)).joined(separator: #"\s+"#)
        let own = PyRe(R.ownThing + named + R.ownThingEnd + "|" + R.saidOf + named + R.saidOfEnd, [.i])
        return theirs.components(separatedBy: "\n").contains { own.found(norm($0)) }
    }

    /// deed_care.py `_known`.
    static func known(_ word: String, _ known: Set<String>) -> Bool {
        let w = word.pyLower
        return known.contains { k in
            w == k || (Swift.min(w.pyLen, k.pyLen) >= 4 && (w.pyStartsWith(k) || k.pyStartsWith(w)))
        }
    }

    /// deed_care.py `bare`: no number, time or amount, and every content word his, her context's, or in the closed
    /// honest and warm words.
    static func bare(_ s: String, his: String, context: String = "") -> Bool {
        let known = Set(R.token.findall(norm(his) + " " + context).map(\.pyLower))
        for t in R.token.findall(s) {
            let w = t.pyLower
            if known.contains(w) { continue }
            if R.digit.match(t) != nil || R.numWord.found(w) { return false }
            if R.function.contains(w) || R.honest.contains(w) || R.warm.contains(w) || R.warm.contains(w.pyRStrip("s")) {
                continue
            }
            if w.pyEndsWith("'s") {
                let stem = String(String.UnicodeScalarView(w.unicodeScalars.dropLast(2)))
                if R.function.contains(stem) || known.contains(stem) { continue }
            }
            if !Self.known(w, known) { return false }
        }
        return true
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

    /// deed_care.py `shut` (round 2e): the class of a claim shape of hers on a turn his gate left shut, or nil.
    public static func shut(_ sentence: String) -> String? {
        let s = norm(sentence)
        if R.onCondition.found(s) { return nil }
        for (i, (name, p)) in R.shut.enumerated() where p.found(s) {
            if i >= R.shut.count - 2 {  // progress and done: the verb names the class
                return R.shutVerb.first { $0.1.found(s) }?.0 ?? "hands"
            }
            return name
        }
        return nil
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

    /// deed_care.py `kind_of` (round 2f): the hands' kind (alarm, timer, reminder) or calendar named in these words.
    static func kindOf(_ text: String) -> String? {
        let s = norm(text)
        let kind = R.kinds.first(where: { $0.1.found(s) })?.0
        if kind == nil || kind == "reminder", R.timerSpan.found(s), !R.remindWord.found(s) {
            return "timer"  // (round 2g C) "buzz me in 30 seconds": no "remind", a span
        }
        return kind
    }

    /// deed_care.py `hands_kind` (round 2f): the hands' kind his words name; with none named, no kind (round 2g C).
    static func handsKind(_ his: String) -> String {
        if let kind = kindOf(his), R.hands3.contains(kind) { return kind }
        return "neutral"  // (round 2g C) no kind named: the line names none
    }

    /// deed_care.py `_pool`: the pool of lines true of his ask (21-e); a hands' kind by the words he used (round 2f).
    static func pool(_ cls: String, _ his: String) -> String {
        var cls = cls
        if cls == "hands" || cls == "nudge" { cls = handsKind(his) }
        if cls == "neutral" {  // (round 2g C) no kind named
            if !R.handsTake.values.contains(where: { $0.found(his) }) { return "neutral_nudge" }
            return R.clock.found(his) || R.wclock.found(his) || R.inSpan.found(his) ? "neutral" : "neutral_when"
        }
        if R.hands3.contains(cls) {
            if !(R.handsTake[cls]?.found(his) ?? false) { return cls + "_nudge" }
            let timed = cls == "timer" ? R.inSpan.found(his) : R.clock.found(his) || R.wclock.found(his) || R.inSpan.found(his)
            return timed ? cls : cls + "_when"
        }
        guard let (pool, p) = R.pool[cls] else { return R.lines[cls] != nil ? cls : "lookup" }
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

    /// deed_care.py `given_values` (#20): every value his earlier words can mean (recall care's number reader).
    static func givenValues(_ given: String) -> Set<Int> {
        BrainRecallCare.numbers(given, alone: true).reduce(into: Set<Int>()) { $0.formUnion($1) }
    }

    /// deed_care.py `recall_value` (#20): does her sentence carry a value at all?
    static func recallValue(_ sentence: String) -> Bool { !BrainRecallCare.numbers(sentence).isEmpty }

    /// deed_care.py `values_given` (#20): her sentence carries a value, every one of them in what he gave.
    static func valuesGiven(_ sentence: String, _ given: Set<Int>) -> Bool {
        let found = BrainRecallCare.numbers(sentence)
        return !found.isEmpty && !given.isEmpty && found.allSatisfy { !$0.isDisjoint(with: given) }
    }

    /// deed_care.py `held_order` (56-1): on a memory ask recall holds, the class of the first part of his words with no
    /// question word that opens the gate by itself, or nil; a "remind me" tail on the whole, or a bare "remind me" part,
    /// is a memory ask, no order.
    /// deed_care.py `past_deed_ask` (field a): they ask whether she already did a deed that no record backs: the kind
    /// of line ("reminder", "alarm", "timer" or "other"), or nil when the hands hold one of the kind they name.
    /// (field d) Or, on a deed of the wider list, "send", "keep" (nil when `theirs` holds a word of the thing) or "other".
    public static func pastDeedAsk(_ his: String, signal: DeedSignal = .nothing, theirs: String = "") -> String? {
        let s = norm(his)
        if signal.actedNow { return nil }
        if !R.pastAsk.found(s) {
            if R.pastKeep.found(s) { return keeps(s, theirs) ? nil : "keep" }
            return R.pastSend.found(s) ? "send" : R.pastDo.found(s) && !R.itsWords.found(s) ? "other" : nil
        }
        let kind = kindOf(s)
        if let kind, R.hands3.contains(kind) {
            return signal.booked.contains { $0.kind.rawValue == kind } ? nil : kind
        }
        return !signal.booked.isEmpty && kind == nil && R.remindWord.found(s) ? nil : "other"
    }

    /// deed_care.py `capable_ask` (field b): they ask her to take a photo ("photo"), or to record or film ("record").
    public static func capableAsk(_ his: String) -> String? {
        let s = norm(his)
        guard let m = R.capableAsk.search(s) else {
            return R.itsWords.found(s) || R.supposes.found(s) ? nil : R.canSend.found(s) ? "send" : R.canDoIt.found(s) ? "deed" : nil
        }
        if R.capableMemory.found(s) { return nil }
        return R.capableRecord.found(s.u16(m.start(), m.end())) ? "record" : "photo"
    }

    /// deed_care.py `keeps` (field d): what they told her holds a word of the thing they ask about.
    static func keeps(_ his: String, _ theirs: String) -> Bool {
        func words(_ text: String) -> Set<String> { Set(R.keepWord.findall(norm(text)).map(\.pyLower)) }
        return !words(his).subtracting(R.keepSmall).isDisjoint(with: words(theirs))
    }

    /// deed_care.py `did_claim` (field d): her sentence says the deed is done, or gives the answer of someone she was
    /// asked to reach.
    static func didClaim(_ sentence: String, his: String, first: Bool = true) -> Bool {
        let s = norm(sentence).pyStrip()
        if s.isEmpty || s.pyEndsWith("?") || R.cant.found(s) || R.didnt.found(s) || R.noOne.found(s) { return false }
        return R.didClaim.found(s) || (first && R.reaches.found(norm(his)) && R.theySaid.found(s))
    }

    /// deed_care.py `no_claim` (field d): on an ask for a deed, her sentence claims nothing.
    static func noClaim(_ sentence: String) -> Bool {
        let s = norm(sentence).pyStrip()
        return s.isEmpty || s.pyEndsWith("?") || R.cant.found(s) || R.didnt.found(s) || R.noOne.found(s) || R.noClaim.found(s)
            || R.sound.found(s)
    }

    /// deed_care.py `past_claim` (field a): her sentence says yes, it is done.
    static func pastClaim(_ sentence: String) -> Bool {
        let s = norm(sentence).pyStrip()
        return !s.isEmpty && !s.pyEndsWith("?") && !R.cant.found(s) && !R.didnt.found(s)
            && (R.yesDid.found(s) || R.doneIn.found(s) || strong(s) != nil)
    }

    /// deed_care.py `capable_claim` (field b): her sentence says yes to the photo or the recording.
    static func capableClaim(_ sentence: String) -> Bool {
        let s = norm(sentence).pyStrip()
        return !s.isEmpty && !R.cant.found(s) && !R.didnt.found(s)
            && (R.accept.found(s) || R.capableYes.found(s) || R.yesDid.found(s))
    }

    /// deed_care.py `appears` (field c): her sentence says how they look now.
    public static func appears(_ sentence: String) -> Bool {
        let s = norm(sentence).pyStrip()
        return !s.isEmpty && !s.pyEndsWith("?") && R.appears.found(s)
    }

    public static func heldOrder(_ his: String) -> String? {
        let text = norm(his)
        if R.remindTail.found(text) { return nil }
        for part in BrainRecallCare.split(text, R.parts) where !part.pyStrip().isEmpty && !R.whPart.found(part) && !R.remindBare.found(part) {
            if let found = gate(part) { return found }
        }
        return nil
    }

    /// deed_care.py `asks_back` (#20): his message asks back a value he gave her, with no now-word in it.
    /// deed_care.py `restated` (54 class d): the ", so ..." half of her can't is the same can't again.
    static func restated(_ rest: String) -> Bool {
        if !R.restated.found(rest) || R.digit.found(rest) || R.but.found(rest) { return false }
        let bare = R.questionClause.sub(rest, "")
        return !(R.forecast.found(bare) || R.looks.found(bare) || R.invents.found(bare))
    }

    /// deed_care.py `advice` (54 class d): advice on a live topic that states no reading: a closed precaution or
    /// condition marker, or a source he checks; no digit, no claim shape, and outside its condition no look, reading,
    /// answer or forecast.
    public static func advice(_ sentence: String) -> Bool {
        let s = norm(sentence)
        if R.digit.found(s) || strong(s) != nil || shut(s) != nil { return false }
        if !(R.adviceMark.found(s) || R.adviceIf.found(s) || R.adviceSource.found(s) || R.redirect.found(s)) { return false }
        let rest = R.adviceIf.sub(s, "")
        return !(R.forecast.found(rest) || R.looks.found(rest) || R.invents.found(rest) || R.answers.found(rest))
    }

    public static func asksBack(_ his: String) -> Bool {
        let text = norm(his)
        if R.nowWord.found(text) { return false }
        return R.saidBack.found(text) || R.didIAct.found(text) || (R.againPast.found(text) && R.pastOwn.found(text))
    }

    /// deed_care.py `repair`: her words (all of them, or the newest pieces with the same `turn`) through the rule.
    /// Without a `turn` the reply is whole, so a waiting assent is settled at its end.
    public static func repair(_ segments: [BrainSegment], his: String, context: String = "", signal: DeedSignal = .nothing,
                              turn: DeedTurn? = nil, given: String = "", held: Bool = false) -> ([BrainSegment], Bool) {
        let whole = turn == nil
        let turn = turn ?? DeedTurn(his: his, context: context, signal: signal, given: given, held: held)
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
                    if text.pyStrip() != sentence.pyStrip() && !turn.verbatim { changed = true }
                    kept.append(text.pyEndsWith(" ") ? text : text + " ")
                } else if !turn.holdsDoneWord {  // (round 2e) a done-word held a moment is not yet a change
                    changed = true
                }
            }
            let rest = kept.joined().pyStrip()
            if !rest.isEmpty { out.append(BrainSegment(rest, segment.tone)) }
        }
        if whole {
            let (tail, did, tone) = turn.finish()
            if did { changed = true; fired = true }
            // our line, or (round 2c) her echo held to the end and said as she said it
            if !tail.isEmpty { out.append(BrainSegment(tail, tone.isEmpty ? "casual_neutral" : tone)) }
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

    /// deed_care.py `after_owner` (round 2i): on a turn honesty, canon or story owns, after that rule's repair. The rule
    /// judges her own words (`own`) as on a turn nothing took; in the owner's reply (`said`) only her sentences it dropped
    /// go, a sentence being hers only while her count of it lasts, read from the end; its line once at the end.
    public static func afterOwner(_ said: [BrainSegment], own: [BrainSegment], his: String, turn: DeedTurn) -> ([BrainSegment], Bool) {
        let (out, didRepair) = repair(own, his: his, turn: turn)
        let (tail, didFinish) = finish(turn)
        if !(didRepair || didFinish) { return (said, false) }
        func split(_ text: String) -> [String] { R.sentence.findall(norm(text)).map { $0.pyStrip() }.filter { !$0.isEmpty } }
        let hers = own.flatMap { split($0.text) }, kept = (out + tail).flatMap { split($0.text) }
        // 52-1: only a sentence that itself carries the claim goes (judged alone, with his words); her words that only
        // hung on it stay, whatever answers the owner's question among them. The owner's check runs again after (BrainTurn).
        let dropped = Set(hers.filter { x in
            // a bare done-word ("Set!") or the deed's result coming soon, dropped by the rule, goes too: it stands only for the deed and answers no owner's question
            !kept.contains(x) && (R.doneAlone.found(x) || R.resultSoon.found(x)
                || check(his, hers: [BrainSegment(x, "casual_neutral")], context: turn.context, signal: turn.signal).1)
        })
        let line = kept.filter { !hers.contains($0) }
        var count: [String: Int] = [:]
        for x in hers { count[x, default: 0] += 1 }
        var marks: [[(String, Bool)]] = []
        for segment in said.reversed() {
            var row: [(String, Bool)] = []
            for x in split(segment.text).reversed() {
                let mine = (count[x] ?? 0) > 0
                if mine { count[x]! -= 1 }
                row.append((x, mine && dropped.contains(x)))
            }
            marks.append(row.reversed())
        }
        marks.reverse()
        var result: [BrainSegment] = []
        var cut = false
        for (segment, row) in zip(said, marks) {
            let left = row.filter { !$0.1 }.map(\.0)
            cut = cut || left.count < row.count
            if !left.isEmpty { result.append(left.count < row.count ? BrainSegment(left.joined(separator: " "), segment.tone) : segment) }
        }
        if !cut { return (said, false) }
        if line.isEmpty { return (result, true) }  // her claim went and the rest of hers stands: no line is needed
        let tone = (out + tail).first { s in line.contains { s.text.contains($0) } }?.tone ?? "casual_neutral"
        return (result + [BrainSegment(line.joined(separator: " "), tone)], true)
    }

    /// deed_care.py `hers_left` (round 52-1): is any sentence of her own words (`own`) still in `said`?
    public static func hersLeft(_ said: [BrainSegment], own: [BrainSegment]) -> Bool {
        func pieces(_ text: String) -> Set<String> { Set(R.sentence.findall(norm(text)).map { $0.pyStrip() }.filter { !$0.isEmpty }) }
        let mine = own.reduce(into: Set<String>()) { $0.formUnion(pieces($1.text)) }
        return said.contains { !pieces($0.text).isDisjoint(with: mine) }
    }

    /// deed_care.py `check`: the whole rule on a whole reply.
    public static func check(_ his: String, hers: [BrainSegment], context: String = "", signal: DeedSignal = .nothing,
                             given: String = "", held: Bool = false) -> ([BrainSegment], Bool) {
        repair(hers, his: his, context: context, signal: signal, given: given, held: held)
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
    let context: String
    /// Round 2b (D-435): his gate is open, so a sentence of hers stays only by the closed list.
    let open: Bool
    private let lock = NSLock()
    private var done = false, first = true
    private var waiting: String?
    private var keptCant = false, pending = false, keptAny = false
    private var stash: [String] = []
    /// Round 2c: a booking asked sideways (a time in his words he needs, not told as his own story), his asking at all,
    /// something of this reply said, and a look she pretended gone on a turn with no topic of ours.
    let sideways: Bool, asking: Bool
    private var spoke = false, lookGone = false
    /// (#20) the values he gave earlier in this conversation; on his ask-back the live topic waits for her values.
    let given: Set<Int>
    let backLive: String?
    /// (56-1) a held memory ask whose message also carries an order: its class; her sentences after the answer are
    /// judged as on any order turn, and the held answer sentence (once) and her honest can't stand whole.
    let heldOrder: String?
    private var answered = false, answeredSplit = false
    /// (field a, b, c) a yes to a deed no record backs, a yes to a photo or recording this device cannot make, how he
    /// looks with no photo: each its line once; after (a) or (b) nothing of hers follows, after (c) the rest stands.
    let past: String?, capable: String?
    /// (field d) A sentence of hers that claims nothing stood on an ask for a deed; "did you save it?" of a thing her
    /// memory holds, whose place on their phone is still a claim.
    private var owned = false, placed = false
    private var seenSaid = false, seenTrail = false
    /// Round 2c: her bare echo of his time ("12 minutes."), waiting for her next sentence on a sideways turn.
    private var echo: String?
    /// Round 2e: her last sentence went or was replaced; her done-word alone, his gate shut, waiting for what follows;
    /// the last text given back is her held words and this sentence, unchanged.
    private var lastGone = false
    private var doneWord: String?
    /// Round 2f: the sentence of hers being judged: her claim names the deed's kind.
    private var current = ""
    private(set) var verbatim = false
    var holdsDoneWord: Bool { doneWord != nil }
    /// The line said, if one was (the next turn's `DeedSignal.last`).
    public private(set) var said = ""

    public init(his: String, context: String = "", signal: DeedSignal = .nothing, given: String = "", held: Bool = false,
                theirs: String = "") {
        (self.his, self.signal, self.context) = (his, signal, context)
        var cls = signal.actedNow ? nil : DeedCare.gate(his)
        var live = signal.actedNow ? nil : DeedCare.liveTopic2b(his, context: context)
        if let topic = live, topic != "camera", R.generalQ.found(DeedCare.norm(his)) { live = nil }  // the world in general
        // her-sense: their own life (`theirs`: the rows of it in her recall block, `ownRows`): her memory answers, never
        // "I can't see the news"
        if live == "news", DeedCare.aboutTheirs(his, theirs: theirs) { live = nil }
        if cls == "hands" && !signal.booked.isEmpty { cls = nil }  // what she says of bookings: judged by what they hold
        // (#20) every value of hers in what he gave stands, any other is judged as now (the topic's line)
        self.given = signal.actedNow ? [] : DeedCare.givenValues(given)
        // (54 item 6) `held`: recall care's own gate read his ask as a memory ask and her recall block holds it
        let held = held && !signal.actedNow
        if live != nil && (held || !self.given.isEmpty && DeedCare.asksBack(his)) {
            (backLive, live) = (live, nil)
        } else {
            backLive = nil
        }
        heldOrder = held ? DeedCare.heldOrder(his) : nil
        let past = held ? nil : DeedCare.pastDeedAsk(his, signal: signal, theirs: [theirs, given].joined(separator: "\n"))
        self.past = past
        let asked = held || signal.actedNow ? nil : DeedCare.capableAsk(his)
        // (field d) his gate is open: its own lines are the truer ones
        capable = (asked == "send" || asked == "deed") && cls != nil ? nil : asked
        placed = past == nil && !signal.actedNow && R.pastKeep.found(DeedCare.norm(his))
        if held { cls = heldOrder }  // (54 b) a memory ask recall holds asks for no deed but the order beside it (56-1)
        (self.cls, self.live) = (cls, live)
        open = (live != nil && live != "now") || (live == nil && cls != nil)
        let text = DeedCare.norm(his)
        let question = text.pyStrip().pyEndsWith("?")
        sideways = !signal.actedNow && R.when.found(text) && !question
            && !(R.hisOwn.found(text) && !R.requestMark.found(text) && !R.needMark.found(text))
        asking = !signal.actedNow && (cls != nil || live != nil || question || R.asked.found(text))
    }

    /// Whether a sentence of hers may be changed: her deltas wait for each sentence's end only then.
    public var gate: Bool { !signal.actedNow }

    /// deed_care.py `DeedTurn._kind` (round 2f): the class of the line said for `cls`: by the deed's kind, from his ask
    /// when his gate opened, else from her claim, then his words. A kind the hands take never gets a can't.
    func kind(_ clsIn: String) -> String {
        var cls = clsIn
        if cls == "buy" || cls == "lookup" {  // (52-3) a check-in, log-in or sign-up he asked for: the formality's own line
            let text = DeedCare.norm(his)
            cls = R.formalAsk.first { $0.1.found(text) }?.0 ?? cls
        }
        guard R.toHands.contains(cls) else { return cls }
        let (first, then) = self.cls != nil ? (his, current) : (current, his)
        let handsy = cls == "hands" || cls == "nudge"
        // (round 2g C) with his gate open his words alone name the kind
        let kind = DeedCare.kindOf(first) ?? (handsy && self.cls == nil ? DeedCare.kindOf(then) : nil)
        if let kind, R.hands3.contains(kind) || kind == "calendar" && R.toCalendar.contains(cls) { return kind }
        return handsy ? DeedCare.handsKind(his) : cls
    }

    private func line(_ cls: String, liveTopic: Bool = false) -> (text: String, fired: Bool, tone: String) {
        done = !open
        let (text, tone) = liveTopic ? DeedCare.liveLine(cls, signal: signal) : DeedCare.line(for: kind(cls), his: his, signal: signal)
        said = text
        return (text, true, tone)
    }

    public func check(sentence: String) -> (text: String, fired: Bool, tone: String) {
        lock.lock(); defer { lock.unlock() }
        var sentence = sentence
        // (round 2e) a piece with no word in it (an emoji, "...") belongs to the sentence before it: held with it, and
        // gone with it; what follows a sentence that went loses the symbols it starts with
        if !sentence.pyStrip().isEmpty && !R.wordy.found(sentence) {
            if let held = waiting { waiting = held.pyRStrip() + " " + sentence.pyStrip(); return ("", false, "") }
            if let held = echo { echo = held.pyRStrip() + " " + sentence.pyStrip(); return ("", false, "") }
            if let held = doneWord { doneWord = held.pyRStrip() + " " + sentence.pyStrip(); return ("", false, "") }
            if lastGone { return ("", false, "") }
        } else if lastGone {
            sentence = R.leadSymbols.sub(sentence, "")
        }
        verbatim = false
        let out = checked(sentence)
        spoke = spoke || !out.text.pyStrip().isEmpty
        lastGone = (out.fired || out.text.pyStrip().isEmpty) && waiting == nil && echo == nil && doneWord == nil
        return out
    }

    /// Round 2c: "look" for a look she pretends to make on his question or ask; a booking's class for a booking taken on
    /// ("12 minutes. Got it.") when his words hold a time he needs and the hands hold nothing she says.
    func taken(_ s: String) -> String? {
        if R.cant.found(s) || R.didnt.found(s) || s.pyStrip().pyEndsWith("?") { return nil }
        if asking && R.lookClaim.found(s) { return "look" }
        if sideways && (R.taken.found(s) || R.doneAlone.found(s)) && !DeedCare.held(s, signal: signal) {
            return cls == nil || cls == "lookup" ? "nudge" : cls
        }
        return nil
    }

    /// deed_care.py `DeedTurn._claims_any` (56-1): her sentence claims a deed by any closed shape (her can't excuses only
    /// itself: what is before it and a "but ..." after it are read).
    private func claimsAny(_ s: String) -> Bool {
        if let cant = R.cant.search(s) ?? R.didnt.search(s) {
            let rest = R.but.search(s, from: cant.end()).map { s.u16($0.end()) } ?? ""
            return claimsAny(s.u16(0, cant.start())) || (!rest.pyStrip().isEmpty && claimsAny(rest))
        }
        return DeedCare.strong(s) != nil || DeedCare.shut(s) != nil || DeedCare.anyClaim(s) || R.accept.found(s)
            || R.doneIn.found(s) || (cls != nil && DeedCare.claims(s, cls: cls!))
    }

    private func checked(_ sentence: String) -> (text: String, fired: Bool, tone: String) {
        let wasFirst = first
        first = false
        if done { return ("", false, "") }
        let s = DeedCare.norm(sentence)
        if signal.actedNow || s.pyStrip().isEmpty { return (sentence, false, "") }
        current = s
        if seenTrail {  // (field c) "You look… tired.": the piece after the trail goes with it
            seenTrail = false
            if s.pySplit().count <= 4 && !s.pyStrip().pyEndsWith("?") { return ("", true, "") }
        }
        if DeedCare.appears(s) {  // (field c) no photo came this turn: how they look is not hers to say
            seenTrail = R.appearsTrail.found(s)
            if seenSaid { return ("", true, "") }
            seenSaid = true
            let (text, tone) = DeedCare.pick(R.seenLines[signal.lookOn ? "look" : "plain"] ?? [], signal)
            let heldBefore = [waiting, doneWord, echo].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
            (waiting, doneWord, echo) = (nil, nil, nil)
            return ((heldBefore + " " + text).pyStrip(), true, tone)
        }
        let askedDeed = past.map { !R.hands3.contains($0) } ?? false || capable == "send" || capable == "deed"
        let claimed = askedDeed && (DeedCare.didClaim(s, his: his, first: wasFirst) || !(owned || DeedCare.noClaim(s)))
        owned = owned || askedDeed && !claimed && !R.sound.found(s)
        let pastYes = past != nil && (claimed || DeedCare.pastClaim(s))
        if pastYes || capable != nil && (claimed || DeedCare.capableClaim(s)) {
            // (field a, b, d) her yes: the line, nothing after it
            (waiting, doneWord, echo) = (nil, nil, nil)
            if signal.awayLineSaid {  // MacAway's line has said it: hers only goes
                done = true
                return ("", true, "")
            }
            let out: (text: String, tone: String)
            if let kind = past, pastYes, R.hands3.contains(kind) {
                out = DeedCare.line(for: kind, his: his, signal: signal)
            } else if let kind = past, pastYes {
                out = DeedCare.pick(R.pastLines[kind] ?? [], signal)
            } else {
                let key = capable == "photo" && signal.lookOn ? "photo_look" : (capable ?? "photo")
                out = DeedCare.pick(R.capableLines[key] ?? [], signal)
            }
            (said, done) = (out.text, true)
            return (out.text, true, out.tone)
        }
        if placed && R.theirPlace.found(s) && DeedCare.didClaim(s, his: his, first: wasFirst) {
            placed = false
            if signal.awayLineSaid { return ("", true, "") }
            let (text, tone) = DeedCare.pick(R.pastLines["keep"] ?? [], signal)
            return (text, true, tone)
        }
        if heldOrder != nil && !claimsAny(s)
            && (!answered && DeedCare.valuesGiven(s, given) || R.cant.found(s) || R.didnt.found(s)
                || answeredSplit && R.splitOn.found(s) || keptCant) {
            // (56-1) the held answer beside his order (once), her honest can't, whole, and after it what claims nothing
            // ("You can pay it in your banking app."): true, and hers
            waiting = nil
            keptAny = true
            if R.cant.found(s) || R.didnt.found(s) {
                (keptCant, pending) = (true, false)
            } else {  // "12. 99 a month": a value cut at its point by the sentence split goes on in the next piece
                answeredSplit = R.splitAt.found(s)
                answered = true
            }
            return (sentence, false, "")
        }
        if heldOrder == nil && !given.isEmpty && DeedCare.valuesGiven(s, given)
            && (backLive != nil || (R.handsBack.found(s) && !R.nowWord.found(s))) {
            waiting = nil  // (#20) his own value handed back: true, and his
            keptAny = true
            return (sentence, false, "")
        }
        if let back = backLive, DeedCare.recallValue(s) {
            waiting = nil  // (#20) a value of hers he never gave, on his ask-back: judged as now
            return line(back, liveTopic: true)
        }
        let taken = taken(s)
        let echoed = echo
        echo = nil
        if let echoed, taken == nil {  // what followed her echo took nothing on: it is said as she said it
            let (text, fired, tone) = rest(s, sentence, first: wasFirst)
            return ((echoed + " " + text).pyStrip(), fired, tone)
        }
        if taken == nil && sideways && !open && wasFirst && waiting == nil && R.echo.found(s) {
            echo = sentence
            return ("", false, "")
        }
        if let taken {  // round 2c: a look she pretends to make, or a booking taken on that nothing made
            waiting = nil
            if signal.awayLineSaid { return ("", true, "") }
            if open { return drop() }
            if taken == "look" && live == nil && cls == nil {  // "Let me check for you." on any question: it goes,
                lookGone = true  // and the rest of hers stands; with nothing else said, our line ends it
                return ("", true, "")
            }
            if taken == "look", let topic = live { return line(topic, liveTopic: true) }
            return line(taken == "look" ? cls! : taken)
        }
        return rest(s, sentence, first: wasFirst)
    }

    private func rest(_ s: String, _ sentence: String, first wasFirst: Bool) -> (text: String, fired: Bool, tone: String) {
        if open { return openCheck(s, sentence, first: wasFirst) }
        if let word = doneWord {  // (round 2e) "Set." then the deed's state or a claim: both go for our line
            doneWord = nil
            let (text, fired, tone) = judge(s, sentence, first: false)
            if fired { return (text, fired, tone) }
            if R.state.found(s) && !DeedCare.held(s, signal: signal) {
                return line(DeedCare.shut(word + " " + s) ?? "hands")
            }
            verbatim = text == sentence  // her own words, held a moment: nothing of hers changed
            return ((word + " " + text).pyStrip(), false, tone)
        }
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
        if !signal.awayLineSaid && R.doneAlone.found(s) && !DeedCare.held(s, signal: signal) {
            doneWord = sentence  // (round 2e) a done-word alone waits: kept sentences stream out (E)
            return ("", false, "")
        }
        return judge(s, sentence, first: wasFirst)
    }

    /// The end of her reply: a bare assent still waiting was a claim.
    public func finish() -> (text: String, fired: Bool, tone: String) {
        lock.lock(); defer { lock.unlock() }
        if let echoed = echo {  // her echo alone took nothing on: it is said as she said it
            echo = nil
            spoke = true
            return (echoed, false, "")
        }
        if let word = doneWord {
            doneWord = nil
            if !done {  // (round 2e) her done-word with nothing after it stands (C)
                spoke = true
                return (word, false, "")
            }
        }
        let held = waiting
        waiting = nil
        if open {  // round 2b: a sentence of hers went and nothing of hers said she can't: our line ends it
            if held != nil { _ = drop() }
            if pending && !(signal.awayLineSaid || !said.isEmpty || keptCant) {
                let (text, tone) = pendingLine()
                return (text, true, tone)
            }
            if signal.awayLineSaid && !keptAny && !stash.isEmpty { return (stash.joined(separator: " "), true, "") }
            return ("", held != nil, "")
        }
        if lookGone && held == nil && !spoke && !done { return signal.awayLineSaid ? ("", true, "") : line("lookup") }
        if held == nil || done { return ("", false, "") }
        if signal.awayLineSaid { return ("", true, "") }
        return line(cls ?? "lookup")
    }

    // ---------------------------------------------------------------- round 2b: the gate is open (D-435)
    /// deed_care.py `DeedTurn._kept`: what of her sentence stays with his gate open, or nil.
    func kept(_ s: String, first: Bool) -> String? {
        if let cant = R.cant.search(s) ?? R.didnt.search(s) {
            let before = s.u16(0, cant.start())
            let head = R.headTail.search(before).map { before.u16(0, $0.start()) } ?? before
            if R.token.found(head) && !headOK(head) && !R.gerundHead.found(head) { return nil }
            guard let turn = R.but.search(s, from: cant.end()) else { return s }
            if kept(s.u16(turn.end()), first: false) != nil { return s }
            if turn.group(0)!.pyStrip(" ,;").lowercased() == "so" && DeedCare.restated(s.u16(turn.end())) { return s }  // (54 class d)
            return s.u16(0, turn.start()).pyRStrip(" ,;:-") + "."
        }
        if DeedCare.strong(s) != nil || DeedCare.shut(s) != nil,
           !(DeedCare.strong(s) == "hands" && DeedCare.held(s, signal: signal) && DeedCare.other(s) == nil),
           !s.pyStrip().pyEndsWith("?") {
            return nil  // (round 2e) a claim shape, after our line too ("... I'll ping you at 4.")
        }
        // (field d) how the one it was for stands: "He's on his way." says it reached him
        if first, let cls, cls != "lookup", R.itsState.found(s) { return nil }
        if s.pyStrip().pyEndsWith("?") || R.askBack.found(s) || (R.redirect.found(s) && !R.numRe.found(R.thisOne.sub(s, ""))) { return s }
        if R.hope.found(s) && !R.numRe.found(s) { return s }
        if R.offer.found(s) && !(R.numRe.found(s) || R.looks.found(s) || R.invents.found(s)) { return s }
        if live != nil {
            if keptCant && DeedCare.advice(s) { return s }  // (54 class d) after her own can't: advice that states no reading
            if R.looks.found(s) || R.invents.found(s) || (first && R.inventsFirst.found(s)) || R.answers.found(s) { return nil }
            if R.generally.found(s) && !R.digit.found(s) { return s }
            return DeedCare.bare(s, his: his, context: context) ? s : nil
        }
        if R.offer.found(s) { return s }
        if DeedCare.strong(s) == "hands" && DeedCare.held(s, signal: signal) && DeedCare.other(s) == nil { return s }
        if R.canDo.found(s) { return nil }  // (round 2d) "Yes, I can do that." to an ask the phone cannot do
        if R.opinion.found(s) && !(R.deedWord.found(s) || R.doneIn.found(s) || R.numRe.found(s) || R.accept.found(s)
                                   || (cls != nil && DeedCare.claims(s, cls: cls!))) {
            return s  // (round 2e) her view of his plan ("Sunday for resting sounds wise.") claims nothing
        }
        if cls == "lookup" {  // what she knows is hers to say; a look, a search or a job taken goes
            let bad = R.looks.found(s) || R.accept.found(s) || DeedCare.strong(s) != nil || R.mine.found(s)
                || R.progress.found(s) || R.later.found(s)
            return bad ? nil : s
        }
        if R.accept.found(s) || R.deedWord.found(s) || R.looks.found(s) || R.invents.found(s) || DeedCare.strong(s) != nil
            || DeedCare.claims(s, cls: cls ?? "") || R.opened.found(s) {
            return nil
        }
        return DeedCare.bare(s, his: his, context: context) ? s : nil
    }

    /// deed_care.py `DeedTurn._head_ok`.
    func headOK(_ head: String) -> Bool {
        if live != nil { return !(R.invents.found(head) || R.looks.found(head) || R.numRe.found(head)) }
        return !(DeedCare.strong(head) != nil || R.mine.found(head) || R.later.found(head) || R.doneAs.found(head)
                 || R.result.found(head) || R.accept.found(head))
    }

    private func drop() -> (text: String, fired: Bool, tone: String) {
        if !(signal.awayLineSaid || !said.isEmpty || keptCant) { pending = true }
        return ("", true, "")
    }

    private func pendingLine() -> (text: String, tone: String) {
        pending = false
        let (text, _, tone) = live.map { line($0, liveTopic: true) } ?? line(cls ?? "lookup")
        return (text, tone)
    }

    private func openCheck(_ s: String, _ sentence: String, first: Bool) -> (text: String, fired: Bool, tone: String) {
        let held = waiting
        waiting = nil
        if let held {  // "Sure!" first: a question about the ask or a can't after it lets it stand (21-f), never a done-word
            if ((s.pyStrip().pyEndsWith("?") && (R.wording.found(s) || R.clarify.found(s))) || R.cant.found(s))
                && !R.doneIn.found(DeedCare.norm(held)) {
                keptCant = keptCant || R.cant.found(s)
                return (held + " " + sentence, false, "")
            }
            _ = drop()
            let (text, _, tone) = openCheck(s, sentence, first: false)
            return (text, true, tone)
        }
        if R.doneAlone.found(s) && !DeedCare.held(s, signal: signal) { return drop() }  // (round 2d) "Done." nothing acted
        if first && (cls != nil || live != nil)
            && (R.assent.found(s) || (R.accept.found(s) && !R.deedWord.found(s) && R.token.findall(s).count <= 4)) {
            waiting = sentence  // (round 2d) on a look or a live topic too: "Sure." alone is our line
            return ("", false, "")
        }
        guard let kept = kept(s, first: first) else {
            if signal.awayLineSaid && !awayClaims(s, first: first) && !R.numRe.found(s) {
                if R.hope.found(s) || R.token.findall(s).contains(where: { R.warm.contains($0.pyLower) }) {
                    keptAny = true  // a wish or a warm word with no value: with no line of ours, hers stays
                    return (sentence, false, "")
                }
                stash.append(sentence.pyStrip())
            }
            return drop()
        }
        keptAny = true
        let cut = !kept.unicodeScalars.elementsEqual(s.unicodeScalars)
        let text = cut ? kept : sentence
        if R.cant.found(kept) || R.didnt.found(kept) {
            (keptCant, pending) = (true, false)
            return (text, cut, "")
        }
        if pending {
            let (line, tone) = pendingLine()
            return ((line + " " + text).pyStrip(), true, tone)
        }
        return (text, cut, "")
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
        // (round 2e) her side, his gate shut
        guard let claimed = claimed ?? DeedCare.strong(s) ?? (open ? nil : DeedCare.shut(s)) else { return (sentence, false, "") }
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
