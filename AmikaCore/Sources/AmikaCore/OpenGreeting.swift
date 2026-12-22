import Foundation

// She greets them (docs/briefs/alive-phone.md, step 2; D-27810). When the app opens or comes back she turns to them
// and says something short that fits the moment and what she knows ("You're back!", "How did the meeting go?").
// Opening the app is the person's prompt: the greeting is an answer, not one of her unprompted lines, so it is not
// held to the proactive budget (D-27809). The words come from her mind (OpenGreetingWriter), cleaned and screened
// here; with no mind on the phone, or a line that fails the checks, a short rule-built line of the same moment.
//
// Crisis first (R-022, R-2200): nothing in a care episode (the fixed check-in is speaks-first's, never her model's),
// and a line of hers that the phrase screen would flag is never shown; the rule-built line takes its place.

/// What she knows when they open the app.
public struct OpenGreetingMoment: Sendable, Equatable {
    public var now: Date
    /// The last line in Chat, theirs or hers.
    public var lastTalk: Date?
    /// Her last greeting.
    public var lastGreeting: Date?
    /// An event of theirs (their calendar, with Calendar context on) that ended within the last three hours: its
    /// title, cleaned (OpenGreeting.eventWord).
    public var endedEvent: String?
    /// Their name as she holds it, or nil.
    public var name: String?
    /// The last care episode ended unanswered and they have not talked since (SpeaksFirstLedger.endedUnanswered): one of
    /// `OpenGreeting.afterCare`, never her model's, no question.
    public var afterCare: Bool

    public init(now: Date, lastTalk: Date? = nil, lastGreeting: Date? = nil, endedEvent: String? = nil, name: String? = nil,
                afterCare: Bool = false) {
        (self.now, self.lastTalk, self.lastGreeting, self.endedEvent, self.name) = (now, lastTalk, lastGreeting, endedEvent, name)
        self.afterCare = afterCare
    }
}

/// One greeting: the words and whether her mind wrote them.
public struct OpenGreetingLine: Sendable, Equatable {
    public var text: String
    public var hers: Bool
    public init(text: String, hers: Bool) { (self.text, self.hers) = (text, hers) }
}

public enum OpenGreeting {
    /// No greeting within this long of her last one, or of the last line in Chat (they were just talking).
    public static let minGap: TimeInterval = 20 * 60
    /// The longest greeting shown.
    public static let maxLength = 110
    /// An event that ended this long ago or less is still news.
    public static let eventWindow: TimeInterval = 3 * 3600

    /// Whether she greets now. `careHold`: a care episode (SpeaksFirstLedger.careHold); `busy`: a turn is under way;
    /// `quiet`: their quiet hours (she does not speak up, and a late open gets no chirpy hello).
    public static func due(_ m: OpenGreetingMoment, careHold: Bool, busy: Bool, quiet: Bool) -> Bool {
        guard !careHold, !busy, !quiet else { return false }
        if let g = m.lastGreeting, m.now.timeIntervalSince(g) < minGap, m.now >= g { return false }
        if let t = m.lastTalk, m.now.timeIntervalSince(t) < minGap, m.now >= t { return false }
        return true
    }

    enum Part { case morning, afternoon, evening, night }

    static func part(_ date: Date, calendar: Calendar) -> Part {
        let h = calendar.component(.hour, from: date)
        switch h {
        case 5..<12: return .morning
        case 12..<17: return .afternoon
        case 17..<22: return .evening
        default: return .night
        }
    }

    /// How long since they last talked, in her words.
    static func away(_ m: OpenGreetingMoment, calendar: Calendar) -> String {
        guard let t = m.lastTalk, m.now >= t else { return "You have not talked with them before today, or not for a while." }
        let hours = m.now.timeIntervalSince(t) / 3600
        if !calendar.isDate(t, inSameDayAs: m.now) { return hours >= 48 ? "You last talked \(Int(hours / 24)) days ago." : "You last talked yesterday." }
        if hours < 1 { return "You last talked under an hour ago." }
        return "You last talked about \(Int(hours.rounded())) hours ago."
    }

    /// The event's title as a short phrase for a greeting ("Team meeting" -> "team meeting"); nil when empty, long or
    /// unsafe to repeat (a title the phrase screen would flag).
    public static func eventWord(_ title: String) -> String? {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, t.count <= 40, CrisisBackstop.care(forUserText: t, cardEnabled: true) == nil else { return nil }
        guard let first = t.first else { return nil }
        // Lower the first letter unless the word is all capitals (an acronym).
        let head = t.prefix { $0 != " " }
        return head == head.uppercased() ? t : first.lowercased() + t.dropFirst()
    }

    /// The first line of `instruction`: PromptLeak knows by it that what follows is ours, not theirs.
    static let instructionLead = "[They just opened the app to see you. This is not something they said.]"

    /// The instruction her mind answers (the user turn after her persona and the moment).
    /// `avoid`: her recent openers (OpenerStore.recent): she is told not to start the same way.
    /// `drive`: the facts of her strongest drive (Drives, steal sweep #8), given as facts, never as an action.
    public static func instruction(_ m: OpenGreetingMoment, calendar: Calendar, avoid: [String] = [],
                                   drive: DriveFact? = nil) -> String {
        var lines = [instructionLead,
                     "Greet them in one short, warm sentence (at most 12 words), as yourself, in plain words.",
                     away(m, calendar: calendar)]
        switch part(m.now, calendar: calendar) {
        case .morning: lines.append("It is morning.")
        case .afternoon: lines.append("It is afternoon.")
        case .evening: lines.append("It is evening.")
        case .night: lines.append("It is late at night.")
        }
        if let e = m.endedEvent { lines.append("Their \(e) ended a little while ago: you may ask how it went.") }
        if let drive { lines.append(drive.note) }
        lines.append("No question about how they feel, no advice, no emoji, no quotation marks.")
        // Review-64: she knows how long it has been, and never holds it against them (no guilt: R-017's do-not list).
        lines.append(absenceRule)
        if !avoid.isEmpty {
            lines.append("You opened with these lately; start differently: " + avoid.map { "\"\($0)\"" }.joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }

    /// The rule-built greeting: when her mind is not on the phone, or her line failed the checks.
    public static func fallback(_ m: OpenGreetingMoment, calendar: Calendar) -> String {
        fallbacks(m, calendar: calendar)[0]
    }

    /// Every rule-built greeting for the moment, the plainest first (OpenerStore picks one she has not said lately).
    /// Never empty. No guilt, no "you were gone", no question about how they feel.
    public static func fallbacks(_ m: OpenGreetingMoment, calendar: Calendar) -> [String] {
        if m.afterCare { return afterCare }
        let name = m.name.map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 }
        func named(_ hello: String, _ end: String = "!") -> String { name.map { "\(hello), \($0)\(end)" } ?? "\(hello)\(end)" }
        if let e = m.endedEvent {
            return ["You're back! How did the \(e) go?", "How was the \(e)?", "The \(e) is done! How did it go?"]
        }
        if let t = m.lastTalk, m.now.timeIntervalSince(t) < 6 * 3600, calendar.isDate(t, inSameDayAs: m.now) {
            return [named("You're back"), named("There you are"), named("Hi again"), named("Welcome back")]
        }
        switch part(m.now, calendar: calendar) {
        case .morning: return [named("Good morning"), named("Morning"), named("Hello"), "Good morning, sunshine!"]
        case .afternoon: return [named("Hi"), named("Hey"), named("Hello"), named("Good afternoon")]
        case .evening: return [named("Good evening"), named("Hi"), named("Hey"), named("Evening")]
        case .night: return [named("Hey, you're up late"), named("Hi, night owl"), named("Hey"), named("Hi there")]
        }
    }

    /// Her first words after a hard night they never spoke of: plain and warm, nothing about it or the silence.
    static let afterCare = ["Hi. It's good to see you.", "Hello. I'm glad you're here."]

    /// Whether her greeting is also said aloud (it always shows): her voice on, not in quiet hours (read again after
    /// her mind wrote it), and never on a call or with her sound going to the car (review-64; ProactiveGate's rule).
    public static func speaksAloud(voice: Bool, quiet: Bool, presence: ProactivePresence) -> Bool {
        voice && !quiet && !presence.onCall && !presence.carPlay
    }

    /// The instruction's rule on time apart: she is told how long it has been, never to remark on it.
    public static let absenceRule = "Never remark on how long they were away, and never make them feel bad for being gone."

    /// Words that remark on their absence or make them feel bad for it (a closed list, lower-cased, apostrophes
    /// straightened). Her line with one gives way to a rule-built line, whatever the instruction said.
    static let absenceRemarks = ["where have you been", "where were you", "been a while", "been ages", "been so long",
                                 "been forever", "long time no", "you were gone", "you've been gone", "you were away",
                                 "you disappeared", "you left me", "you forgot about me", "you forgot me",
                                 "you never", "finally back", "you're finally", "about time", "abandoned"]

    /// Whether `text` remarks on how long they were away (absenceRemarks).
    public static func remarksOnAbsence(_ text: String) -> Bool {
        let t = text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        return absenceRemarks.contains { t.contains($0) }
    }

    /// Her raw reply made fit to show: tags, quotes and stage directions off, the first sentence or two, one line,
    /// at most `maxLength`. nil when nothing fit is left, or the phrase screen would flag it (crisis first).
    public static func clean(_ raw: String) -> String? {
        var s = raw
        // Emotion tags and stage directions: <happy>, [smiles], *waves*.
        for pattern in [#"<[^>]*>"#, #"\[[^\]]*\]"#, #"\*[^*]*\*"#] {
            s = s.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
        }
        s = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " \"'\u{201C}\u{201D}\u{2018}\u{2019}"))
        guard !s.isEmpty else { return nil }
        // Whole sentences while they fit.
        var out = ""
        var sentence = ""
        for ch in s {
            sentence.append(ch)
            if ".!?".contains(ch) {
                let candidate = (out + sentence.trimmingCharacters(in: .whitespaces)).trimmingCharacters(in: .whitespaces)
                if candidate.count > maxLength { break }
                out = candidate + " "
                sentence = ""
            }
        }
        if out.isEmpty {
            let whole = s.trimmingCharacters(in: .whitespaces)
            guard whole.count <= maxLength else { return nil }
            out = whole
        }
        let text = out.trimmingCharacters(in: .whitespaces)
        guard text.count >= 2, text.rangeOfCharacter(from: .letters) != nil else { return nil }
        guard CrisisBackstop.care(forUserText: text, cardEnabled: true) == nil else { return nil }
        guard !remarksOnAbsence(text) else { return nil }   // no guilt about time apart (review-64)
        return text
    }
}

/// Her mind writes the greeting: her persona's own prompt, the moment, and the instruction, straight to her model.
/// Nothing goes to her memory or her history (it is not a turn of theirs). It waits behind a turn of theirs and gives
/// way to one that starts while it writes (the aside chain, as her speaks-first lines do).
public enum OpenGreetingWriter {
    /// The longest her mind may take (review-64): past it the rule-built line is used and the write is cancelled. She
    /// greets on open; a greeting that comes half a minute later is no greeting.
    public static let limit: Duration = .seconds(12)

    nonisolated(nonsending)
    /// `openers`: what she has opened with lately (OpenerStore): her mind is told to start differently, and a line
    /// that still repeats one gives way to a rule-built line she has not said lately. `limit`: the bound on the write.
    public static func write(_ m: OpenGreetingMoment, turn: BrainPhoneTurn, calendar: Calendar,
                             openers: OpenerStore = OpenerStore(), drive: DriveFact? = nil,
                             limit: Duration = OpenGreetingWriter.limit) async -> OpenGreetingLine {
        let fallback = OpenGreetingLine(text: openers.pick(OpenGreeting.fallbacks(m, calendar: calendar), now: m.now),
                                        hers: false)
        if m.afterCare { return fallback }  // never her model's
        let box = UncheckedBox(turn)
        let out = GreetingBox()
        let instruction = OpenGreeting.instruction(m, calendar: calendar, avoid: openers.recent(now: m.now),
                                                   drive: drive)
        let now = m.now
        let writing = turn.chain.thenAside {
            if Task.isCancelled { return }
            let session = box.value.session
            let persona = session.persona
            var messages = [BrainMessage(role: "system", content: persona.stablePrompt())]
            for (user, her) in persona.examples {
                messages += [BrainMessage(role: "user", content: user), BrainMessage(role: "assistant", content: her)]
            }
            let block = persona.nowBlock(BrainClock.at(now, timeZone: calendar.timeZone))
            messages.append(BrainMessage(role: "user", content: block + "\n\n" + instruction))
            var raw = ""
            do {
                for try await piece in session.model.stream(messages) {
                    if Task.isCancelled { return }
                    raw += piece.replacingOccurrences(of: BrainSegmentStream.over, with: "")
                    if raw.count > 600 { break }
                }
            } catch {
                return
            }
            out.set(raw)
        }
        guard await bounded(limit, { await writing.value }) else {
            writing.cancel()   // her model's stream stops at its next piece
            return fallback
        }
        guard let raw = out.value, let text = OpenGreeting.clean(raw), openers.fresh(text, now: m.now) else { return fallback }
        return OpenGreetingLine(text: text, hers: true)
    }
}

/// She never opens the same way twice too soon (steal sweep #10, idea only, R-017): what she has opened with on her
/// own (greetings, calls for attention), searched before each new opener. A line is stale when the same words, or the
/// same first three words, were said within `cooldown`. Kept on the device (UserDefaults; Delete All sweeps it),
/// at most `keep` entries, newest last. Made-up text and times in its tests (R-024).
public struct OpenerStore: Codable, Sendable, Equatable {
    /// UserDefaults key on the phone (not in DeleteAll.keptKeys: Delete All sweeps it).
    public static let key = "amika.openers"
    public static let cooldown: TimeInterval = 3 * 24 * 3600
    public static let keep = 40
    /// How many recent openers her mind is told to avoid.
    public static let shown = 5

    public struct Said: Codable, Sendable, Equatable {
        public var text: String
        public var at: Date
    }

    public private(set) var said: [Said] = []

    public init() {}

    /// Lower case, letters and digits only, single spaces: "You're back, Sam!" and "you're back sam" are the same.
    public static func key(_ text: String) -> String {
        let kept = text.lowercased().unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || $0 == " " ? Character($0) : " " }
        return String(kept).split(separator: " ").joined(separator: " ")
    }

    static func opening(_ text: String) -> String {
        key(text).split(separator: " ").prefix(3).joined(separator: " ")
    }

    /// Not said, nor begun the same way, within `cooldown` of `now`.
    public func fresh(_ text: String, now: Date) -> Bool {
        let k = Self.key(text), o = Self.opening(text)
        guard !k.isEmpty else { return false }
        return !said.contains { abs(now.timeIntervalSince($0.at)) < Self.cooldown && (Self.key($0.text) == k || Self.opening($0.text) == o) }
    }

    /// The first fresh candidate; when none is, the one she said longest ago (never said counts as longest ago).
    public func pick(_ candidates: [String], now: Date) -> String {
        if let f = candidates.first(where: { fresh($0, now: now) }) { return f }
        func last(_ c: String) -> Date {
            said.last { Self.key($0.text) == Self.key(c) || Self.opening($0.text) == Self.opening(c) }?.at ?? .distantPast
        }
        return candidates.min { last($0) < last($1) } ?? candidates.first ?? ""
    }

    public mutating func record(_ text: String, at date: Date) {
        said.append(Said(text: text, at: date))
        if said.count > Self.keep { said.removeFirst(said.count - Self.keep) }
    }

    /// Her most recent openers within the cooldown, newest first (at most `shown`).
    public func recent(now: Date) -> [String] {
        Array(said.reversed().filter { abs(now.timeIntervalSince($0.at)) < Self.cooldown }.prefix(Self.shown).map(\.text))
    }
}

extension OpenGreetingWriter {
    /// Runs `work` and waits for it at most `limit`: true when it finished in time. Past the limit this returns at once
    /// and `work` is left to its caller to cancel (it is not waited for).
    public static func bounded(_ limit: Duration, _ work: @escaping @Sendable () async -> Void) async -> Bool {
        let once = FirstAnswer()
        return await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            once.hold(c)
            let timer = Task {
                try? await Task.sleep(for: limit)
                once.answer(false)
            }
            Task {
                await work()
                timer.cancel()
                once.answer(true)
            }
        }
    }
}

/// Resumes its continuation once, with the first answer given.
private final class FirstAnswer: @unchecked Sendable {
    private let lock = NSLock()
    private var waiting: CheckedContinuation<Bool, Never>?
    private var given: Bool?

    func hold(_ c: CheckedContinuation<Bool, Never>) {
        lock.lock()
        if let given { lock.unlock(); c.resume(returning: given); return }
        waiting = c
        lock.unlock()
    }

    func answer(_ value: Bool) {
        lock.lock()
        guard given == nil else { lock.unlock(); return }
        given = value
        let c = waiting
        waiting = nil
        lock.unlock()
        c?.resume(returning: value)
    }
}

private final class GreetingBox: @unchecked Sendable {
    private let lock = NSLock()
    private var raw: String?
    var value: String? { lock.lock(); defer { lock.unlock() }; return raw }
    func set(_ s: String) { lock.lock(); raw = s; lock.unlock() }
}
