import Foundation

// Her own notes (docs/research/REPO_SWEEP_2026-12.md idea #8, her promises; ideas from Miru, rebuilt here, R-017).
// A note she leaves herself to raise something later, apart from their reminders (which are theirs and ring as they
// set them). Two ways in, both read from words, never written by her model:
// - They ask her to: "ask me tomorrow how the interview went", "check in with me about the move tonight", "bring up
//   the budget later". Her answer is fixed words.
// - She said she would, in her own reply: "I'll ask you tomorrow how it went". These are memory-time's promises
//   (MemoryStore.promises, read from her recorded replies): the one source of truth and the one list on the memory
//   screen (review-53). Her notes only book them (`HerNotes.fromPromise`, `NotesBook.syncPromises`) and mark one raised
//   once it rang; a promise that leaves that store (Forget, Delete All, a barge-in, a flag) is withdrawn.
// Each is raised once, at its time, in fixed words, through the one proactive gate as kind .herNote: hers, unprompted,
// so counted in the day's 2, and held in quiet hours, a care episode and the check-in window after a flagged turn
// (R-2200). A flagged turn leaves no note; a late flag on its turn drops it (D-67001, crisis-late). The notes show on
// the memory screen with Forget; Delete All removes them. Times are read against the message's own time.

public struct HerNote: Sendable, Equatable, Codable, Identifiable {
    public enum Source: String, Sendable, Codable {
        /// They asked her to raise it.
        case asked
        /// She said she would, in her reply (memory-time's promise; `promiseN` is its index in that reply).
        case promised
    }

    public var id: String
    /// What to raise, in the words it came in ("how the interview went").
    public var about: String
    public var raiseAt: Date
    public var source: Source
    public var madeAt: Date
    public var turnId: String?
    /// A promise's index in her reply (memory-time's `MemoryPromise.n`); nil for one they asked for.
    public var promiseN: Int?
    /// A promise's origin (review-53): true when the person's own turn asked her for it ("remind me to ...", "check in
    /// with me ..."), false when only she inferred it from her reply. Nil for a note they asked for (`source == .asked`).
    public var askedFor: Bool?

    /// Theirs (asked for), so not counted in the day's 2 (`ProactiveKind.herNoteAsked`); hers alone counts.
    public var theirs: Bool { source == .asked || askedFor == true }

    public init(id: String, about: String, raiseAt: Date, source: Source, madeAt: Date, turnId: String?, promiseN: Int? = nil) {
        (self.id, self.about, self.raiseAt, self.source, self.madeAt, self.turnId) = (id, about, raiseAt, source, madeAt, turnId)
        self.promiseN = promiseN
    }
}

public enum HerNotes {
    public static let prefix = "amika-note-"
    public static let maxNotes = 20
    public static let aboutLimit = 100
    /// Booked when it is raised within this many days (each return to the front books on).
    public static let lookAhead = 8
    /// The morning hour for "tomorrow", a weekday or "next week" (local wall clock).
    public static let morningHour = 10
    /// "tonight", "this evening".
    public static let eveningHour = 19
    /// "later", "later today".
    public static let laterHours = 3
    /// One not raised by then (held every day by the budget, care or quiet) is let go.
    public static let keepDays = 14

    // MARK: - When

    static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    static let when = #"(tomorrow(?:\s+(?:morning|evening|night))?|tonight|this\s+evening|this\s+afternoon|later(?:\s+today|\s+on)?|next\s+week|(?:on\s+)?(?:sunday|monday|tuesday|wednesday|thursday|friday|saturday)|in\s+(?:a|an|one|two|three|\d{1,2})\s+(?:hours?|days?))"#

    /// The time a when-phrase means, read against `at` (the message's own time); nil when it is not ahead.
    public static func time(_ phrase: String, at: Date, calendar cal: Calendar) -> Date? {
        let p = phrase.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let today = cal.startOfDay(for: at)
        func on(_ day: Date, _ hour: Int) -> Date? { cal.date(bySettingHour: hour, minute: 0, second: 0, of: day) }
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today) ?? today
        var out: Date?
        if p.hasPrefix("tomorrow") {
            out = on(tomorrow, p.hasSuffix("evening") || p.hasSuffix("night") ? eveningHour : morningHour)
        } else if p == "tonight" || p == "this evening" {
            out = on(today, eveningHour)
        } else if p == "this afternoon" {
            out = on(today, 15)
        } else if p.hasPrefix("later") {
            out = at.addingTimeInterval(Double(laterHours) * 3600)
        } else if p == "next week" {
            out = cal.date(byAdding: .day, value: 7, to: today).flatMap { on($0, morningHour) }
        } else if p.hasPrefix("in ") {
            let parts = p.split(separator: " ")
            let words = ["a": 1, "an": 1, "one": 1, "two": 2, "three": 3]
            guard parts.count == 3, let n = Int(parts[1]) ?? words[String(parts[1])], n > 0 else { return nil }
            if parts[2].hasPrefix("hour") { out = at.addingTimeInterval(Double(n) * 3600) }
            else { out = cal.date(byAdding: .day, value: n, to: today).flatMap { on($0, morningHour) } }
        } else {
            let name = p.hasPrefix("on ") ? String(p.dropFirst(3)) : p
            guard let wd = weekdays.firstIndex(of: name) else { return nil }
            let now = cal.component(.weekday, from: at) - 1
            var ahead = (wd - now + 7) % 7
            if ahead == 0 { ahead = 7 }  // "on Monday" said on a Monday: the next one
            out = cal.date(byAdding: .day, value: ahead, to: today).flatMap { on($0, morningHour) }
        }
        guard let out, out > at else { return nil }
        return out
    }

    // MARK: - Their ask

    static let askRe = PyRe(#"^\s*(?:(?:please|ok(?:ay)?|amika|hey amika)[\s,]+)*(?:can\s+you\s+|could\s+you\s+|will\s+you\s+)?(?:ask\s+me|check\s+in(?:\s+with\s+me)?|bring\s+(?:it\s+)?up|remind\s+yourself\s+to\s+ask\s+me)\s+(.+?)\s*[.!?]*\s*$"#, [.i])

    /// They asked her to raise something later: (about, time), or nil. "remind me …" is their own reminder, never this.
    public static func asked(_ text: String, at: Date, calendar cal: Calendar) -> (about: String, at: Date)? {
        guard !text.contains("?") || text.lowercased().hasPrefix("can you") || text.lowercased().hasPrefix("could you") || text.lowercased().hasPrefix("will you"),
              let m = askRe.search(text), let rest = m.group(1) else { return nil }
        return split(rest.trimmingCharacters(in: CharacterSet(charactersIn: "?")), at: at, calendar: cal)
    }

    // MARK: - Her promise (memory-time's store)

    /// A promise from memory-time's store as a note to book, or nil (review-53 MUST 1). Only a promise to ask or check
    /// in that names a time is booked ("I'll ask you tomorrow how the exam went", "I'll check in tonight"): her own
    /// sentence is the line, and from a notification she can only ask. "I'll look into that for you" or "I'll let you
    /// know if I hear anything" is never booked: memory-time raises those lightly, in her words, inside a talk
    /// (`MemoryRules.promiseLine`). Raised at the time it names, read against when she said it, never sooner than
    /// `MemoryRules.promiseAfter` after it (memory-time's `duePromise` rule).
    public static func fromPromise(turnId: String, n: Int, text: String, saidAt: Date, askedFor: Bool,
                                   calendar cal: Calendar) -> HerNote? {
        guard askOrCheckIn.search(text) != nil, let w = whenRe.search(text), let phrase = w.group(1),
              let named = time(phrase, at: saidAt, calendar: cal) else { return nil }
        let at = max(named, saidAt.addingTimeInterval(MemoryRules.promiseAfter))
        // Her sentence without its time words: it rings on the day she meant, where "tomorrow" would be wrong (review-53).
        var said = (text.u16(0, w.start()) + " " + text.u16(w.end())).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        for p in [" .", " ,", " !", " ?", " ;"] { said = said.replacingOccurrences(of: p, with: String(p.dropFirst())) }
        var note = HerNote(id: "promise-\(n)-\(turnId)", about: String(said.prefix(aboutLimit)), raiseAt: at, source: .promised,
                           madeAt: saidAt, turnId: turnId, promiseN: n)
        note.askedFor = askedFor
        return note
    }

    /// Her promise is to ask them or check in with them (what a notification can do), not to do something herself.
    static let askOrCheckIn = PyRe(#"\b(?:I'll|I\s+will|I'm\s+going\s+to|let\s+me)\s+(?:(?:make\s+sure\s+to|be\s+sure\s+to|definitely|also)\s+)?(?:ask(?:\s+you)?|remind\s+you|check\s+(?:in|back)|follow\s+up(?:\s+with\s+you)?|see\s+how)\b"#, [.i])

    /// A request aimed at her, at the start of one of their sentences, in the shape `asked` reads: "remind me ...",
    /// "ask me ...", "check in with me ...", "can you remind me ...", "please follow up with me ...". Never a negation
    /// ("don't remind me about the exam") or an aside ("I have to make sure I sleep"), review-53 MUST 2.
    static let askRequest = PyRe(#"^\s*(?:(?:please|ok(?:ay)?|amika|hey\s+amika|so|and)[\s,]+)*(?:(?:can|could|will|would)\s+you\s+(?:please\s+)?)?(?:remind\s+me|ask\s+me|check\s+(?:in|back)\s+(?:with|on)\s+me|follow\s+up\s+with\s+me|bring\s+(?:it\s+|that\s+|this\s+)?up)\b"#, [.i])

    /// A promise's origin, from the person's words in its turn: did a sentence of theirs ask her to raise something
    /// later ("remind me to call Ode tomorrow", "can you check in with me after the shift tomorrow?")? Only a request
    /// aimed at her that is about later counts: one that names a time in the same sentence, as `asked` needs. "Remind me what we said
    /// about the recipe?" or "Ask me anything, I'm bored." asks nothing for later, so her promise there is hers and
    /// counted (review-53 fourth check). Else she only inferred it ("I'll ask you how it went").
    public static func askedFor(userText: String?) -> Bool {
        guard let text = userText, !text.isEmpty else { return false }
        // `asked` itself needs a time phrase, so a request with one in the same sentence covers what `asked` reads
        return text.split(whereSeparator: { ".!?;\n".contains($0) }).contains {
            askRequest.search(String($0)) != nil && whenRe.search(String($0)) != nil
        }
    }

    static let whenRe = PyRe(#"(?:^|\s|,)"# + when + #"(?=$|[\s,.!?])"#, [.i])
    static let lead = PyRe(#"^(?:about|on|how|whether|if|what|when|the)\b"#, [.i])

    /// "tomorrow how the interview went" / "about the move tonight" → ("how the interview went", time).
    static func split(_ rest: String, at: Date, calendar cal: Calendar) -> (about: String, at: Date)? {
        guard let w = whenRe.search(rest), let phrase = w.group(1), let time = time(phrase, at: at, calendar: cal) else { return nil }
        var about = (rest.u16(0, w.start()) + " " + rest.u16(w.end())).trimmingCharacters(in: .whitespaces)
        about = about.trimmingCharacters(in: CharacterSet(charactersIn: " ,.;:!?"))
        if about.lowercased().hasPrefix("about ") { about = String(about.dropFirst(6)) }
        if about.lowercased().hasPrefix("on ") { about = String(about.dropFirst(3)) }
        about = about.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let lower = about.lowercased()
        guard about.count >= 3, !["it", "that", "this", "you", "in", "with you"].contains(lower) else { return nil }
        return (String(about.prefix(aboutLimit)), time)
    }

    /// Her fixed answer to their ask.
    public static func askedLine(_ note: HerNote, calendar cal: Calendar, now: Date) -> String {
        "Okay. I'll bring it up \(whenWords(note.raiseAt, calendar: cal, now: now)): \(note.about)."
    }
    public static let fullLine = "I'm holding \(maxNotes) things to bring up already. Forget one on the memory screen first."

    /// The line she raises it with, fixed words.
    public static func line(_ note: HerNote) -> String {
        switch note.source {
        case .asked: "You asked me to bring this up: \(note.about)."
        case .promised: "Coming back to what I said: \(note.about)"
        }
    }

    static func whenWords(_ date: Date, calendar cal: Calendar, now: Date) -> String {
        let h = cal.component(.hour, from: date), m = cal.component(.minute, from: date)
        let clock = Habits.time(h, m)
        if cal.isDate(date, inSameDayAs: now) { return "today at \(clock)" }
        if let t = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)), cal.isDate(date, inSameDayAs: t) { return "tomorrow at \(clock)" }
        return "on " + weekdays[cal.component(.weekday, from: date) - 1].capitalized + " at \(clock)"
    }
}

/// Her notes on this phone and what is booked from them.
public struct NotesBook: Sendable, Equatable, Codable {
    public struct Booked: Sendable, Equatable, Codable {
        public var id: String
        public var noteId: String
        public var fireAt: Date
    }

    public private(set) var notes: [HerNote] = []
    public private(set) var booked: [Booked] = []

    public init() {}

    public static func identifier(_ note: HerNote) -> String { HerNotes.prefix + note.id }

    /// A new note; the same words already waiting are not kept twice. Nil when full.
    public mutating func add(_ note: HerNote) -> HerNote? {
        if let same = asked.first(where: { $0.about.lowercased() == note.about.lowercased() }) { return same }
        guard asked.count < HerNotes.maxNotes else { return nil }
        notes.append(note)
        return note
    }

    /// Forget (the memory screen): it goes, with its line booked.
    public mutating func forget(_ id: String) -> [String] {
        notes.removeAll { $0.id == id }
        return unbook { $0.noteId == id }
    }

    /// A late crisis flag on a turn (D-67001): what it left goes.
    public mutating func dropTurn(_ turnId: String) -> [String] {
        let ids = Set(notes.filter { $0.turnId == turnId }.map(\.id))
        guard !ids.isEmpty else { return [] }
        notes.removeAll { ids.contains($0.id) }
        return unbook { ids.contains($0.noteId) }
    }

    /// A care episode began: what is booked and not yet rung is withdrawn (the notes stay; a pass after it books them).
    public mutating func inCare(now: Date) -> [String] { unbook { $0.fireAt > now } }

    /// Memory-time's open promises, as notes (`HerNotes.fromPromise`): they replace the promises kept here; one no
    /// longer open there (raised, done, forgotten, flagged, or after words of crisis) goes, with its line. Returns what to
    /// withdraw.
    public mutating func syncPromises(_ open: [HerNote]) -> [String] {
        // a turn they asked her in already left its own note (her fixed answer may read as a promise): never twice
        let askedTurns = Set(asked.compactMap(\.turnId))
        let open = open.filter { $0.turnId.map { !askedTurns.contains($0) } ?? true }
        let ids = Set(open.map(\.id))
        notes.removeAll { $0.source == .promised && !ids.contains($0.id) }
        for p in open {
            if let i = notes.firstIndex(where: { $0.id == p.id }) {
                notes[i].raiseAt = p.raiseAt
                notes[i].askedFor = p.askedFor
            } else {
                notes.append(p)
            }
        }
        let kept = Set(notes.map(\.id))
        return unbook { !kept.contains($0.noteId) }
    }

    /// What they asked her to bring up (the memory screen's "She'll bring up"; her promises are memory-time's list).
    public var asked: [HerNote] { notes.filter { $0.source == .asked }.sorted { $0.raiseAt < $1.raiseAt } }

    /// This pass: a booked note that rang is done (it goes, and is returned in `rang`: a promise is marked raised in
    /// memory-time's store); one not raised within `keepDays` is let go; returns what to book (due within `lookAhead`,
    /// not booked) and what to withdraw (no longer kept).
    public mutating func plan(now: Date) -> (book: [HerNote], withdraw: [String], rang: [(note: HerNote, at: Date)]) {
        let rangAt = Dictionary(booked.filter { $0.fireAt <= now }.map { ($0.noteId, $0.fireAt) }, uniquingKeysWith: { a, _ in a })
        let rang = notes.compactMap { n in rangAt[n.id].map { (note: n, at: $0) } }
        notes.removeAll { rangAt[$0.id] != nil || now.timeIntervalSince($0.raiseAt) > Double(HerNotes.keepDays) * 86400 }
        booked.removeAll { $0.fireAt <= now }
        let kept = Set(notes.map(\.id))
        let withdraw = unbook { !kept.contains($0.noteId) }
        let have = Set(booked.map(\.noteId))
        let due = notes.filter { !have.contains($0.id) && $0.raiseAt.timeIntervalSince(now) <= Double(HerNotes.lookAhead) * 86400 }
        return (due.sorted { $0.raiseAt < $1.raiseAt }, withdraw, rang)
    }

    public mutating func booked(_ note: HerNote, at: Date) {
        booked.removeAll { $0.noteId == note.id }
        booked.append(Booked(id: Self.identifier(note), noteId: note.id, fireAt: at))
    }

    private mutating func unbook(_ match: (Booked) -> Bool) -> [String] {
        let ids = booked.filter(match).map(\.id)
        booked.removeAll(where: match)
        return ids
    }
}

extension ProactiveItem {
    /// Her note for the gate (review-53, D-66001): asked for by the person (`theirs`) is not counted; hers alone, inferred
    /// from her reply, is counted in the day's 2. Both are held in quiet hours, care, the check-in window and a snooze; a
    /// hold waits (never past `keepDays`).
    public static func herNote(_ note: HerNote, at: Date) -> ProactiveItem {
        ProactiveItem(id: NotesBook.identifier(note), kind: note.theirs ? .herNoteAsked : .herNote, topic: "note-" + note.id, text: HerNotes.line(note),
                      at: at, need: .normal)
    }
}
