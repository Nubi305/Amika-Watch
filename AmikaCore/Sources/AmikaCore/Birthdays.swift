import Foundation

// Birthdays and "our dates" (docs/research/REPO_SWEEP_2026-12.md idea #9, the dates part; ideas from LightMem and
// proactive-agent-loop, rebuilt here, R-017). Three sources:
// - What they say: "my mom's birthday is March 3", "tomorrow is Sam's birthday", "today is my birthday". Each date is
//   read against the real timestamp of the message it came from (its turn's time, never the time it is read), so
//   "tomorrow" on a message sent the 2nd is the 3rd even if it is filed later.
// - Their contacts' birthdays, only when iOS already allows Contacts (the phone side reads them; nothing is asked).
// - Our dates: the first day they talked with her.
// Each is marked once a year through the one proactive gate (kind .birthday: counted in the 2 a day, ruling D-66001 as
// the lead set it for this round), in fixed words with no model call. Work is done at write time (a turn's words,
// the app's return to the front): memory-time's nightly pass is the one nightly pass, and this hooks into it once it
// lands. The list shows on the memory screen with Forget; Delete All removes it.

public struct DateToRemember: Sendable, Equatable, Codable, Identifiable {
    public enum Source: String, Sendable, Codable { case contacts, told, ours }
    public enum Kind: String, Sendable, Codable { case birthday, anniversary, firstTalk }

    /// Stable: the contact's id, "told-<kind>-<who>" or "ours-first-talk". A newer telling of the same key replaces it.
    public var key: String
    /// Whose it is, as they called them ("Mom", "your sister", "Sam"); empty for their own (and ours).
    public var who: String
    public var kind: Kind
    public var month: Int
    public var day: Int
    /// Known only for our dates (the year they first talked).
    public var year: Int?
    public var source: Source
    /// The real timestamp of the message it came from (told and ours).
    public var toldAt: Date?
    /// The turn it came from: a late crisis flag on that turn drops it (D-67001, crisis-late).
    public var turnId: String?
    /// Their sentence, cut short, for the memory screen's "from what you said".
    public var words: String?

    public var id: String { key }

    public init(key: String, who: String, kind: Kind, month: Int, day: Int, year: Int? = nil, source: Source,
                toldAt: Date? = nil, turnId: String? = nil, words: String? = nil) {
        (self.key, self.who, self.kind, self.month, self.day, self.year) = (key, who, kind, month, day, year)
        (self.source, self.toldAt, self.turnId, self.words) = (source, toldAt, turnId, words)
    }
}

extension DateToRemember {
    /// Someone her memory holds as dead, estranged or hurt (or it can't be read): she doesn't bring up their day.
    func sore(_ care: CareSubjects) -> Bool { !who.isEmpty && (care.touches(who) || words.map(care.touches) ?? false) }
}

public struct BirthdayNudge: Sendable, Equatable {
    /// One per date per year: "amika-date-h<hash of the key>-<year>" (review-53: no name in what outlives a Forget).
    public var identifier: String
    public var fireAt: Date
    public var text: String
    public var date: DateToRemember
    /// The occasion's day (the nudge rings on it or the day before).
    public var on: Date
    /// "Tomorrow is ...": it rings the day before.
    public var dayBefore: Bool = false

    /// The gate holds it no later than this (review-53): a day-before line never rings on the day itself ("Tomorrow is
    /// Pell's birthday" on the birthday); the day's own line not after its day.
    public func latest(calendar cal: Calendar) -> Date {
        let day = cal.startOfDay(for: on)
        return dayBefore ? day : (cal.date(byAdding: .day, value: 1, to: day) ?? day)
    }
}

public enum Birthdays {
    /// Her line rings at 10 in the morning (local wall clock).
    public static let hour = 10
    /// Booked when it rings within this many days (each later write or return to the front books the rest).
    public static let lookAhead = 8
    public static let prefix = "amika-date-"
    public static let maxBooked = 32
    public static let wordsKept = 120

    // MARK: - What they say

    static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    static let month = #"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"#
    static let monthDay = PyRe(#"\b"# + month + #"\.?\s+(?:the\s+)?(\d{1,2})(?:st|nd|rd|th)?\b"#, [.i])
    static let dayMonth = PyRe(#"\b(?:the\s+)?(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?"# + month + #"\b"#, [.i])
    static let relative = PyRe(#"\b(today|tonight|tomorrow|yesterday)\b"#, [.i])
    static let whoseRe = PyRe(#"\b((?:[Mm]y|[Oo]ur)\s+[a-z][a-z'-]*(?:\s+[a-z][a-z'-]*)?|[A-Z][a-zA-Z'-]+)(?:'s|’s|s'|s’)\s+(?:birthday|bday|b-day|anniversary)"#)
    static let theirOwn = PyRe(#"\b(?:my|our)\s+(?:birthday|bday|b-day|anniversary)\b"#, [.i])
    /// A one-off around the day ("the birthday party on Saturday") is not the yearly date; nor is a wish or a doubt.
    static let notTheDate = PyRe(#"\b(?:party|dinner|gift|present|card|cake|plans?|forgot|forget|wish|if|was\s+not|isn't|is\s+not|not\s+on)\b"#, [.i])

    /// The yearly dates in one message of theirs, read against `at`, the message's own time.
    public static func heard(_ words: String, turnId: String?, at: Date, calendar cal: Calendar) -> [DateToRemember] {
        var out: [DateToRemember] = []
        for sentence in sentences(words) {
            let lower = sentence.lowercased()
            guard !sentence.hasSuffix("?") else { continue }
            let kind: DateToRemember.Kind
            if lower.contains("birthday") || lower.contains("bday") || lower.contains("b-day") { kind = .birthday }
            else if lower.contains("anniversary") { kind = .anniversary }
            else { continue }
            guard !notTheDate.found(sentence) else { continue }
            let who: String
            if let named = whose(sentence) { who = named }
            else if theirOwn.found(sentence) { who = "" }
            else { continue }  // "the birthday is May 3": whose, unsaid
            guard let (m, d) = date(in: sentence, at: at, calendar: cal) else { continue }
            let owner = who.isEmpty ? "you" : who.lowercased()
            let key = "told-\(kind.rawValue)-" + safe(owner)
            out.removeAll { $0.key == key }
            out.append(DateToRemember(key: key, who: who, kind: kind, month: m, day: d, source: .told, toldAt: at,
                                      turnId: turnId, words: String(sentence.prefix(wordsKept))))
        }
        return out
    }

    static func sentences(_ text: String) -> [String] {
        var out: [String] = [], cur = ""
        for ch in text {
            cur.append(ch)
            if ch == "." || ch == "!" || ch == "?" || ch == "\n" {
                let s = cur.trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty { out.append(s) }
                cur = ""
            }
        }
        let s = cur.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.isEmpty { out.append(s) }
        return out
    }

    /// The month and day a sentence names: written out ("March 3", "the 3rd of March") or said relative to the
    /// message's time ("today", "tomorrow", "yesterday").
    static func date(in sentence: String, at: Date, calendar cal: Calendar) -> (Int, Int)? {
        func monthNumber(_ s: String) -> Int { (months.firstIndex(of: String(s.lowercased().prefix(3))) ?? -1) + 1 }
        if let m = monthDay.search(sentence), let name = m.group(1), let d = Int(m.group(2) ?? "") {
            let mo = monthNumber(name)
            return valid(mo, d) ? (mo, d) : nil
        }
        if let m = dayMonth.search(sentence), let name = m.group(2), let d = Int(m.group(1) ?? "") {
            let mo = monthNumber(name)
            return valid(mo, d) ? (mo, d) : nil
        }
        if let m = relative.search(sentence), let word = m.group(1)?.lowercased() {
            let shift = word == "tomorrow" ? 1 : word == "yesterday" ? -1 : 0
            guard let day = cal.date(byAdding: .day, value: shift, to: cal.startOfDay(for: at)) else { return nil }
            return (cal.component(.month, from: day), cal.component(.day, from: day))
        }
        return nil
    }

    static func valid(_ month: Int, _ day: Int) -> Bool {
        guard (1...12).contains(month) else { return false }
        return (1...(month == 2 ? 29 : [4, 6, 9, 11].contains(month) ? 30 : 31)).contains(day)
    }

    /// "Mom's birthday" → "Mom"; "my sister's birthday" → "your sister"; "my birthday" → nil (theirs: the caller).
    static func whose(_ text: String) -> String? {
        guard let m = whoseRe.search(text), var who = m.group(1) else { return nil }
        let lower = who.lowercased()
        if ["it", "that", "this", "what", "when", "today", "tomorrow", "yesterday"].contains(lower) { return nil }
        if lower.hasPrefix("my ") { who = "your " + who.dropFirst(3) }
        if lower.hasPrefix("our ") { who = "your " + who.dropFirst(4) }
        return String(who.prefix(40))
    }

    // MARK: - Our dates

    public static let firstTalkKey = "ours-first-talk"

    /// The first day they talked with her, from that turn's real time.
    public static func firstTalk(at: Date, calendar cal: Calendar) -> DateToRemember {
        let c = cal.dateComponents([.year, .month, .day], from: at)
        return DateToRemember(key: firstTalkKey, who: "", kind: .firstTalk, month: c.month ?? 1, day: c.day ?? 1,
                              year: c.year, source: .ours, toldAt: at)
    }

    // MARK: - When each is marked

    /// The next time `date` comes round on or after `from`'s day (Feb 29 is Feb 28 in other years).
    public static func next(_ date: DateToRemember, from: Date, calendar cal: Calendar) -> Date? {
        let year = cal.component(.year, from: from)
        let today = cal.startOfDay(for: from)
        for y in year...(year + 1) {
            var day = date.day
            if date.month == 2, day == 29, !isLeap(y) { day = 28 }
            guard let d = cal.date(from: DateComponents(year: y, month: date.month, day: day)) else { continue }
            if d >= today { return d }
        }
        return nil
    }

    static func isLeap(_ y: Int) -> Bool { (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 }

    /// Someone else's day rings the day before (time to call or get a card); their own and ours ring on the day.
    public static func ringsDayBefore(_ date: DateToRemember) -> Bool { date.kind != .firstTalk && !date.who.isEmpty }

    /// What to book now: each date's line within `lookAhead`, after `now`, one per date and year; the same person's
    /// birthday from both their contacts and what they said once (what they said wins).
    public static func plan(_ dates: [DateToRemember], now: Date, calendar cal: Calendar) -> [BirthdayNudge] {
        var seen = Set<String>()
        var out: [BirthdayNudge] = []
        let rank: (DateToRemember) -> Int = { $0.source == .contacts ? 1 : 0 }
        for date in dates.sorted(by: { rank($0) < rank($1) }) {
            guard let on = next(date, from: now, calendar: cal) else { continue }
            // someone else's day: the day before; when that time has passed unrung (the day's 2 were spent, the app
            // was closed), the day's own line instead ("Today is ..."), under the same id, so never both
            var dayBefore = ringsDayBefore(date)
            var ringAt: Date? = nil
            if dayBefore, let day = cal.date(byAdding: .day, value: -1, to: on),
               let r = cal.date(bySettingHour: hour, minute: 0, second: 0, of: day), r > now {
                ringAt = r
            } else {
                dayBefore = false
                ringAt = cal.date(bySettingHour: hour, minute: 0, second: 0, of: on)
            }
            guard let ring = ringAt, ring > now, ring.timeIntervalSince(now) <= Double(lookAhead) * 86400 else { continue }
            let year = cal.component(.year, from: on)
            guard let text = dayBefore ? line(date, year: year) : todayLine(date, year: year) else { continue }
            let same = "\(date.kind.rawValue)|\(date.who.lowercased())|\(date.month)-\(date.day)"
            guard seen.insert(same).inserted else { continue }
            out.append(BirthdayNudge(identifier: identifier(date.key, year: year), fireAt: ring, text: text,
                                     date: date, on: on, dayBefore: dayBefore))
        }
        return Array(out.sorted { $0.fireAt < $1.fireAt }.prefix(maxBooked))
    }

    /// Her line, fixed words: "Tomorrow is Sam's birthday." / "Happy birthday!" / "A year ago today, we first talked."
    /// Nil for our first day in its own year (nothing to mark yet).
    public static func line(_ date: DateToRemember, year: Int) -> String? {
        let who = date.who.trimmingCharacters(in: .whitespaces)
        switch date.kind {
        case .firstTalk:
            guard let first = date.year, year > first else { return nil }
            let n = year - first
            return n == 1 ? "A year ago today, we first talked." : "\(n) years ago today, we first talked."
        case .birthday:
            return who.isEmpty ? "Happy birthday!" : "Tomorrow is \(who)'s birthday."
        case .anniversary:
            return who.isEmpty ? "Happy anniversary!" : "Tomorrow is \(who)'s anniversary."
        }
    }

    /// A contact's date as she may name it: the card's name is what someone else may have written (inject-guard), and it
    /// rings as her line and stands in her morning's prompt. Letters, digits and plain marks only; nil when it gives orders.
    static func fromContacts(_ date: DateToRemember) -> DateToRemember? {
        let who = HandsCompose.shown(date.who)
        guard !who.isEmpty, !BrainSanitize.steers(date.who, who), Hands.intent(who) == nil else { return nil }
        var named = date
        named.who = who
        return named
    }

    /// On the day itself: someone else's day ("Today is Sam's birthday."), or theirs and ours as `line` gives them.
    public static func todayLine(_ date: DateToRemember, year: Int) -> String? {
        let who = date.who.trimmingCharacters(in: .whitespaces)
        guard ringsDayBefore(date), !who.isEmpty else { return line(date, year: year) }
        return date.kind == .birthday ? "Today is \(who)'s birthday." : "Today is \(who)'s anniversary."
    }

    /// A date's key as it is kept where it outlives a Forget (what rang, the gate's record, what they forgot): a hash,
    /// never the name (review-53). FNV-1a 64, stable across launches.
    public static func hashed(_ key: String) -> String {
        var h: UInt64 = 14_695_981_039_346_656_037
        for b in key.utf8 { h = (h ^ UInt64(b)) &* 1_099_511_628_211 }
        return "h" + String(h, radix: 16)
    }

    /// Its notification and gate id for a year: "amika-date-h<hash>-<year>".
    public static func identifier(_ key: String, year: Int) -> String { "\(prefix)\(hashed(key))-\(year)" }

    static func safe(_ key: String) -> String {
        String(key.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : "-" }.prefix(48))
    }
}

/// The dates kept on this phone (a private file: they name people), what is booked from them, and what has rung.
public struct DatesBook: Sendable, Equatable, Codable {
    public struct Booked: Sendable, Equatable, Codable {
        public var id: String
        public var key: String
        /// When iOS rings it (the gate's time).
        public var fireAt: Date
        /// The time the date asked for (a newer telling that moves it withdraws and books it again).
        public var ring: Date
    }

    public private(set) var dates: [DateToRemember] = []
    /// Keys they forgot that a source would bring back (a contact's birthday, our first day), hashed (`Birthdays.hashed`):
    /// no name stays after a Forget.
    public private(set) var forgotten: [String] = []
    public private(set) var booked: [Booked] = []
    /// Ids that rang: marked once a year, never booked again.
    public private(set) var marked: [String] = []
    public static let markedKept = 256

    public init() {}

    /// What they said (or our first day): a newer telling of the same key replaces it, and a Forget of it is lifted.
    @discardableResult
    public mutating func told(_ new: [DateToRemember]) -> Bool {
        var changed = false
        for date in new {
            let h = Birthdays.hashed(date.key)
            if date.key == Birthdays.firstTalkKey && (forgotten.contains(h) || dates.contains { $0.key == date.key }) {
                continue  // our first day is set once
            }
            forgotten.removeAll { $0 == h }
            if let i = dates.firstIndex(where: { $0.key == date.key }) {
                if dates[i] != date { dates[i] = date; changed = true }
            } else {
                dates.append(date); changed = true
            }
        }
        return changed
    }

    /// The list for the memory screen: what is kept and their contacts' birthdays not forgotten, by the next to come.
    public func shown(contacts: [DateToRemember], now: Date, calendar cal: Calendar) -> [DateToRemember] {
        let all = live(contacts: contacts)
        let next: (DateToRemember) -> Date = { Birthdays.next($0, from: now, calendar: cal) ?? .distantFuture }
        return all.sorted { (next($0), $0.key) < (next($1), $1.key) }
    }

    func live(contacts: [DateToRemember]) -> [DateToRemember] {
        dates + contacts.compactMap(Birthdays.fromContacts).filter { c in !forgotten.contains(Birthdays.hashed(c.key)) && !dates.contains { $0.key == c.key } }
    }

    /// Forget: the date goes (a contact's birthday or our first day stays gone); returns the booked ids to withdraw.
    public mutating func forget(_ key: String) -> [String] {
        let source = dates.first { $0.key == key }?.source
        dates.removeAll { $0.key == key }
        let h = Birthdays.hashed(key)
        if source != .told, !forgotten.contains(h) { forgotten.append(h) }
        return unbook { $0.key == key }
    }

    /// A late crisis flag on a turn (D-67001): what that turn told goes, and its bookings are withdrawn.
    public mutating func dropTurn(_ turnId: String) -> [String] {
        let keys = Set(dates.filter { $0.turnId == turnId }.map(\.key))
        guard !keys.isEmpty else { return [] }
        dates.removeAll { keys.contains($0.key) }
        return unbook { keys.contains($0.key) }
    }

    /// A care episode began: every line booked and not yet rung is withdrawn (a later pass may book it again if it is
    /// still ahead and the episode is over).
    public mutating func inCare(now: Date) -> [String] { unbook { $0.fireAt > now } }

    /// This pass: what rang is marked; returns what to book (not booked, not marked) and what to withdraw (booked but
    /// no longer planned: forgotten, or its date changed).
    public mutating func plan(contacts: [DateToRemember], now: Date, calendar cal: Calendar, care: CareSubjects = .none)
        -> (book: [BirthdayNudge], withdraw: [String]) {
        for b in booked where b.fireAt <= now { mark(b.id) }
        booked.removeAll { $0.fireAt <= now }
        let nudges = Birthdays.plan(live(contacts: contacts).filter { !$0.sore(care) }, now: now, calendar: cal)
        let planned = Dictionary(nudges.map { ($0.identifier, $0.fireAt) }, uniquingKeysWith: { a, _ in a })
        let withdraw = unbook { planned[$0.id] != $0.ring }
        let have = Set(booked.map(\.id)).union(marked)
        return (nudges.filter { !have.contains($0.identifier) }, withdraw)
    }

    /// iOS took it at `at` (the gate's time, which a quiet window may move).
    public mutating func booked(_ nudge: BirthdayNudge, at: Date) {
        booked.removeAll { $0.id == nudge.identifier }
        booked.append(Booked(id: nudge.identifier, key: nudge.date.key, fireAt: at, ring: nudge.fireAt))
    }

    /// The gate skipped it: marked for this year, so it is not asked again every pass.
    public mutating func skipped(_ nudge: BirthdayNudge) { mark(nudge.identifier) }

    private mutating func mark(_ id: String) {
        guard !marked.contains(id) else { return }
        marked.append(id)
        if marked.count > Self.markedKept { marked.removeFirst(marked.count - Self.markedKept) }
    }

    private mutating func unbook(_ match: (Booked) -> Bool) -> [String] {
        let ids = booked.filter(match).map(\.id)
        booked.removeAll(where: match)
        return ids
    }
}

extension ProactiveItem {
    /// A date's line for the gate: one-shot (in the quiet window it waits for its end), counted in the day's 2.
    public static func birthday(_ nudge: BirthdayNudge) -> ProactiveItem {
        ProactiveItem(id: nudge.identifier, kind: .birthday, topic: "date-" + Birthdays.hashed(nudge.date.key), text: nudge.text,
                      at: nudge.fireAt, need: .normal)
    }
}
