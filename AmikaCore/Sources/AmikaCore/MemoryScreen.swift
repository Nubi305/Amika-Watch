import Foundation

// "What she remembers" on the iPhone (docs/briefs/memory-see.md): the words and the order of the screen, tested here
// on Linux; the view (AmikaPhone/Views/MemoryViews.swift) only lays them out. Unknown stays unknown: a line is shown
// only for what the store holds (a fact's own time, the turn it came from when that turn is kept and not flagged).

public enum MemoryScreenText {
    public static let title = "What she remembers"
    public static let homeRow = "What she remembers"
    public static let homeHint = "Opens what Amika remembers about you"
    public static let searchPrompt = "Search what she remembers"
    public static let emptyTitle = "Nothing kept yet"
    public static let emptyMessage = "Tell me about your day and I'll hold on to the little things. They'll show up here, "
        + "and you can fix or forget any of them."
    public static func noMatch(_ query: String) -> String { "Nothing she remembers matches \u{201C}\(query)\u{201D}." }

    public static func groupTitle(_ group: MemoryEntry.Group) -> String {
        switch group {
        case .toldHer: "You told her"
        case .workedOut: "She worked out"
        case .people: "People"
        case .comingUp: "Coming up"
        }
    }

    /// The person's own words, quoted, when the turn is kept (shortened past 160 characters).
    public static func saidLine(_ said: String) -> String {
        "You said: \u{201C}\(MemoryRules.oneLine(said, limit: 160))\u{201D}"
    }
    public static let workedOutLine = "She worked this out from what you said."
    public static let workedOutBadge = "Worked out"

    // Forget
    public static let forget = "Forget"
    public static let forgetTitle = "Forget this?"
    /// What the tap does, and no more (the lead, round 4: the sheet never says more than is true; she may still know
    /// it from other things said, which `otherWords` and `afterForget` say).
    public static let forgetMessage = "This removes it and the words you said it in. You can undo for 10 seconds."
    /// The confirm's words, with how many other lines of talk go (MemoryStore.forgetPreview), said before anything goes.
    public static func forgetMessage(mentions: Int) -> String {
        switch mentions {
        case 0: forgetMessage
        case 1: forgetMessage + " This also removes 1 line of your talk that mentions it."
        default: forgetMessage + " This also removes \(mentions) lines of your talk that mention it."
        }
    }
    // The confirm sheet (MemoryStore.forgetPlan): what goes beyond the fact, each line it opens, and what stays.
    public static let forgetSheetTitle = "Forget this?"
    public static let forgetSheetGo = "Forget"
    public static let forgetSheetKeep = "Keep it"
    /// The lines of talk that go with it; the row opens them.
    public static func lines(_ n: Int) -> String? {
        n == 0 ? nil : n == 1 ? "This also removes 1 line of your talk." : "This also removes \(n) lines of your talk."
    }
    /// Other things she remembers that go with it (they say the same, or copy the words of the same moment); the
    /// row opens them.
    public static func goingFacts(_ n: Int) -> String? {
        n == 0 ? nil : n == 1 ? "1 other thing she remembers says the same. It goes too."
            : "\(n) other things she remembers say the same. They go too."
    }
    /// Other things she remembers that mention it and stay; the row opens them.
    public static func staying(_ n: Int, name: String?) -> String? {
        guard n > 0 else { return nil }
        let it = name ?? "it"
        return n == 1 ? "1 other thing she remembers mentions \(it). It stays."
            : "\(n) other things she remembers mention \(it). They stay."
    }
    /// Booked reminders, alarms and timers whose words mention it: Forget never cancels a booking (D-434).
    public static func booked(reminders: Int, alarms: Int, timers: Int) -> String? {
        let parts = [(reminders, "reminder"), (alarms, "alarm"), (timers, "timer")].filter { $0.0 > 0 }
            .map { $0.0 == 1 ? "1 \($0.1)" : "\($0.0) \($0.1)s" }
        guard !parts.isEmpty else { return nil }
        let total = reminders + alarms + timers
        let list = parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
        return total == 1 ? "\(list) mentions it. It stays." : "\(list) mention it. They stay."
    }
    /// A crisis-flagged line that goes: named, never quoted.
    public static let flaggedLine = "A line from a hard moment. Its words are not shown."
    public static let goingLinesTitle = "Lines of your talk that go"
    public static let goingFactsTitle = "Also removed"
    public static let stayingTitle = "These stay"
    public static let bookedTitle = "Booked, and staying"

    /// Under Undo: the window is in memory only.
    public static let undoNote = "If Amika closes before then, what was removed stays removed."
    /// A copy the person took out of the app earlier is theirs: Forget cannot reach it (the lead's inventory).
    public static let exportNote = "A copy you exported or shared earlier is not changed by Forget."
    public static let forgotten = "Removed."
    /// Under the Undo row once a Forget went: what is true (what was removed, counted above) and where to look.
    public static let afterForget = "She may still know it from other things you said. \(searchPrompt) to check."
    /// The Undo row once it went: how many things went, the fact and its lines among them.
    public static func removed(_ n: Int) -> String { "Removed \(max(n, 1))." }
    /// The second heading of the Forget sheet: rows that may say it, each staying unless ticked.
    public static let maybeTitle = "These might say it too"
    /// The second heading of the Fix sheet.
    public static let fixMaybeTitle = "These might say the old value too"
    /// The second heading's first group (the lead's structural ruling): lines whose words seem to say the same thing.
    /// Shown first, unticked; one control ticks them all.
    public static let saysGroupTitle = "These seem to say the same thing"
    public static let fixSaysGroupTitle = "These seem to say the old value"
    public static let saysGroupTickAll = "Tick all of these"
    public static let saysGroupUntickAll = "Untick all of these"
    /// After a Forget or Fix: the first group's lines that were left unticked, counted; the row opens to them.
    public static func groupLeft(_ n: Int) -> String? {
        switch n {
        case ..<1: return nil
        case 1: return "1 line that seemed to say the same thing stayed. Show it"
        default: return "\(n) lines that seemed to say the same thing stayed. Show them"
        }
    }
    public static let maybeFooter = "Tick one and it goes with the rest. Unticked, it stays as it is."
    /// The row under the nearest rows of the second heading: the rest open from it, nothing is hidden for good.
    public static func showMore(_ n: Int) -> String { "Show \(n) more" }
    /// What the tap removes, counted with what is ticked ("1 thing goes." / "4 things go.").
    public static func going(_ n: Int) -> String { n == 1 ? "1 thing goes." : "\(n) things go." }
    /// What Forget cannot promise, said on the sheet, in Limits and in PRIVACY's memory paragraph.
    public static let otherWords = "She may still hold this in other words. If it comes back, you can forget it here too."
    /// The sheet's first moment, while the plan is worked out off the main actor (MemoryPlanLoad).
    public static let preparing = "Working out what goes\u{2026}"
    /// The tap found the store changed since the sheet: nothing went, and the sheet now shows the new plan.
    public static let changedSince = "What she remembers changed since this opened, so nothing went yet. This is what goes now."
    public static let fixChangedSince = "What she remembers changed since this opened, so nothing changed yet. This is what changes now."
    /// A ticked row's VoiceOver words.
    public static func maybeLabel(_ text: String?, ticked: Bool) -> String {
        (text ?? flaggedLine) + (ticked ? ", ticked: it goes" : ", not ticked: it stays")
    }
    public static let undo = "Undo"
    public static let undoSeconds = 10.0

    // Fix
    public static let fix = "Fix"
    public static let fixTitle = "Fix what she remembers"
    public static let fixSave = "Save"
    public static let fixFooter = "She'll use the new words from your next message. The old words go from here and from what is listed."
    /// Once a Fix went, on the screen it goes back to: the old value may still stand elsewhere.
    public static let afterFix = "Changed. The old words may still stand in other things you said. \(searchPrompt) to check."
    /// The Fix confirm, when it changes more than the fact (MemoryStore.fixPlan): asked before anything changes.
    public static let fixSheetTitle = "Change this?"
    public static let fixSheetGo = "Change it"
    public static let fixSheetKeep = "Leave it"
    /// Other things she remembers that state the old words; the row opens them.
    public static func fixFacts(_ n: Int) -> String? {
        n == 0 ? nil : n == 1 ? "1 other thing she remembers says the old words. It goes, and this says it from now on."
            : "\(n) other things she remembers say the old words. They go, and this says it from now on."
    }
    /// The lines of talk that say the old words and go; the row opens them.
    public static func fixLines(_ n: Int) -> String? {
        n == 0 ? nil : n == 1 ? "This also removes 1 line of your talk that says the old words."
            : "This also removes \(n) lines of your talk that say the old words."
    }

    /// Her limits, said out loud when near one (MemoryLimits.near); nil otherwise.
    public static func limitsLine(_ l: MemoryLimits) -> String? {
        var parts: [String] = []
        if l.factsNear {
            parts.append("She holds \(l.facts) of \(l.maxFacts) things about you. "
                         + "When she's full, the oldest go first.")
        }
        if l.turnsNear {
            parts.append("She keeps your last \(l.keepTurns) messages; the oldest go first.")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// One row, read whole by VoiceOver. `date`: the fact's day as the app formats it.
    public static func accessibilityLabel(_ e: MemoryEntry, group: MemoryEntry.Group, date: String) -> String {
        var parts = [e.text, groupTitle(group) + ", " + date]
        if let said = e.said { parts.append(saidLine(said)) } else if group == .workedOut { parts.append(workedOutLine) }
        return parts.joined(separator: ". ")
    }
}

/// One group of the screen, with its facts in screen order.
public struct MemorySection: Sendable, Identifiable, Equatable {
    public let group: MemoryEntry.Group
    public let entries: [MemoryEntry]
    public var id: String { group.rawValue }
}

public enum MemoryScreen {
    /// The groups in screen order, each with its facts: Coming up soonest first, the rest newest first. `query`
    /// keeps the facts whose words, person or source words hold it (case and accents ignored).
    public static func sections(_ entries: [MemoryEntry], today: String, query: String = "") -> [MemorySection] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let shown = q.isEmpty ? entries : entries.filter { matches($0, q) }
        var out: [MemorySection] = []
        for group in [MemoryEntry.Group.comingUp, .toldHer, .people, .workedOut] {
            var list = shown.filter { $0.group(today: today) == group }
            if group == .comingUp {
                list.sort { ($0.eventOn ?? "", $0.at) < ($1.eventOn ?? "", $1.at) }
            } else {
                list.sort { $0.at != $1.at ? $0.at > $1.at : $0.key < $1.key }
            }
            if !list.isEmpty { out.append(MemorySection(group: group, entries: list)) }
        }
        return out
    }

    static func matches(_ e: MemoryEntry, _ q: String) -> Bool {
        [e.text, e.person ?? "", e.said ?? ""].contains {
            $0.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }
}

/// The screen's Undo: what one Forget removed, held in memory for `MemoryScreenText.undoSeconds`, then dropped.
/// A newer Forget replaces it (the older one is final then).
public struct MemoryUndo: Sendable {
    public private(set) var held: MemoryForgotten?
    public private(set) var until: Double = 0

    public init() {}

    public mutating func hold(_ forgotten: MemoryForgotten, now: Double) {
        held = forgotten
        until = now + MemoryScreenText.undoSeconds
    }

    /// What Undo puts back now, or nil when the window has passed (it is dropped then).
    public mutating func take(now: Double) -> MemoryForgotten? {
        defer { held = nil }
        return now <= until ? held : nil
    }

    /// The window passed (or the screen went away): the rows are dropped for good.
    public mutating func expire(now: Double, force: Bool = false) {
        if force || now > until { held = nil }
    }
}

/// The UI tests' memory (`-AmikaUITest -AmikaSeedMemory`): 12 made-up facts across the four groups, three with the
/// made-up words they came from. Nothing here is anyone's.
public enum MemoryScreenSeed {
    public static let count = 12

    public static func seed(_ store: MemoryStore, now: Double) throws {
        let day = 86_400.0
        let today = MemoryDay.from(timestamp: now, zone: store.zone)
        let said: [(String, String)] = [
            ("I restore old radios in the garage.", "seed-t1"),
            ("My bus to work is the 38.", "seed-t2"),
            ("I bake rye bread on Sundays.", "seed-t3"),
        ]
        for (i, (text, turn)) in said.enumerated() {
            let at = now - Double(10 - i) * day
            try store.addTurn(turnId: turn, userText: text, replyText: "Oh, I like that.", replyRaw: "Oh, I like that.", at: at)
            try store.learn(key: "seed:said:\(i)", kind: "said", text: text, at: at)
            try store.write("INSERT INTO fact_source (key, turn_id, source) VALUES (?, ?, 'rules')", [.text("seed:said:\(i)"), .text(turn)])
        }
        try store.learn(key: "seed:said:3", kind: "said", text: "They keep a fern called Doris on the stairs.", at: now - 6 * day)
        // a later line that says it again (no fact of its own): a Fix of the fern asks first (MemoryUITests, MS-2)
        try store.addTurn(turnId: "seed-t9", userText: "I keep Doris the fern on the stairs and she's thriving.", replyText: "Good for Doris.",
                          replyRaw: "Good for Doris.", at: now - 2 * day)
        try store.learn(key: "seed:said:4", kind: "said", text: "They swim at the lido before work.", at: now - 5 * day)
        try store.learn(key: "person:wren", kind: "person", text: "Wren is their sister.", at: now - 9 * day, person: "Wren")
        try store.learn(key: "person:tobin", kind: "person", text: "Tobin is their neighbour.", at: now - 4 * day, person: "Tobin")
        for (i, text) in ["They like fixing things with their hands.", "They are an early riser.", "They miss the sea."].enumerated() {
            try store.learn(key: "seed:learned:\(i)", kind: "learned", text: text, at: now - Double(3 - i) * day)
            try store.write("INSERT INTO fact_source (key, turn_id, source) VALUES (?, ?, 'mind')",
                            [.text("seed:learned:\(i)"), .text("seed-t\(i + 1)")])
        }
        try store.learn(key: "seed:soon:0", kind: "said", text: "They have a pottery exam at the old granary.", at: now - day,
                        eventOn: today.adding(days: 3).iso)
        try store.learn(key: "seed:soon:1", kind: "said", text: "Their sister Wren visits for the weekend.", at: now - day,
                        eventOn: today.adding(days: 10).iso)
    }

    /// memory-time's UI probe (`-AmikaSeedPromise`): a made-up promise in her reply a day ago, for "What she said she'd do".
    public static let promise = "I'll ask you how the radio repair goes."

    public static func seedPromise(_ store: MemoryStore, now: Double) throws {
        try store.addTurn(turnId: "seed-promise", userText: "The old radio finally hums again.", replyText: "Oh, lovely! " + promise,
                          replyRaw: "Oh, lovely! " + promise, at: now - 86_400)
    }
}

/// One "She learned" card in Chat: what one turn kept, with Keep and Forget per fact. No answer means keep. Never a
/// notification, never a sound.
public struct MemoryLearnedCard: Sendable, Equatable, Identifiable {
    public let turnId: String
    public var entries: [MemoryEntry]
    public var id: String { turnId }
    public init(turnId: String, entries: [MemoryEntry]) { (self.turnId, self.entries) = (turnId, entries) }

    public static let title = "She learned"
    public static let keep = "Keep"
    public static let forget = "Forget"
    /// The words shown for one fact: the person's own where it came from them, else hers, marked.
    public static func line(_ e: MemoryEntry) -> String { e.text }
    public static func mark(_ e: MemoryEntry) -> String? {
        e.source == "mind" || e.kind == "learned" ? MemoryScreenText.workedOutBadge : nil
    }
    public static func accessibilityLabel(_ e: MemoryEntry) -> String {
        [title + ": " + e.text, mark(e)].compactMap { $0 }.joined(separator: ". ")
    }

    /// Keep or Forget on one fact: it leaves the card (the card goes once empty).
    public mutating func answered(_ key: String) { entries.removeAll { $0.key == key } }

    /// After a Forget (MemoryStore.stillLearned): a line that went with it leaves the card, one that changed is shown as it is now.
    public mutating func now(_ lines: [String: String]) {
        entries = entries.compactMap { e in
            guard let line = lines[e.key] else { return e }
            var e = e
            e.text = line
            return line.isEmpty ? nil : e
        }
    }
}

/// memory-time (docs/briefs/memory-time.md): why she remembers a fact, on the fact's own screen (MemoryStore.why), and
/// what she said she would do (MemoryStore.promises). Their words in the source turn are the row's own `said` line
/// (MemoryEntry: a flagged turn's words are never shown); these lines add when, how often and how sure.
public enum MemoryWhyText {
    public static let title = "Why she remembers this"
    public static let promisesTitle = "What she said she'd do"
    public static let promisesFooter = "From what she said in the last 30 days."

    /// The lines under `title`. `day`: a time as the app formats a day.
    public static func lines(_ why: MemoryFactWhy, day: (Double) -> String) -> [String] {
        var out: [String] = []
        let since = day(why.validFrom), last = day(why.saidAt)
        out.append(since == last ? "Since \(since)." : "Since \(since). Last said \(last).")
        if why.seen > 1 { out.append("You've said it \(why.seen) times.") }
        switch why.sure {
        case "suspected": out.append("She isn't sure of this yet, so she checks it with you rather than saying it.")
        case "established": out.append("You've told her this on more than one day, so she's sure of it.")
        default: break
        }
        switch why.used {
        case 0: out.append("She hasn't used it in a reply yet.")
        case 1: out.append("She used it once, on \(day(why.usedAt ?? why.saidAt)).")
        default: out.append("She has used it \(why.used) times, last on \(day(why.usedAt ?? why.saidAt)).")
        }
        // what it said before, newest first; a copy the nightly pass folded in is not a before
        for w in why.before.reversed() where w.why != "merged" {
            out.append("Before: \u{201C}\(MemoryRules.oneLine(w.text, limit: 160))\u{201D}, \(day(w.validFrom)) to \(day(w.validUntil)).")
        }
        return out
    }

    public static func promiseState(_ p: MemoryPromise) -> String {
        switch p.state {
        case "raised": return "She brought it up"
        case "done": return "Done"
        default: return "Not done yet"
        }
    }

    /// One promise, read whole by VoiceOver.
    public static func promiseLabel(_ p: MemoryPromise, day: String) -> String {
        "She said: \(p.text) \(promiseState(p)). \(day)."
    }
}
