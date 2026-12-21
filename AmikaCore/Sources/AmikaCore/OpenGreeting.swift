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

    public init(now: Date, lastTalk: Date? = nil, lastGreeting: Date? = nil, endedEvent: String? = nil, name: String? = nil) {
        (self.now, self.lastTalk, self.lastGreeting, self.endedEvent, self.name) = (now, lastTalk, lastGreeting, endedEvent, name)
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
        guard let t = m.lastTalk, m.now >= t else { return "You have not talked with her before today, or not for a while." }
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

    /// The instruction her mind answers (the user turn after her persona and the moment).
    public static func instruction(_ m: OpenGreetingMoment, calendar: Calendar) -> String {
        var lines = ["[They just opened the app to see you. This is not something they said.]",
                     "Greet them in one short, warm sentence (at most 12 words), as yourself, in plain words.",
                     away(m, calendar: calendar)]
        switch part(m.now, calendar: calendar) {
        case .morning: lines.append("It is morning.")
        case .afternoon: lines.append("It is afternoon.")
        case .evening: lines.append("It is evening.")
        case .night: lines.append("It is late at night.")
        }
        if let e = m.endedEvent { lines.append("Their \(e) ended a little while ago: you may ask how it went.") }
        lines.append("No question about how they feel, no advice, no emoji, no quotation marks.")
        return lines.joined(separator: "\n")
    }

    /// The rule-built greeting: when her mind is not on the phone, or her line failed the checks.
    public static func fallback(_ m: OpenGreetingMoment, calendar: Calendar) -> String {
        let name = m.name.map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 }
        if let e = m.endedEvent { return "You're back! How did the \(e) go?" }
        if let t = m.lastTalk, m.now.timeIntervalSince(t) < 6 * 3600, calendar.isDate(t, inSameDayAs: m.now) {
            return name.map { "You're back, \($0)!" } ?? "You're back!"
        }
        let hello: String
        switch part(m.now, calendar: calendar) {
        case .morning: hello = "Good morning"
        case .afternoon: hello = "Hi"
        case .evening: hello = "Good evening"
        case .night: hello = "Hey, you're up late"
        }
        return name.map { "\(hello), \($0)!" } ?? "\(hello)!"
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
        return text
    }
}

/// Her mind writes the greeting: her persona's own prompt, the moment, and the instruction, straight to her model.
/// Nothing goes to her memory or her history (it is not a turn of theirs). It waits behind a turn of theirs and gives
/// way to one that starts while it writes (the aside chain, as her speaks-first lines do).
public enum OpenGreetingWriter {
    nonisolated(nonsending)
    public static func write(_ m: OpenGreetingMoment, turn: BrainPhoneTurn, calendar: Calendar) async -> OpenGreetingLine {
        let fallback = OpenGreetingLine(text: OpenGreeting.fallback(m, calendar: calendar), hers: false)
        let box = UncheckedBox(turn)
        let out = GreetingBox()
        let instruction = OpenGreeting.instruction(m, calendar: calendar)
        let now = m.now
        await turn.chain.thenAside {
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
                    raw += piece
                    if raw.count > 600 { break }
                }
            } catch {
                return
            }
            out.set(raw)
        }.value
        guard let raw = out.value, let text = OpenGreeting.clean(raw) else { return fallback }
        return OpenGreetingLine(text: text, hers: true)
    }
}

private final class GreetingBox: @unchecked Sendable {
    private let lock = NSLock()
    private var raw: String?
    var value: String? { lock.lock(); defer { lock.unlock() }; return raw }
    func set(_ s: String) { lock.lock(); raw = s; lock.unlock() }
}
