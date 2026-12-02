import Foundation

// Our Story (docs/STORY.md): the Bridge's nightly journal of the user's day with Amika (bridge/journal.py).
// Wire models decode the Bridge's fixtures (journal_list.json, journal_run_response.json, journal_settings.json);
// the presentation rules below are what the iPhone's Journal sheet shows, kept here so they are tested on Linux.

/// One fact of the day the entry was written from (`F1`, `F2`, ...). Every sentence cites some of them.
public struct JournalFact: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var kind: String  // talk_count, talk, idea_count, idea, look_count, workout, digest
    public var text: String

    public init(id: String, kind: String, text: String) {
        self.id = id
        self.kind = kind
        self.text = text
    }
}

public struct JournalSentence: Codable, Sendable, Equatable {
    public var text: String
    public var facts: [String]

    public init(text: String, facts: [String]) {
        self.text = text
        self.facts = facts
    }
}

public struct JournalCounts: Codable, Sendable, Equatable {
    public var talks: Int
    public var ideas: Int
    public var looks: Int
    public var workouts: Int
    public var needsReply: Int
    public var waiting: Int

    public init(talks: Int = 0, ideas: Int = 0, looks: Int = 0, workouts: Int = 0, needsReply: Int = 0, waiting: Int = 0) {
        self.talks = talks
        self.ideas = ideas
        self.looks = looks
        self.workouts = workouts
        self.needsReply = needsReply
        self.waiting = waiting
    }

    enum CodingKeys: String, CodingKey {
        case talks, ideas, looks, workouts, waiting
        case needsReply = "needs_reply"
    }
}

/// The postcard's state on the Bridge. An unknown value from a newer Bridge reads as `.none`.
public enum JournalPostcard: String, Codable, Sendable, Equatable {
    case none, queued, ready, failed

    public init(from decoder: Decoder) throws {
        self = JournalPostcard(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .none
    }
}

public struct JournalEntry: Codable, Sendable, Equatable, Identifiable {
    public var date: String  // local date, YYYY-MM-DD
    public var title: String
    public var text: String
    public var sentences: [JournalSentence]
    public var facts: [JournalFact]
    public var counts: JournalCounts
    public var writtenBy: String  // "ollama" | "plain"
    public var coveredFrom: String
    public var coveredTo: String
    public var createdAt: String
    public var postcard: JournalPostcard

    public var id: String { date }

    public init(date: String, title: String, text: String, sentences: [JournalSentence], facts: [JournalFact],
                counts: JournalCounts, writtenBy: String, coveredFrom: String, coveredTo: String, createdAt: String,
                postcard: JournalPostcard = .none) {
        self.date = date
        self.title = title
        self.text = text
        self.sentences = sentences
        self.facts = facts
        self.counts = counts
        self.writtenBy = writtenBy
        self.coveredFrom = coveredFrom
        self.coveredTo = coveredTo
        self.createdAt = createdAt
        self.postcard = postcard
    }

    enum CodingKeys: String, CodingKey {
        case date, title, text, sentences, facts, counts, postcard
        case writtenBy = "written_by"
        case coveredFrom = "covered_from"
        case coveredTo = "covered_to"
        case createdAt = "created_at"
    }
}

public struct JournalList: Codable, Sendable, Equatable {
    public var entries: [JournalEntry]

    public init(entries: [JournalEntry]) { self.entries = entries }
}

/// POST /journal/run answers 202 at once; the page is written in the background (the model can take a minute).
public struct JournalRunResponse: Codable, Sendable, Equatable {
    public var started: Bool  // false: a run was already going, and it covers this request
    public var date: String

    public init(started: Bool, date: String) {
        self.started = started
        self.date = date
    }
}

public struct JournalSettings: Codable, Sendable, Equatable {
    public static let defaultRetentionDays = 365
    public static let retentionChoices = [30, 90, 365, 730, 3650]

    /// "1 month", "3 months", "1 year", "2 years", "10 years"; other values as days.
    public static func label(_ days: Int) -> String {
        switch days {
        case 30: "1 month"
        case 90: "3 months"
        case 365: "1 year"
        case 730: "2 years"
        case 3650: "10 years"
        default: "\(days) days"
        }
    }

    public var retentionDays: Int

    public init(retentionDays: Int = JournalSettings.defaultRetentionDays) { self.retentionDays = retentionDays }

    enum CodingKeys: String, CodingKey { case retentionDays = "retention_days" }
}

// MARK: - What the Journal sheet shows

public enum JournalText {
    public static let emptyTitle = "No story yet"
    public static let emptyMessage = "Each night around 9 pm Amika writes a few lines about your day here. It stays on your Mac."
    public static let writeNow = "Write today's page"
    public static let writing = "Writing today's page on your Mac…"
    public static let keepPagesTitle = "Keep pages"
    public static let keepPagesFooter = "Older pages are deleted each night. Pages quote what you said to Amika and the ideas you saved."

    /// How long the iPhone waits for a page after "Write today's page": polls GET /journal this many times, this far apart.
    public static let pollAttempts = 12
    public static let pollInterval: Duration = .seconds(5)

    /// "2 talks · 1 idea · 2 looks · 1 workout · 2 need a reply", zeros left out; nil when everything is zero.
    public static func countsLine(_ c: JournalCounts) -> String? {
        var parts: [String] = []
        func add(_ n: Int, _ one: String, _ many: String) { if n > 0 { parts.append("\(n) \(n == 1 ? one : many)") } }
        add(c.talks, "talk", "talks")
        add(c.ideas, "idea", "ideas")
        add(c.looks, "look", "looks")
        add(c.workouts, "workout", "workouts")
        add(c.needsReply, "needs a reply", "need a reply")
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Who wrote it, so a plain list of facts never reads as her voice.
    public static func sourceLine(_ entry: JournalEntry) -> String {
        entry.writtenBy == "ollama" ? "Written on your Mac from what happened that day"
                                    : "Just the facts: the local model wasn't available"
    }

    public static func postcardLine(_ postcard: JournalPostcard) -> String? {
        switch postcard {
        case .none, .ready: nil
        case .queued: "Postcard still painting on your Mac"
        case .failed: "The postcard couldn't be made"
        }
    }

    /// "Tuesday, December 1" from "2026-12-01" (Gregorian, the device's locale); the raw text if it is not a date.
    public static func dateLine(_ day: String, locale: Locale = .current) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        guard parts.count == 3,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return day }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
        return formatter.string(from: date)
    }

    /// The Bridge titles a page with its date: the card shows it once, not twice.
    public static func showsTitle(_ entry: JournalEntry, locale: Locale = .current) -> Bool {
        !entry.title.isEmpty && entry.title != dateLine(entry.date, locale: locale)
    }

    /// One VoiceOver label for an entry card.
    public static func accessibilityLabel(_ entry: JournalEntry, locale: Locale = .current) -> String {
        let date = dateLine(entry.date, locale: locale)
        var parts = showsTitle(entry, locale: locale) ? [date, entry.title, entry.text] : [date, entry.text]
        if let counts = countsLine(entry.counts) { parts.append(counts) }
        if entry.postcard == .ready { parts.append("Has a postcard") }
        return parts.joined(separator: ". ")
    }
}

extension ListScreenState {
    /// The Journal sheet: loading until the first answer, an error only when there is nothing to show.
    public static func journal(loaded: Bool, error: String?, count: Int) -> ListScreenState {
        if count > 0 { return .items }
        if let error { return .error(error) }
        return loaded ? .empty : .loading(slow: false)
    }
}

extension JournalEntry {
    /// The entry the UI tests and previews show (`-AmikaUITest`, no Bridge). Made-up, holds no real person.
    public static let sample = JournalEntry(
        date: "2026-12-01", title: "Tuesday, December 1",
        text: "You talked with Amika 2 times in 2 conversations. You saved 1 idea. Workouts: Running.",
        sentences: [JournalSentence(text: "You talked with Amika 2 times in 2 conversations.", facts: ["F1"]),
                    JournalSentence(text: "You saved 1 idea.", facts: ["F2"]),
                    JournalSentence(text: "Workouts: Running.", facts: ["F3"])],
        facts: [JournalFact(id: "F1", kind: "talk_count", text: "You talked with Amika 2 times in 2 conversations."),
                JournalFact(id: "F2", kind: "idea_count", text: "You saved 1 idea."),
                JournalFact(id: "F3", kind: "workout", text: "Workouts: Running.")],
        counts: JournalCounts(talks: 2, ideas: 1, workouts: 1), writtenBy: "ollama",
        coveredFrom: "2026-12-01T00:00:00-05:00", coveredTo: "2026-12-01T21:00:00-05:00",
        createdAt: "2026-12-01T21:00:00-05:00")
}
