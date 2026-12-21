import Foundation

// docs/briefs/hands-more.md item 2: "how did I sleep", "how many steps today", "what was my heart rate this
// morning". A read of HealthKit on the iPhone (sleep analysis, step count, heart rate: nothing else, and never a
// write), asked of iOS the first time it is needed, and only under AGENT.md `health.read` (default ask first).
// The numbers are said plainly with their time span. No diagnosis and no advice: outside an ordinary range she adds
// only that they could ask a doctor. Nothing leaves the phone, and the numbers are not filed in her history or her
// memory (the reply's history line has none: HandsReply.history).
// A closed grammar (D-431/D-434): the whole utterance is one of the forms below; "I slept badly", "my heart is
// racing", "steps to make a cake", "what's a normal heart rate" are talk (and a crisis screen runs before any of it).

/// What a Health read asks for.
public struct HealthAsk: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case sleep, steps, heartRate }
    public enum Span: String, Codable, Sendable { case lastNight, today, yesterday, thisMorning }
    public var kind: Kind
    public var span: Span

    public init(kind: Kind, span: Span) {
        self.kind = kind
        self.span = span
    }
}

public enum HandsHealth {
    public static let unavailable = "Health isn't available on this device."
    public static let failed = "I couldn't read Health just now."
    /// Her history line for any Health read: what was done, with no numbers (they are not kept).
    public static let historyLine = "I looked in Health for them; what it said isn't kept."
    public static let doctorNote = "If that seems unusual for you, you could ask a doctor."

    static let lead = #"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?(?:tell me\s+)?)?"#
    static let tell = #"(?:(?:tell me|show me|check)\s+)?"#
    static let patterns: [String] = [
        // 0: sleep. "how did I sleep (last night)", "how much did I sleep", "how long did I sleep last night",
        //    "how much sleep did I get", "tell me my sleep", "my sleep last night".
        lead + tell + #"(?:how (?:well )?did i sleep|how (?:much|long) did i sle?e?p|was my sleep (?:any )?(?:better|worse|good|ok|okay)(?: than (?:usual|normal))?|how (?:much|many hours of) sleep did i get|(?:what was |how was )?my sleep|how many hours did i sleep)(?:\s+(last night|yesterday|today))?(?:\s+please)?$"#,
        // 1: steps. "how many steps today", "how many steps have I done", "how many steps did I take yesterday",
        //    "what's my step count", "my steps today".
        lead + tell + #"(?:did i (?:hit|reach|get to|make) (?:my )?(?:[\w,]+ ){0,3}steps(?: yet)?|how far (?:have|did) i (?:walked|walk|gone|go)|how many steps(?: (?:have|did) i (?:done|do|taken|take|walked|walk|got|get))?(?: so far)?|what(?:'s| is| was) my step count|my step count|my steps)(?:\s+(today|yesterday|so far today|so far))?(?:\s+so far)?(?:\s+please)?$"#,
        // 2: heart rate. "what was my heart rate this morning", "what's my heart rate today", "my heart rate".
        lead + tell + #"(?:what(?:'s| is| was) my (?:average |resting )?heart rate|how was my (?:resting )?heart rate|my (?:average |resting )?heart rate)(?:\s+(this morning|today|yesterday|last night))?(?:\s+please)?$"#,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text).lowercased()
        while let last = s.last, "?.!,".contains(last) { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    public static func ask(_ text: String) -> HealthAsk? {
        let s = said(text)
        // Sleep is always the night just gone: "how did I sleep today" / "yesterday" mean it too.
        if compiled[0].search(s) != nil { return HealthAsk(kind: .sleep, span: .lastNight) }
        if let m = compiled[1].search(s) {
            return HealthAsk(kind: .steps, span: m.group(1) == "yesterday" ? .yesterday : .today)
        }
        if let m = compiled[2].search(s) {
            switch m.group(1) {
            case "this morning"?: return HealthAsk(kind: .heartRate, span: .thisMorning)
            case "yesterday"?: return HealthAsk(kind: .heartRate, span: .yesterday)
            case "last night"?: return HealthAsk(kind: .heartRate, span: .lastNight)
            default: return HealthAsk(kind: .heartRate, span: .today)
            }
        }
        return nil
    }

    public static func asks(_ text: String) -> Bool { ask(text) != nil }

    static func reply(_ text: String) -> HandsReply? {
        guard let ask = ask(text) else { return nil }
        return HandsReply(text: failed, actions: [.health(ask)], history: historyLine)
    }

    // MARK: the span

    /// The time span a read covers, on their clock: last night is 6 pm yesterday to noon today (or now, if sooner);
    /// this morning is 5 am to noon (or now); today is midnight to now; yesterday is the whole of yesterday.
    public static func interval(_ span: HealthAsk.Span, clock: HandsClock) -> DateInterval {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = clock.timeZone
        let midnight = cal.startOfDay(for: clock.now)
        func at(_ hours: Double) -> Date { midnight.addingTimeInterval(hours * 3600) }
        let upTo = { (end: Date) in min(end, clock.now) }
        switch span {
        case .today: return DateInterval(start: midnight, end: max(midnight, clock.now))
        case .yesterday: return DateInterval(start: at(-24), end: midnight)
        case .lastNight: return DateInterval(start: at(-6), end: max(at(-6), upTo(at(12))))
        case .thisMorning: return DateInterval(start: at(5), end: max(at(5), upTo(at(12))))
        }
    }

    /// Minutes asleep in the span: the union of the asleep samples (a Watch and a phone may both record a night),
    /// each clipped to the span.
    public static func asleepMinutes(_ samples: [DateInterval], within span: DateInterval) -> Int {
        let clipped = samples.compactMap { $0.intersection(with: span) }.filter { $0.duration > 0 }.sorted { $0.start < $1.start }
        var total: TimeInterval = 0
        var current: DateInterval?
        for s in clipped {
            if let c = current, s.start <= c.end {
                current = DateInterval(start: c.start, end: max(c.end, s.end))
            } else {
                if let c = current { total += c.duration }
                current = s
            }
        }
        if let c = current { total += c.duration }
        return WholeNumber.of(total / 60)
    }

    // MARK: her lines

    static func spanWords(_ span: HealthAsk.Span) -> String {
        switch span {
        case .lastNight: return "last night"
        case .today: return "today"
        case .yesterday: return "yesterday"
        case .thisMorning: return "this morning"
        }
    }

    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        let hours = h == 1 ? "1 hour" : "\(h) hours"
        let mins = m == 1 ? "1 minute" : "\(m) minutes"
        if h == 0 { return mins }
        return m == 0 ? hours : "\(hours) \(mins)"
    }

    static func grouped(_ n: Int) -> String {
        let digits = String(n)
        var out = ""
        for (i, ch) in digits.reversed().enumerated() {
            if i > 0, i % 3 == 0 { out.append(",") }
            out.append(ch)
        }
        return String(out.reversed())
    }

    /// Nothing recorded: said as that, with where to allow it (iOS never tells an app whether a read was refused).
    public static func nothing(_ ask: HealthAsk) -> String {
        let what: String
        switch ask.kind {
        case .sleep: what = "sleep"
        case .steps: what = "steps"
        case .heartRate: what = "heart rate"
        }
        return "I couldn't find any \(what) in Health for \(spanWords(ask.span)). If Amika isn't allowed to read it, you can allow it in the Health app."
    }

    /// Sleep: time asleep (asleepMinutes). Under 4 hours or over 12 adds the doctor note.
    public static func sleepLine(minutes: Int, span: HealthAsk.Span = .lastNight) -> String {
        let line = "You slept \(duration(minutes)) \(spanWords(span)), going by Health."
        return minutes < 240 || minutes > 720 ? line + " " + doctorNote : line
    }

    /// Steps: a count has no ordinary range of its own, so no note.
    public static func stepsLine(_ steps: Int, span: HealthAsk.Span) -> String {
        let count = steps == 1 ? "1 step" : "\(grouped(steps)) steps"
        return span == .today ? "You've taken \(count) today so far, going by Health." : "You took \(count) \(spanWords(span)), going by Health."
    }

    /// Heart rate: average, lowest and highest beats a minute. An average under 40 or over 100 adds the doctor note.
    public static func heartLine(average: Double, low: Double, high: Double, span: HealthAsk.Span) -> String {
        let a = WholeNumber.of(average), l = WholeNumber.of(low), h = WholeNumber.of(high)
        let range = l == h ? "" : ", between \(l) and \(h)"
        let line = "Your heart rate \(spanWords(span)) averaged \(a) beats a minute\(range), going by Health."
        return a < 40 || a > 100 ? line + " " + doctorNote : line
    }
}
