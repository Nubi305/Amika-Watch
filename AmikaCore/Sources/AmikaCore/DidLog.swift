import Foundation

// her-skills step 2 (docs/briefs/her-skills.md): her "What I did" log. Every skill she runs, or tries, is one entry:
// when, which skill (SkillRegistry's id), how it ended, from where, and for which turn. The MCP calls (step 3), the
// Mac's commands (step 4) and her proactive acts (step 5) write here too, and her evening recap reads it.
//
// Privacy (D-009): the log stays on the iPhone, in a private file out of backups (PrivateFiles.did), and Delete All
// removes it. An entry keeps no more than it needs: the skill's own plain name and result line, and for a booking its
// short name. Never their Health numbers, a message's words, a fact's answer, or anything that looks like a secret
// (`DidLog.clean` drops it). Nothing here leaves the phone.
//
// Crisis (D-27801, D-27802): a flagged turn files nothing, and a late flag removes what its turn filed
// (`forget(turn:)`), so the log never says she did what was taken back. A step the crisis rules held files nothing:
// the log never keeps a crisis turn where someone else holding the phone could read it.

public struct DidEntry: Codable, Sendable, Equatable {
    public enum Result: String, Codable, Sendable {
        /// It ran and its result was checked.
        case done
        /// It ran and did not work, or iOS refused it.
        case failed
        /// She asked them first (a read-back, "which one?", ask first); nothing ran yet.
        case asked
        /// Not run: switched off, not from the Watch, or its words did not fit.
        case refused
    }

    /// Where the ask came from.
    public enum Source: String, Codable, Sendable { case phone, watch, siri, mac, mcp, proactive }

    public let at: Date
    /// SkillRegistry's id ("reminder", "weather"), or "mcp:<server>/<tool>" and "mac.command" later.
    public let skill: String
    public var result: Result
    public let source: Source
    public let turn: String?
    /// A short name of what it was about ("pasta", "dentist"), never more (`DidLog.clean`).
    public let detail: String?

    public init(at: Date, skill: String, result: Result, source: Source, turn: String? = nil, detail: String? = nil) {
        self.at = at
        self.skill = skill
        self.result = result
        self.source = source
        self.turn = turn
        self.detail = DidLog.clean(detail)
    }
}

public struct DidLog: Codable, Sendable, Equatable {
    public static let fileName = "what-i-did.json"
    /// The most entries kept; the oldest go first.
    public static let maxEntries = 500
    /// How long an entry is kept.
    public static let keepDays = 30
    /// The longest detail kept, in characters.
    public static let maxDetail = 60

    public private(set) var entries: [DidEntry] = []

    public init(entries: [DidEntry] = []) {
        self.entries = entries
    }

    public var isEmpty: Bool { entries.isEmpty }

    /// Adds entries, then drops what is older than `keepDays` and what is past `maxEntries`.
    public mutating func add(_ new: [DidEntry], now: Date) {
        entries += new
        let oldest = now.addingTimeInterval(-Double(Self.keepDays) * 86_400)
        entries.removeAll { $0.at < oldest }
        if entries.count > Self.maxEntries { entries.removeFirst(entries.count - Self.maxEntries) }
    }

    /// crisis-late: turn `turn` was flagged after it ran, and what it did was taken back: its entries go, so the log
    /// neither says she did it nor keeps the flagged turn. True when an entry went.
    @discardableResult
    public mutating func forget(turn: String) -> Bool {
        let before = entries.count
        entries.removeAll { $0.turn == turn }
        return entries.count != before
    }

    /// The entries of the day `day` falls in, newest first.
    public func day(_ day: Date, calendar: Calendar) -> [DidEntry] {
        entries.filter { calendar.isDate($0.at, inSameDayAs: day) }.reversed()
    }

    /// One entry, as Settings > What I did shows it: the skill's name, then its result in her words.
    public static func line(_ entry: DidEntry) -> String {
        let skill = SkillRegistry.skill(entry.skill)
        let name = skill?.name ?? entry.skill
        let about = entry.detail.map { " (\($0))" } ?? ""
        switch entry.result {
        case .done: return "\(name)\(about): \(skill?.doneLine ?? "Done.")"
        case .failed: return "\(name)\(about): \(skill?.failedLine ?? "It didn't work.")"
        case .asked: return "\(name)\(about): I asked you first."
        case .refused: return "\(name)\(about): I didn't, it's switched off or it didn't fit."
        }
    }

    /// Her evening recap of a day (step 5 says it): how many of each skill she did, then what didn't work. nil when
    /// she did nothing that day. What was asked or refused is not counted.
    public func recap(_ day: Date, calendar: Calendar) -> String? {
        let today = self.day(day, calendar: calendar).reversed()
        var done: [(String, Int)] = []
        var failed: [String] = []
        for entry in today {
            let name = (SkillRegistry.skill(entry.skill)?.name ?? entry.skill).lowercased()
            switch entry.result {
            case .done:
                if let i = done.firstIndex(where: { $0.0 == name }) { done[i].1 += 1 } else { done.append((name, 1)) }
            case .failed:
                if !failed.contains(name) { failed.append(name) }
            case .asked, .refused:
                break
            }
        }
        guard !done.isEmpty || !failed.isEmpty else { return nil }
        var parts: [String] = []
        if !done.isEmpty {
            parts.append("Today I did: " + done.map { $0.1 > 1 ? "\($0.0) ×\($0.1)" : $0.0 }.joined(separator: ", ") + ".")
        }
        if !failed.isEmpty { parts.append("These didn't work: " + failed.joined(separator: ", ") + ".") }
        return parts.joined(separator: " ")
    }

    /// A detail fit to keep: trimmed, one line, at most `maxDetail` characters, and nil when it looks like a secret
    /// (a bearer token, a key, a long run of letters and digits with no space). Health numbers never reach it: a
    /// Health read files no detail (`entries(for:...)` keeps a booking's name only).
    public static func clean(_ detail: String?) -> String? {
        guard let raw = detail?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        let one = raw.split(whereSeparator: \.isNewline).joined(separator: " ")
        let lower = one.lowercased()
        let secretWords = ["bearer", "token", "password", "passcode", "api key", "apikey", "secret", "sk-", "ghp_"]
        if secretWords.contains(where: { lower.contains($0) }) { return nil }
        let longRun = one.split(separator: " ").contains { word in
            word.count >= 20 && word.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        }
        if longRun { return nil }
        return one.count > maxDetail ? String(one.prefix(maxDetail - 1)) + "…" : one
    }

    /// The registry's skill for one of the rules' actions. `moves`: the reply moves a booking (its cancel is part of
    /// the change, not a cancel of its own: nil).
    public static func skill(for action: HandsReply.Action, moves: Bool) -> String? {
        switch action {
        case .book(let booking): return booking.kind.rawValue + (moves ? ".change" : "")
        case .cancel(let bookings):
            guard !moves, let kind = bookings.first?.kind else { return nil }
            return kind.rawValue + ".cancel"
        case .askCalendar: return "calendar.read"
        case .addEvent: return "calendar.add"
        case .listAdd: return "list.add"
        case .listRemove: return "list.remove"
        case .listClear: return "list.clear"
        case .weather: return "weather"
        case .places: return "places"
        case .music: return "music"
        case .facts: return "facts"
        case .compose: return "compose"
        case .shortcut: return "shortcuts"
        case .health: return "health"
        case .placeLookup, .placeRemind: return "place_remind"
        case .changeEvent: return "calendar.change"
        case .contact: return "contacts"
        }
    }

    /// The registry's skill for a read the rules answered with no action (their reminders, their list).
    public static func skill(for intent: HandsIntent) -> String? {
        switch intent {
        case .listReminders: return "reminder.list"
        case .listTimers: return "timer.list"
        case .listAlarms: return "alarm.list"
        case .calendar: return "calendar.read"
        case .listRead: return "list.read"
        default: return nil
        }
    }

    /// What one of the rules' turns did, as entries: one per action (a booking keeps its short name), or one for a
    /// read with no action. `failed`: iOS refused or the errand did not work. `outcome`: how the turn ended
    /// (HandsOutcome); `.nothing` files nothing.
    public static func entries(for reply: HandsReply, intent: HandsIntent?, outcome: HandsOutcome, failed: Bool,
                               source: DidEntry.Source, turn: String?, now: Date) -> [DidEntry] {
        let result: DidEntry.Result
        switch outcome {
        case .nothing: return []
        case .asked: result = .asked
        case .refused: result = .failed
        case .acted: result = failed ? .failed : .done
        }
        var seen = Set<String>()
        var out: [DidEntry] = []
        for action in reply.actions {
            guard let skill = skill(for: action, moves: reply.moves) else { continue }
            var detail: String?
            if case .book(let booking) = action { detail = booking.name ?? booking.text }
            // one entry per skill and detail: a two-part ask of the same kind is two entries, a repeat is one
            guard seen.insert(skill + "|" + (detail ?? "")).inserted else { continue }
            out.append(DidEntry(at: now, skill: skill, result: result, source: source, turn: turn, detail: detail))
        }
        if out.isEmpty, let intent, let skill = skill(for: intent) {
            out.append(DidEntry(at: now, skill: skill, result: result, source: source, turn: turn))
        }
        return out
    }

    /// One entry for a skill that answers in one go (her Apple Home): `.nothing` files nothing.
    public static func entries(skill: String, outcome: HandsOutcome, source: DidEntry.Source, turn: String?,
                               now: Date) -> [DidEntry] {
        let result: DidEntry.Result
        switch outcome {
        case .nothing: return []
        case .asked: result = .asked
        case .refused: result = .failed
        case .acted: result = .done
        }
        return [DidEntry(at: now, skill: skill, result: result, source: source, turn: turn)]
    }

    /// What a plan did (SkillPlan.run), as entries: one per step that was reached.
    public static func entries(for steps: [SkillStep], outcomes: [SkillPlan.Outcome], source: DidEntry.Source,
                               turn: String?, now: Date) -> [DidEntry] {
        zip(steps, outcomes).compactMap { step, outcome in
            let result: DidEntry.Result
            switch outcome {
            case .done: result = .done
            case .failed: result = .failed
            case .asks: result = .asked
            case .refused: result = .refused
            // a held step files nothing: the log never keeps a crisis turn where someone else may read it
            case .held, .notReached: return nil
            }
            return DidEntry(at: now, skill: step.skill, result: result, source: source, turn: turn)
        }
    }
}
