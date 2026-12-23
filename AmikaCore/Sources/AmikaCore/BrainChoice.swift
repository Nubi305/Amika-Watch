import Foundation

// The iPhone as her mind for live turns (docs/PHONE_BRAIN.md, decision D-70). His iPhone has Apple's on-device model
// and his Intel Mac starts a reply after about 8 s, so the iPhone may answer a live turn when it is the faster one,
// as herself: with her memory (recall from her brain through the Bridge, cached core facts when the Mac is away),
// her rules and a reply marked "on iPhone". Everything here is plain logic, tested on Linux; the model call is the
// iPhone's (AmikaPhone/Services/PhoneBrain.swift). Nothing here has run on a device.

// MARK: - the setting

/// Which mind answers a live turn.
public enum BrainKind: String, Codable, Sendable, CaseIterable, Equatable {
    case mac
    case iPhone = "iphone"

    public var name: String { self == .mac ? "Mac" : "iPhone" }
}

/// Settings > Her mind. Auto is the default.
public enum BrainSetting: String, Codable, Sendable, CaseIterable, Equatable {
    case auto
    case mac
    case iPhone = "iphone"

    public static let storageKey = "amika.brainSetting"

    public var title: String {
        switch self {
        case .auto: "Auto"
        case .mac: "Mac"
        case .iPhone: "iPhone"
        }
    }

    /// One line under the picker.
    public var explanation: String {
        switch self {
        case .auto: "The iPhone answers when your Mac has been slow or is away; the Mac answers when it is fast and for anything that needs her tools."
        case .mac: "Your Mac answers every turn. The iPhone only steps in, marked \"lite\", when the Mac cannot."
        case .iPhone: "This iPhone answers. The Mac still does what only it can: a Look, mail, approvals, her tools."
        }
    }
}

// MARK: - speed memory (one place: the Lab and the presence piece read it too)

/// How long each mind has lately taken, measured on the iPhone: from the end of his message (the iPhone has all of
/// it) to her first word, and to the first sound of her voice. The newest `keep` turns per mind.
public struct BrainSpeed: Codable, Sendable, Equatable {
    public static let storageKey = "amika.brainSpeed"
    public static let keep = 10

    public struct Sample: Codable, Sendable, Equatable {
        public var firstWordMs: Double
        /// nil: that turn had no voice of hers (text only).
        public var firstSoundMs: Double?
        /// Seconds since 1970, the iPhone's clock.
        public var at: TimeInterval
        /// Measured by the Bridge's probe (POST /brain/probe), not on a turn of his: her brain's first token for a
        /// fixed short prompt, without the network, his words or her voice.
        public var probe: Bool

        public init(firstWordMs: Double, firstSoundMs: Double? = nil, at: TimeInterval, probe: Bool = false) {
            self.firstWordMs = firstWordMs
            self.firstSoundMs = firstSoundMs
            self.at = at
            self.probe = probe
        }

        enum CodingKeys: String, CodingKey { case firstWordMs, firstSoundMs, at, probe }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            firstWordMs = try c.decode(Double.self, forKey: .firstWordMs)
            firstSoundMs = try c.decodeIfPresent(Double.self, forKey: .firstSoundMs)
            at = try c.decode(TimeInterval.self, forKey: .at)
            probe = try c.decodeIfPresent(Bool.self, forKey: .probe) ?? false
        }
    }

    public private(set) var mac: [Sample] = []
    public private(set) var iPhone: [Sample] = []

    public init() {}

    /// Oldest first.
    public func samples(_ brain: BrainKind) -> [Sample] { brain == .mac ? mac : iPhone }

    public mutating func record(_ brain: BrainKind, _ sample: Sample) {
        guard sample.firstWordMs.isFinite, sample.firstWordMs >= 0 else { return }
        var kept = samples(brain) + [sample]
        if kept.count > Self.keep { kept.removeFirst(kept.count - Self.keep) }
        if brain == .mac { mac = kept } else { iPhone = kept }
    }

    public mutating func record(_ brain: BrainKind, firstWordMs: Double, firstSoundMs: Double? = nil, at: TimeInterval,
                                probe: Bool = false) {
        record(brain, Sample(firstWordMs: firstWordMs, firstSoundMs: firstSoundMs, at: at, probe: probe))
    }

    /// Read from UserDefaults; anything unreadable is an empty memory, never a crash.
    public static func decoded(_ data: Data?) -> BrainSpeed {
        guard let data, let speed = try? JSONDecoder().decode(BrainSpeed.self, from: data) else { return BrainSpeed() }
        return speed
    }

    public var encoded: Data? { try? JSONEncoder().encode(self) }

    /// Median first word of the newest `last` turns; nil when there are none.
    public func medianFirstWordMs(_ brain: BrainKind, last: Int = BrainChoice.window) -> Double? {
        Self.median(samples(brain).suffix(last).map(\.firstWordMs))
    }

    /// A probe times her brain's first token for a fixed short prompt, without the network, his words, her context
    /// block or speech to text, so it is much faster than a turn of the same Mac. Auto compares like with like
    /// (intel-waits): a probe counts as `probeScale` times its time, a turn's first word as it is. Measured on GitHub's
    /// Intel runner (docs/PERF.md, "Probe next to Talk", run 47121177740: 4.1 from 2 probes); not measured on the user's Mac.
    public static let probeScale: Double = 4

    /// A sample as a turn's first word: a turn as it is, a probe scaled by `probeScale`.
    public static func turnEquivalentMs(_ sample: Sample) -> Double {
        sample.probe ? sample.firstWordMs * probeScale : sample.firstWordMs
    }

    /// Median of the newest `last` samples as turns' first words (probes scaled): what Auto compares with its limit.
    public func medianTurnFirstWordMs(_ brain: BrainKind, last: Int = BrainChoice.window) -> Double? {
        Self.median(samples(brain).suffix(last).map(Self.turnEquivalentMs))
    }

    public func medianFirstSoundMs(_ brain: BrainKind, last: Int = BrainChoice.window) -> Double? {
        Self.median(samples(brain).suffix(last).compactMap(\.firstSoundMs))
    }

    public func newest(_ brain: BrainKind) -> Sample? { samples(brain).last }

    public mutating func wipe() {
        mac = []
        iPhone = []
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
    }
}

/// One turn's stopwatch on the iPhone: started when his message is whole, stopped at her first word and first sound.
public struct BrainTurnClock: Sendable, Equatable {
    public let brain: BrainKind
    public let startedAt: TimeInterval
    public private(set) var wordAt: TimeInterval?
    public private(set) var soundAt: TimeInterval?

    public init(brain: BrainKind, startedAt: TimeInterval) {
        self.brain = brain
        self.startedAt = startedAt
    }

    public mutating func word(at now: TimeInterval) { if wordAt == nil { wordAt = now } }
    public mutating func sound(at now: TimeInterval) { if soundAt == nil { soundAt = now } }

    /// nil when she never said a word (a failed or stopped turn is not a speed).
    public var sample: BrainSpeed.Sample? {
        guard let wordAt else { return nil }
        return BrainSpeed.Sample(firstWordMs: (wordAt - startedAt) * 1000, firstSoundMs: soundAt.map { ($0 - startedAt) * 1000 },
                                 at: startedAt)
    }
}

// MARK: - what only the Mac has

/// Why a turn must go to the Mac whatever the setting says: the iPhone has no camera of hers, no mail or messages, no
/// approvals and none of her other tools. Reminders, timers, alarms and reading his calendar are not here: the
/// iPhone's own hands do them (Hands.swift, docs/briefs/phone-hands.md), and with the Mac as her mind and reachable
/// the Bridge still does them, as before.
/// Whether his last turn was about mail, for MacNeed.of(_:afterMail:): "send it" right after "did Dana email me" is
/// mail. Kept in memory only, for five minutes; a turn about anything else ends it, and Delete All forgets it.
public struct MailTurnMemory: Sendable, Equatable {
    public static let window: TimeInterval = 300
    private var mailAt: TimeInterval?

    public init() {}

    public func afterMail(now: TimeInterval) -> Bool {
        guard let mailAt else { return false }
        return now - mailAt <= Self.window && now >= mailAt
    }

    public mutating func saw(_ need: MacNeed?, at now: TimeInterval) { mailAt = need == .mail ? now : nil }

    public mutating func wipe() { mailAt = nil }
}

public enum MacNeed: String, Sendable, Equatable, CaseIterable {
    case look
    case mail
    case approvals
    case tools

    public var line: String {
        switch self {
        case .look: "a Look needs the Mac"
        case .mail: "mail and messages need the Mac"
        case .approvals: "approvals need the Mac"
        case .tools: "her tools are on the Mac"
        }
    }

    /// A word rule on his words: a turn asks for what only the Mac does. A word that is itself a request ("inbox",
    /// "unread", "play some music") is enough; a word of ordinary talk ("message", "meeting", "news", "weather") counts
    /// only beside a request for it ("check my messages", "what's on my calendar"), so how he feels about a message, a
    /// meeting, the news or his thoughts is talk, answered by her (the app review's finding: with her mind on the
    /// iPhone, a turn sent to an absent Mac waited out the Bridge and got Lite or "Bridge offline"). English only.
    /// `afterMail`: his turn before this one (within `afterMailWindow`) was about mail, so "send it", "forward that"
    /// carries it on (D-422's class rule for the transfer verbs, below).
    /// `policy`: the iPhone's AGENT.md (the lead's review, SHOULD 5). A hands intent the Mac would do (an event added,
    /// the weather, music, a message or a call) goes to the Mac only while its tool runs without asking; off or ask
    /// first, the iPhone's hands take it and gate it there (AgentHands.gate). nil: the Mac's own gate decides.
    public static func of(_ text: String, afterMail: Bool = false, policy: AgentPolicy? = nil) -> MacNeed? {
        if SpokenRequest.route(text) != .talk { return .look }
        let flat = " " + text.lowercased().replacingOccurrences(of: "’", with: "'")
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'-")).inverted)
            .filter { !$0.isEmpty }.joined(separator: " ") + " "
        func has(_ phrases: [String]) -> Bool { phrases.contains { flat.contains(" " + $0 + " ") } }
        if has(lookWords) { return .look }
        // Her hands on the iPhone (Hands.intent): a reminder, a timer, an alarm, a read of his calendar. Before mail:
        // "remind me at 5 to answer Dana's email" is a reminder.
        // A bare "set a timer" too: the hands ask how long (HandsSlot, D-422).
        // errands step 1: an event added to their calendar stays the Mac's tools while the Mac is there; the iPhone's
        // hands add it (read back, on their yes) when the Mac is away (Hands.onPhone).
        // errands step 3: the weather too stays the Mac's while it is there (its Bridge asks Open-Meteo).
        // errands steps 5 and 7: music, a message or a call too (the Bridge's tools, while the Mac is there).
        if let intent = Hands.intent(text) {
            guard [.calendarAdd, .weather, .music, .compose].contains(intent) else { return nil }
            if let policy, !macRuns(text, intent: intent, policy: policy) { return nil }
        }
        if HandsSlot.bareOrder(text) != nil { return nil }
        // Who does the verb (the lead on fable-review-app round 8): a clause asks her when it orders her ("send…",
        // "check…", "forward…"), asks her ("can you", "could you", "please", "I need you to", "will you") or is his own
        // question about his things ("did I get anything from the bank in my email", "any new messages"). "I", "we",
        // "she"… doing the verb ("I wanted to write a note to my mom", "I draft a message every night") is talk.
        for clause in requestClauses(text) {
            if let need = need(in: clause, afterMail: afterMail) { return need }
        }
        return nil
    }

    /// Whether every tool the order uses runs without asking (the review of hands-more 007cc07, MUST 2): the intent's
    /// tool and, for a message or a call to a name, contacts.read (the Bridge looks the name up in the Mac's Contacts).
    /// Any one off or ask first keeps the order on the iPhone, where AgentHands.gate holds or refuses it.
    /// `freeWords` (inject-guard): so does a turn of any text from Siri or Shortcuts (IntentWords).
    static func macRuns(_ text: String, intent: HandsIntent, policy: AgentPolicy,
                        freeWords: Bool = IntentWords.shared.running) -> Bool {
        if freeWords { return false }
        var tools = AgentHands.tool(intent).map { [$0] } ?? []
        if intent == .compose, HandsCompose.order(text).map({ HandsCompose.number($0.to) == nil }) ?? true {
            tools.append("contacts.read")
        }
        return tools.allSatisfy { AgentHands.gate(tool: $0, policy: policy) == .run }
    }

    /// The thing a request clause asks for. `clause.verb` is the order or ask's first word, when it has one.
    private static func need(in clause: RequestClause, afterMail: Bool) -> MacNeed? {
        let words = " " + clause.words.joined(separator: " ") + " "
        func has(_ phrases: [String]) -> Bool { phrases.contains { words.contains(" " + $0 + " ") } }
        let verb = clause.verb.map { " " + $0 + " " } ?? ""
        func verbIs(_ list: [String]) -> Bool { list.contains { verb.hasPrefix(" " + $0 + " ") } }
        if verbIs(approvalVerbs) || has(approvalThings) { return .approvals }
        if verbIs(mailVerbs) || has(mailThings) { return .mail }
        // A send, forward, reply or write to someone is mail only with mail in the clause: a thing of mail (above), a
        // recipient after "to", an address, or "this", "that", "it" right after a turn about mail (D-422: a class rule,
        // no sentence by sentence). "Would you send me away too" names none of these: talk.
        if verbIs(transferVerbs) {
            let first = clause.verb?.split(separator: " ").first.map(String.init)
            let rest = Array(clause.words.drop { $0 != first }.dropFirst())
            if mailRecipient(after: rest) || clause.words.contains(where: { $0.contains("@") })
                || (afterMail && rest.first.map(objectWords.contains) == true) { return .mail }
        }
        if verbIs(writingVerbs) { return nil }  // writing to someone is never a request for her tools
        if verbIs(toolVerbs) || has(toolThings) { return .tools }
        // A meeting, a timer or his calendar: her tools only for an order (add, move, cancel, schedule…); his question
        // about them is a read, the iPhone's hands' (Hands.intent) or talk ("are there any good days left on my calendar").
        if clause.verb != nil || clause.own, has(calendarThings) { return .tools }
        return nil
    }

    struct RequestClause {
        var words: [String]
        /// The first words of the order or ask ("send a text…"), nil for his question.
        var verb: String?
        /// Only his own thing, named in talk ("…the meeting on my calendar tomorrow"): it counts as asked for.
        var own = false
    }

    /// Where a clause ends: a thing past one is not the request's ("check on my dad, the news never stops").
    static let clauseBreaks = [" and ", " but ", " so ", " then ", " because ", " though ", " even though ", " while "]

    /// Words before an order that leave it an order: "hey Amika, now just send…".
    static let fillers: Set<String> = ["ok", "okay", "hey", "hi", "amika", "now", "just", "also", "oh", "um", "uh", "well",
                                       "quick", "quickly", "first", "real", "yo", "alright"]

    /// Orders: a clause that starts with one of these asks her.
    static let orders = ["send", "forward", "reply", "respond", "email", "e-mail", "text", "message", "dm", "write to",
                         "write back", "write an", "write a", "draft", "answer", "check", "read", "find", "open", "show",
                         "tell", "summarize", "summarise", "go through", "search", "google", "look up", "look for", "play",
                         "put on", "translate", "browse", "approve", "deny", "reject", "decline", "schedule", "book",
                         "add", "cancel", "move", "set up", "turn on", "turn off", "switch on", "switch off", "dim", "get me",
                         "pull up", "list", "give me", "set the", "set a", "set an", "set my", "mark"]
    /// Orders that are talk with the words after them: "tell me the truth about the meeting", "find the words".
    static let talkOrders = ["tell me the truth", "tell me something", "tell me i'm", "tell me it's", "tell me a story",
                             "find the words", "find the courage", "find the strength", "find the time", "find the energy",
                             "check on", "check in on", "check myself", "check yourself", "play it cool", "play along"]
    /// His own things: a talk question that names one is still his question about it ("do I have to bring anything to
    /// the meeting on my calendar tomorrow"), and only that thing counts.
    static let ownThings = ["calendar", "schedule", "email", "emails", "inbox", "mail", "messages", "texts", "notes", "tasks"]
    /// Writing to someone: never a request for her tools ("I want to write a letter to my dad before the meeting").
    static let writingVerbs = ["write", "draft", "send", "forward", "reply", "respond", "email", "e-mail", "text", "message", "dm"]
    /// Asks: in a clause, the words after one ask her ("could you look…", "I need you to forward…").
    static let askMarkers = ["can you", "could you", "would you", "will you", "can u", "could u", "please", "i need you to",
                             "i want you to", "i'd like you to", "i would like you to", "help me", "i want to", "i'd like to",
                             "i would like to", "let's", "lets"]
    /// His questions about his things or the world's: "did my brother text me back", "is there anything new in my email".
    static let questionStarts = ["do i have", "did i get", "have i got", "did i", "is there", "are there", "any", "anything",
                                 "what's", "whats", "what is", "what did", "what does", "what do", "what was", "what were",
                                 "when is", "when's", "when does", "who sent", "who wrote", "who emailed", "who texted",
                                 "who's", "how's", "how is", "did", "has", "have",
                                 // Real tasks step 2: "I wonder if Ken ever emailed me back" asks too.
                                 "i wonder if", "i wonder whether", "i was wondering if"]
    /// Questions that are talk: "do I have to answer the email from my ex", "any news is bad news".
    static let talkQuestions = ["do i have to", "have i got to", "did i miss the point", "any news is", "any news was",
                                "any new is", "how do i", "what's the point", "what is the point", "what if", "did i ever",
                                "have i ever", "did i do", "did i say", "did i mess", "did i make", "have i been",
                                // Real tasks step 2: wondering about someone, themselves or a feeling is talk; a name asks.
                                "i wonder if i", "i wonder if he", "i wonder if she", "i wonder if they", "i wonder if we", "i wonder if you", "i wonder if it", "i wonder if my", "i wonder if his", "i wonder if her", "i wonder if their", "i wonder whether i", "i wonder whether he", "i wonder whether she", "i wonder whether they", "i wonder whether we", "i wonder whether you", "i wonder whether it", "i wonder whether my", "i wonder whether his", "i wonder whether her", "i wonder whether their", "i was wondering if i", "i was wondering if he", "i was wondering if she", "i was wondering if they", "i was wondering if we", "i was wondering if you", "i was wondering if it", "i was wondering if my", "i was wondering if his", "i was wondering if her", "i was wondering if their"]

    /// The clauses of his words that ask her: an order at the start, an ask anywhere (from the ask on), or his question.
    static func requestClauses(_ text: String) -> [RequestClause] {
        var lowered = " " + text.lowercased().replacingOccurrences(of: "’", with: "'") + " "
        for mark in [",", ";", ":", ".", "!", "?", "\n", " - ", "—", "–"] { lowered = lowered.replacingOccurrences(of: mark, with: " | ") }
        for word in clauseBreaks { lowered = lowered.replacingOccurrences(of: word, with: " | ") }
        var asked: [RequestClause] = []
        for piece in lowered.components(separatedBy: "|") {
            var words = piece.components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'-")).inverted)
                .filter { !$0.isEmpty }
            while let first = words.first, fillers.contains(first) { words.removeFirst() }
            guard !words.isEmpty else { continue }
            let joined = " " + words.joined(separator: " ") + " "
            func starts(_ phrase: String) -> Bool { joined.hasPrefix(" " + phrase + " ") }
            if talkOrders.contains(where: starts) {
                // Talk, unless it names his own thing ("find the time of the meeting in my email"): then that thing.
                let own = zip(words, words.dropFirst()).filter { $0.0 == "my" && ownThings.contains($0.1) }.flatMap { [$0.0, $0.1] }
                if !own.isEmpty { asked.append(RequestClause(words: own, verb: nil, own: true)) }
                continue
            }
            if let order = orders.first(where: starts) {
                asked.append(RequestClause(words: words, verb: order))
                continue
            }
            if let marker = askMarkers.first(where: { joined.contains(" " + $0 + " ") }),
               let range = joined.range(of: " " + marker + " ") {
                let rest = joined[range.upperBound...].split(separator: " ").map(String.init)
                let tail = " " + rest.joined(separator: " ") + " "
                if talkOrders.contains(where: { tail.hasPrefix(" " + $0 + " ") }) { continue }
                let order = orders.first { tail.hasPrefix(" " + $0 + " ") }
                asked.append(RequestClause(words: rest, verb: order))
                continue
            }
            if talkQuestions.contains(where: starts) {
                let own = zip(words, words.dropFirst()).filter { $0.0 == "my" && ownThings.contains($0.1) }.flatMap { [$0.0, $0.1] }
                if !own.isEmpty { asked.append(RequestClause(words: own, verb: nil, own: true)) }
                continue
            }
            if questionStarts.contains(where: starts) { asked.append(RequestClause(words: words, verb: nil)) }
        }
        return asked
    }

    static let lookWords = ["camera", "take a photo", "take a picture", "take a look", "look at this", "look at that", "look at my",
                            "look at what", "what do you see", "can you see", "do you see", "selfie", "what am i holding",
                            "what am i wearing", "what's this", "what is this", "in front of me",
                            // Real tasks step 2: a label or a screen to read, a living thing to name.
                            "read this label", "read the label", "what does this label say", "what does this say",
                            "what's on my screen", "whats on my screen", "what is on my screen", "read my screen",
                            "plant is this", "flower is this", "bug is this", "insect is this", "bird is this", "tree is this",
                            "mushroom is this", "breed is this", "spider is this", "snake is this"]
    /// Orders that are mail by themselves: "forward that photo to my wife", "send the meeting notes to Chris".
    /// Verbs that are mail by themselves: "text my brother", "email Maria", "message Dana".
    static let mailVerbs = ["email", "e-mail", "text", "message", "dm"]
    /// Verbs that move something to someone: mail only with mail in the clause (`need(in:)`).
    static let transferVerbs = ["send", "forward", "reply", "respond", "write to", "write back"]
    /// The thing carried on from a turn about mail: "send it", "forward that to him".
    static let objectWords: Set<String> = ["this", "that", "it"]
    /// After "to": a word that is a place, a state or a verb, never someone to write to ("send me to bed").
    static let notRecipients: Set<String> = ["be", "go", "sleep", "bed", "hell", "school", "work", "jail", "prison", "heaven",
                                             "a", "an", "this", "that", "it", "there", "here", "away", "back", "home",
                                             "do", "get", "make", "stop", "leave", "come", "die", "rest", "pieces"]
    /// Words before someone after "to" ("to my accountant", "to the team"): skipped to reach the recipient.
    static let recipientLeads: Set<String> = ["my", "our", "his", "her", "their", "your", "the"]

    /// Someone named after "to" in the words after a transfer verb: "forward the receipt to my accountant", "reply to
    /// Dana", "send it to them". "Send me to bed", "send me away too", "respond to that" name no one.
    static func mailRecipient(after words: [String]) -> Bool {
        for (i, word) in words.enumerated() where word == "to" {
            var j = i + 1
            if j < words.count, recipientLeads.contains(words[j]) { j += 1 }
            if j < words.count, !notRecipients.contains(words[j]) { return true }
        }
        return false
    }
    /// Mail in a request clause: "read the last message from my mom", "check if Alex answered my text".
    static let mailThings = ["note", "notes", "invite", "invitation", "inbox", "gmail", "outlook", "mail", "mails", "email",
                             "emails", "e-mail", "e-mails", "message", "messages", "text", "texts", "texted", "emailed",
                             "newsletter", "newsletters", "sender", "unread", "replied", "reply", "voicemail", "voicemails",
                             "dm", "dms", "wrote", "written", "write back", "answered", "msg", "msgs"]
    static let approvalVerbs = ["approve", "deny", "reject", "decline"]
    static let approvalThings = ["approve", "approval", "approvals", "approved", "permission", "pending"]
    /// Orders that are her tools by themselves: "search the web…", "look up when the pharmacy closes", "play…".
    static let toolVerbs = ["search", "google", "look up", "look for", "play", "put on", "translate", "browse"]
    /// Her tools in a request clause: "what's the weather", "find the latest news about the storm". Timer, alarm and
    /// calendar reads are the iPhone's hands (Hands.intent, above); a new meeting or a change stays here.
    static let calendarThings = ["timer", "alarm", "calendar", "schedule", "meeting", "meetings", "appointment", "appointments"]
    static let toolThings = ["weather", "forecast", "umbrella", "search", "news", "lights", "thermostat", "website", "web",
                             "online", "internet", "download", "stocks", "price", "tasks", "todo", "to-do", "music", "song",
                             "songs", "playlist", "podcast", "listen", "note that", "list",
                             // Real tasks step 2: what is using the Mac ("what's using all my cpu").
                             "cpu", "ram", "disk space"]
}


// MARK: - who answers this turn

/// The decision for one live turn, and why (the Lab shows `line`).
public struct BrainChoice: Sendable, Equatable {
    public enum Reason: Sendable, Equatable {
        case needsMac(MacNeed)
        /// Apple's model cannot run on this iPhone right now.
        case iPhoneUnavailable
        case setToMac
        case setToIPhone
        /// Auto: the Mac could not be reached before this turn.
        case macAway
        /// Auto: too few measured Mac turns to call it slow.
        case macUnknown
        /// Auto: median first word of the Mac's last turns, in ms, over the limit (a probe counted as a turn: BrainSpeed.probeScale).
        case macSlow(Double)
        case macFast(Double)
        /// Her own mind is on this iPhone (her GGUF verified): the iPhone answers, the Mac is the optional bigger brain.
        case herMind
    }

    /// The Mac is slow when the median first word of its last `window` turns is over this.
    public static let slowMs: Double = 3_000
    public static let window = 5
    /// Fewer measured Mac turns than this: nothing is known, the Mac answers.
    public static let minSamples = 3

    public var brain: BrainKind
    public var reason: Reason

    public init(brain: BrainKind, reason: Reason) {
        self.brain = brain
        self.reason = reason
    }

    /// - `need`: what only the Mac has for this turn (MacNeed.of his words; nil for a spoken turn not yet heard).
    /// - `iPhoneAvailable`: Apple's model can run now (LiteAvailability.available).
    /// - `macAway`: the Mac was already known unreachable before this turn (LiteSwitch is in lite).
    public static func decide(setting: BrainSetting, need: MacNeed?, iPhoneAvailable: Bool, macAway: Bool, speed: BrainSpeed,
                              now: TimeInterval) -> BrainChoice {
        if let need { return BrainChoice(brain: .mac, reason: .needsMac(need)) }
        guard iPhoneAvailable else { return BrainChoice(brain: .mac, reason: .iPhoneUnavailable) }
        switch setting {
        case .mac: return BrainChoice(brain: .mac, reason: .setToMac)
        case .iPhone: return BrainChoice(brain: .iPhone, reason: .setToIPhone)
        case .auto: break
        }
        if macAway { return BrainChoice(brain: .iPhone, reason: .macAway) }
        let measured = speed.samples(.mac)
        guard measured.count >= minSamples, let median = speed.medianTurnFirstWordMs(.mac, last: window) else {
            return BrainChoice(brain: .mac, reason: .macUnknown)
        }
        guard median > slowMs else { return BrainChoice(brain: .mac, reason: .macFast(median)) }
        return BrainChoice(brain: .iPhone, reason: .macSlow(median))
    }

    /// What the Lab shows: "iPhone: your Mac's first word took 8.1 s (median of its last 5 turns, limit 3 s)".
    public var line: String {
        let why: String
        switch reason {
        case .needsMac(let need): why = need.line
        case .iPhoneUnavailable: why = "Apple's model is not available on this iPhone"
        case .setToMac: why = "you chose the Mac"
        case .setToIPhone: why = "you chose the iPhone"
        case .macAway: why = "your Mac cannot be reached"
        case .macUnknown: why = "fewer than \(Self.minSamples) Mac turns measured yet"
        case .macSlow(let ms): why = "your Mac's first word took \(BrainLab.seconds(ms)) (median of its last \(Self.window) turns, limit \(BrainLab.seconds(Self.slowMs)))"
        case .macFast(let ms): why = "your Mac's first word took \(BrainLab.seconds(ms)) (median of its last \(Self.window) turns, limit \(BrainLab.seconds(Self.slowMs)))"
        case .herMind: why = "her own mind is on this iPhone"
        }
        return "\(brain.name): \(why)"
    }

    /// The label of a reply made on the iPhone (the capsule beside her line): "on iPhone" when Auto or the setting
    /// chose the iPhone, "lite" when the iPhone only stepped in for a Mac that failed.
    public static func label(iPhoneWasChosen: Bool) -> ReplyMode { iPhoneWasChosen ? .phone : .lite }

    /// The iPhone's model refused or failed on a turn it was chosen for.
    public enum AfterFailure: Sendable, Equatable {
        /// Nothing of hers went out yet: the same turn goes to the Mac.
        case askMac
        /// The Mac is not there either: Lite's existing error path (the Bridge's own text), never a canned refusal.
        case errorPath
        /// Part of her reply already went out: the turn ends there (StreamRelay's `stream_broke`).
        case endAsBroken
    }

    public static func afterIPhoneFailure(sentAnything: Bool, macAway: Bool) -> AfterFailure {
        if sentAnything { return .endAsBroken }
        return macAway ? .errorPath : .askMac
    }
}

// MARK: - her memory on the iPhone's path

/// POST /brain/recall (bridge/phone_brain.py): what her brain's recall would put in her context for this message.
public struct BrainRecall: Codable, Sendable, Equatable {
    public var facts: [String]
    public var moments: [String]
    /// His name, home, birthday, work: kept on the iPhone for when the Mac is away.
    public var core: [String]
    public var block: String
    /// "brain" | "none" (her brain did not answer in time, or has no such route).
    public var source: String
    /// Her brain's honesty rule (D-65, with her whole conversation) calls this message a sincere "are you an AI?".
    public var asksAI: Bool

    enum CodingKeys: String, CodingKey { case facts, moments, core, block, source, asksAI = "asks_ai" }

    public init(facts: [String] = [], moments: [String] = [], core: [String] = [], block: String = "", source: String = "none",
                asksAI: Bool = false) {
        self.facts = facts
        self.moments = moments
        self.core = core
        self.block = block
        self.source = source
        self.asksAI = asksAI
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        facts = try c.decodeIfPresent([String].self, forKey: .facts) ?? []
        moments = try c.decodeIfPresent([String].self, forKey: .moments) ?? []
        core = try c.decodeIfPresent([String].self, forKey: .core) ?? []
        block = try c.decodeIfPresent(String.self, forKey: .block) ?? ""
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? "none"
        asksAI = try c.decodeIfPresent(Bool.self, forKey: .asksAI) ?? false
    }

    public var fromBrain: Bool { source == "brain" }
}

/// The body of POST /brain/recall and POST /brain/screen.
public struct BrainTextRequest: Codable, Sendable, Equatable {
    public var text: String
    public init(text: String) { self.text = String(text.prefix(2_000)) }
}

/// POST /brain/screen: the Bridge's crisis guard and medical rule on his words.
public struct BrainScreenResponse: Codable, Sendable, Equatable {
    public var care: StreamCare?
    public var screened: Bool

    public init(care: StreamCare? = nil, screened: Bool = false) {
        self.care = care
        self.screened = screened
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        care = (try? c.decodeIfPresent(StreamCare.self, forKey: .care)) ?? nil
        screened = try c.decodeIfPresent(Bool.self, forKey: .screened) ?? false
    }
}

/// The core facts from the last good recall, kept on the iPhone like the persona summary (UserDefaults; wiped by
/// Delete All and by Delete Lite Data).
public struct PhoneMemoryCache: Codable, Sendable, Equatable {
    public static let storageKey = "amika.phoneBrain.core"
    public static let maxFacts = 12
    public static let recallBudget: TimeInterval = 0.3

    public private(set) var core: [String] = []
    public private(set) var savedAt: TimeInterval?

    public init() {}

    /// Only an answer from her brain changes the cache: an empty one too (her memory was wiped on the Mac).
    /// Returns true when the cache changed and must be saved.
    @discardableResult
    public mutating func update(from recall: BrainRecall, now: TimeInterval) -> Bool {
        guard recall.fromBrain else { return false }
        let fresh = Array(recall.core.map { LiteText.clean($0, limit: PhoneMemory.factChars) }.filter { !$0.isEmpty }.prefix(Self.maxFacts))
        savedAt = now
        guard fresh != core else { return false }
        core = fresh
        return true
    }

    public mutating func wipe() {
        core = []
        savedAt = nil
    }

    /// memory-see: a Forget takes the facts it reaches from this copy too. Returns true when it changed.
    @discardableResult
    public mutating func forget(where drop: (String) -> Bool) -> Bool {
        let kept = core.filter { !drop($0) }
        guard kept.count != core.count else { return false }
        core = kept
        return true
    }
}

/// What she has in mind for one message on the iPhone.
public struct PhoneMemory: Sendable, Equatable {
    public static let factChars = 240
    public static let momentChars = 360
    public static let maxChars = 900

    public var facts: [String]
    public var moments: [String]
    /// True when her brain did not answer within the budget and these are the cached core facts.
    public var fromCache: Bool

    /// `recall`: the Bridge's answer, nil when it was late or unreachable.
    public static func forTurn(recall: BrainRecall?, cache: PhoneMemoryCache) -> PhoneMemory {
        guard let recall, recall.fromBrain else { return PhoneMemory(facts: cache.core, moments: [], fromCache: true) }
        return PhoneMemory(facts: recall.facts, moments: recall.moments, fromCache: false)
    }

    /// The lines that go into her prompt, in her brain's own wording (amika-brain memory.py `Recall.block`), each
    /// line cleaned and the whole cut to `maxChars` by dropping whole lines from the end. Empty when she remembers
    /// nothing that fits.
    public var block: String {
        var lines: [String] = []
        let known = facts.map { LiteText.clean($0, limit: Self.factChars) }.filter { !$0.isEmpty }
        if !known.isEmpty {
            lines.append("What you remember about him:")
            lines += known.map { "- " + $0 }
        }
        let earlier = moments.map { LiteText.clean($0, limit: Self.momentChars) }.filter { !$0.isEmpty }
        if !earlier.isEmpty {
            lines.append("Earlier conversations this reminds you of:")
            lines += earlier.map { "- " + $0 }
        }
        while lines.joined(separator: "\n").count > Self.maxChars, lines.count > 1 { lines.removeLast() }
        if let last = lines.last, last.hasSuffix(":") { lines.removeLast() }  // a heading with nothing under it
        return lines.joined(separator: "\n")
    }
}

// MARK: - filing the turn in her brain

/// One exchange answered on the iPhone, for POST /brain/turns: her brain files it as it files its own.
public struct PhoneTurn: Codable, Sendable, Equatable {
    public var turnId: String
    public var sessionId: String
    public var user: String
    public var amika: String
    public var at: String
    /// A spoken Forget (review 67 A): the ids of the turns that went here ([]: she asked, or nothing went). Her brain on
    /// the Mac deletes those and never works out "that" again by itself. nil: any other turn.
    public var forgot: [String]?

    enum CodingKeys: String, CodingKey { case turnId = "turn_id", sessionId = "session_id", user, amika, at, forgot }

    public init(turnId: String, sessionId: String, user: String, amika: String, at: String, forgot: ForgetSaid? = nil) {
        self.forgot = forgot.map { $0.turns.prefix(200).map { String($0.prefix(80)) } }
        self.turnId = String(turnId.prefix(80))
        self.sessionId = String(sessionId.prefix(128))
        self.user = String(user.prefix(2_000))
        self.amika = forgot?.keptLine ?? String(amika.prefix(2_000))  // with nothing named
        self.at = at
    }
}

public struct PhoneTurnsUpload: Codable, Sendable, Equatable {
    public var turns: [PhoneTurn]
    public init(turns: [PhoneTurn]) { self.turns = turns }
}

/// The Bridge's answer to POST /brain/turns. With HTTP 503 (her brain away) the turns stay in the outbox.
public struct PhoneTurnsFiled: Codable, Sendable, Equatable {
    public var filed: Int
    public var skipped: Int
    public var stored: Int
    /// "filed" | "none" (a brain that cannot be told: OpenAmika itself, mock mode).
    public var brain: String
    public var error: String
}

/// The turns waiting for the Mac, oldest first. The rules of the Watch's RetryQueue (bounded, safe to keep on disk,
/// emptied by Delete All), for turns instead of Watch messages: a turn is his words and hers, so the queue lives in
/// the app's own UserDefaults and nowhere else.
public struct PhoneTurnOutbox: Codable, Sendable, Equatable {
    public static let storageKey = "amika.phoneBrain.outbox"
    public static let capacity = 50
    /// With no Mac to take them (her own mind, no Mac paired) the turns would wait for ever: none is kept longer than
    /// a week, as Chat's cache (review fable-app item 12). A turn whose time cannot be read counts as now.
    public static let maxAge: TimeInterval = 7 * 24 * 3600

    public private(set) var pending: [PhoneTurn] = []
    public private(set) var dropped = 0

    public init() {}

    public var isEmpty: Bool { pending.isEmpty }

    /// A turn with nothing said on either side is not kept; nor one older than `maxAge`.
    public mutating func append(_ turn: PhoneTurn, now: Date = Date()) {
        guard !turn.user.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !turn.amika.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !Self.stale(turn, now: now),
              !pending.contains(where: { $0.turnId == turn.turnId }) else { return }
        pending.append(turn)
        if pending.count > Self.capacity {
            dropped += pending.count - Self.capacity
            pending.removeFirst(pending.count - Self.capacity)
        }
    }

    /// Files a turn for the Mac. With none set up nothing waits: no Mac will ever take it (the lead, from
    /// release-gate's pictures: "Turns waiting for your Mac: 4" with no Mac). Chat and her memory here keep the turn
    /// either way. `macSetUp`: BridgePairing.isSetUp. Returns whether it was queued.
    @discardableResult
    public mutating func file(_ turn: PhoneTurn, macSetUp: Bool, now: Date = Date()) -> Bool {
        guard macSetUp else { return false }
        append(turn, now: now)
        return true
    }

    /// The outbox as this launch opens it, from its file (`saved`). What older builds queued with no Mac set up is
    /// cleared, once: `cleared` says to remove the file (this file only: Chat's and her memory's are others). A file
    /// that can't be read (before the iPhone's first unlock, when the Mac's address can't be read either) clears nothing.
    public static func opened(_ saved: Data?, macSetUp: Bool, now: Date = Date()) -> (outbox: PhoneTurnOutbox, cleared: Bool) {
        guard let saved, var box = try? JSONDecoder().decode(PhoneTurnOutbox.self, from: saved) else { return (PhoneTurnOutbox(), false) }
        guard macSetUp else { return (PhoneTurnOutbox(), true) }
        box.prune(now: now)
        return (box, false)
    }

    /// What Settings says of them: nothing with no Mac paired.
    public func waitingCount(macPaired: Bool) -> Int? { macPaired ? pending.count : nil }

    /// The turns older than `maxAge` go (at load and before an upload); they count as dropped.
    public mutating func prune(now: Date = Date()) {
        let before = pending.count
        pending.removeAll { Self.stale($0, now: now) }
        dropped += before - pending.count
    }

    static func stale(_ turn: PhoneTurn, now: Date) -> Bool {
        guard let at = ISO8601.parse(turn.at) else { return false }
        return now.timeIntervalSince(at) > maxAge
    }

    /// Takes everything for one upload. Put it back with `restore` when the upload fails.
    public mutating func drain() -> [PhoneTurn] {
        defer { pending = [] }
        return pending
    }

    public mutating func restore(_ turns: [PhoneTurn], now: Date = Date()) {
        let newer = pending
        pending = []
        for turn in turns + newer { append(turn, now: now) }
    }

    public mutating func wipe() {
        pending = []
        dropped = 0
    }
}

// MARK: - her prompt on the iPhone

public enum PhonePrompt {
    public static let maxChars = 1_600
    /// She is herself here, not a stand-in: what she lacks on the iPhone is said plainly so she never pretends.
    static let phoneNote = "Right now you are answering on his iPhone, because it is quicker than his Mac. You are yourself. "
        + "Under his message you may find what you remember about him: use it naturally, and do not invent memories that are "
        + "not there. Here you cannot see through the camera, read his mail or messages, or use your tools: if he asks for "
        + "one of those, say you will do it from the Mac. Keep replies to one to three short spoken sentences, no lists, no "
        + "emoji, no stage directions."
    /// With no Mac paired: no Mac to be quicker than or to do things from, and they/them (review-56).
    static let phoneNoMacNote = "Right now you are answering on their iPhone. You are yourself. "
        + "Under their message you may find what you remember about them: use it naturally, and do not invent memories that "
        + "are not there. Here you cannot see through the camera, read their mail or messages, or use your tools: if they ask "
        + "for one of those, say plainly that you cannot do it on this iPhone yet. Keep replies to one to three short spoken "
        + "sentences, no lists, no emoji, no stage directions."
    static let honestyNote = "You are an AI. If he sincerely asks whether you are an AI or a real person, say that you are an AI."
    static let honestyNoMacNote = "You are an AI. If they sincerely ask whether you are an AI or a real person, say that you are an AI."
    static let quietNote = "it is his quiet hours, so be brief and calm"

    /// The instructions for the on-device session: her persona excerpts (verbatim, from the Bridge), the note above,
    /// her rules, and what the iPhone knows right now. Never longer than `maxChars`; the persona part shrinks first.
    public static func build(persona: PersonaSummary, context c: LiteContext) -> String {
        let person = PromptPerson.of(c)
        let persona = persona.forPrompt(macPaired: c.macPaired)
        var facts = ["time \(LiteText.clean(c.time, limit: 64))",
                     "\(person.talking) \(c.device == "watch" ? "Apple Watch" : "iPhone")"]
        if c.quietHours { facts.append(c.macPaired ? quietNote : person.quiet) }
        if c.healthContextEnabled {  // spec 2.7: only when the user turned Health Context on
            if let hr = c.heartRate { facts.append("heart rate \(hr)") }
            if let steps = c.stepsToday { facts.append("steps today \(steps)") }
            if c.workoutActive { facts.append("in a workout") }
        }
        var outside: [String] = []
        // D-59: only the digest's own summary line, as Lite gets it; no subject or body of any mail reaches this prompt.
        if let digest = LiteText.untrusted(person.waiting, c.digestSummary, limit: 200) {
            let age = c.digestAge.map { " (\(LiteText.clean($0, limit: 40)))" } ?? ""
            outside.append(digest + age)
        }
        if let look = LiteText.untrusted(person.camera, c.lastLookDescription, limit: 160) {
            outside.append(look)
        }
        var tail = c.macPaired
            ? phoneNote + " " + honestyNote + " " + LitePrompt.medicalNote
            : phoneNoMacNote + " " + honestyNoMacNote + " " + person.medicalNote
        tail += "\n[Context: " + (facts + outside).joined(separator: "; ") + "]"
        if !outside.isEmpty { tail += " " + LitePrompt.untrustedRule }
        let name = LiteText.clean(persona.personaName, limit: 40)
        let budget = max(0, min(LitePrompt.personaChars, maxChars - tail.count - 2))
        var who = LiteText.clean(persona.summary, limit: budget)
        if who.isEmpty { who = "You are \(name.isEmpty ? "Amika" : name)." }
        let text = who + "\n" + tail
        return text.count <= maxChars ? text : String(text.prefix(maxChars))
    }

    /// One turn's prompt, in the order her brain uses (context, what she remembers, his words).
    public static func turn(_ text: String, time: String, memory: PhoneMemory) -> String {
        let block = memory.block
        let now = "(now: \(LiteText.clean(time, limit: 64)))"
        // A medical question (MedicalRule, the Bridge's rule) carries the instruction with it, as on Lite's path.
        let note = MedicalRule.isMedical(text) ? " [\(LitePrompt.medicalNote)]" : ""
        return ([now] + (block.isEmpty ? [] : [block]) + [LiteText.clean(text, limit: 500) + note]).joined(separator: "\n")
    }
}

// MARK: - her reply as a stream

/// When a reply on the iPhone's path is held until it is whole (D-65): the lead's `Honesty.holdsReply` on his words
/// and his earlier messages here, or her brain's own rule on its whole conversation (`BrainRecall.asksAI`, which also
/// knows a role-play he set up on the Mac). Either one is enough: a held reply only costs the first sentence's head start.
public enum PhoneHonesty {
    public static func holds(_ text: String, earlier: [String], recall: BrainRecall?) -> Bool {
        Honesty.holdsReply(to: text, earlier: earlier) || recall?.asksAI == true
    }

    /// Her whole held reply, made honest as the Mac's brain makes it (`Honesty.repaired`), with the line for no
    /// known question ("Yes, I'm an AI..."). Use `repair(for:)` when his words are known.
    public static let repair: @Sendable (String) -> (text: String, fired: Bool) = { Honesty.repaired($0) }

    /// The same, with the fixed line that answers `question` as he asked it (`Honesty.line(for:)`).
    public static func repair(for question: String?) -> @Sendable (String) -> (text: String, fired: Bool) {
        { Honesty.repaired($0, to: question) }
    }
}

/// Turns the on-device model's growing reply into the pieces a Bridge stream is made of: text as it comes, and each
/// sentence once it is complete (the iPhone speaks it and sends it on as a `sentence` event).
public struct PhoneReplyStream: Sendable, Equatable {
    public enum Piece: Sendable, Equatable {
        case text(String)
        case sentence(index: Int, text: String)
    }

    /// Her reply on this path is cut here, at a sentence or a word (the model is asked for one to three sentences).
    public static let maxChars = 600

    /// A reply to a sincere "are you an AI?" is held until it is whole.
    public let holdWhole: Bool
    /// Her words handed out so far.
    public private(set) var text = ""
    public private(set) var sentences = 0
    private var spokenUpTo = 0  // characters of `text` already given out as sentences
    private var full = false

    public init(holdWhole: Bool = false) {
        self.holdWhole = holdWhole
    }

    /// `snapshot`: the model's whole reply so far.
    public mutating func feed(_ snapshot: String) -> [Piece] {
        guard !holdWhole, !full else { return [] }
        return take(Self.tidy(snapshot), final: false)
    }

    /// The model finished. `repair`: the honesty rule for a held reply. Returns the last pieces, her whole reply, and
    /// whether the honesty rule had to act.
    public mutating func finish(_ snapshot: String, repair: (@Sendable (String) -> (text: String, fired: Bool))? = nil)
        -> (pieces: [Piece], text: String, fired: Bool) {
        var whole = Self.tidy(snapshot)
        var fired = false
        if holdWhole, let repair {
            let made = repair(whole)
            whole = Self.tidy(made.text)
            fired = made.fired
        }
        let pieces = full ? [] : take(whole, final: true)
        return (pieces, text, fired)
    }

    private mutating func take(_ snapshot: String, final: Bool) -> [Piece] {
        // The model rewrote what already went out: nothing more is sent until it is whole, then what follows.
        guard snapshot.hasPrefix(text) else { return final ? closing() : [] }
        var out: [Piece] = []
        var all = snapshot
        if all.count > Self.maxChars {
            all = Self.cut(all)
            full = true
        }
        if all.count > text.count {
            out.append(.text(String(all.dropFirst(text.count))))
            text = all
        }
        out += complete(final: final || full)
        return out
    }

    private mutating func closing() -> [Piece] { complete(final: true) }

    /// The sentences of `text` not yet given out. Not final: only those followed by more text.
    private mutating func complete(final: Bool) -> [Piece] {
        var out: [Piece] = []
        let chars = Array(text)
        var start = spokenUpTo
        var i = start
        while i < chars.count {
            if Self.enders.contains(chars[i]) {
                var end = i
                while end + 1 < chars.count, Self.enders.contains(chars[end + 1]) || Self.closers.contains(chars[end + 1]) { end += 1 }
                let followed = end + 1 < chars.count && chars[end + 1].isWhitespace
                if followed, !Self.isAbbreviation(chars, endingAt: i) {
                    let sentence = String(chars[start...end]).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !sentence.isEmpty {
                        out.append(.sentence(index: sentences, text: sentence))
                        sentences += 1
                    }
                    start = end + 1
                }
                i = end
            }
            i += 1
        }
        if final, start < chars.count {
            let rest = String(chars[start...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !rest.isEmpty {
                out.append(.sentence(index: sentences, text: rest))
                sentences += 1
            }
            start = chars.count
        }
        spokenUpTo = start
        return out
    }

    static let enders: Set<Character> = [".", "!", "?", "…", "。", "！", "？"]
    static let closers: Set<Character> = ["\"", "'", "”", "’", ")"]
    static let abbreviations: Set<String> = ["mr", "mrs", "ms", "dr", "st", "vs", "e.g", "i.e", "etc", "no"]

    /// "Dr." and "e.g." do not end a sentence; nor does an initial ("J.").
    private static func isAbbreviation(_ chars: [Character], endingAt dot: Int) -> Bool {
        guard chars[dot] == "." else { return false }
        var begin = dot
        while begin > 0, !chars[begin - 1].isWhitespace { begin -= 1 }
        let word = String(chars[begin..<dot]).lowercased()
        return abbreviations.contains(word) || (word.count == 1 && word.first!.isLetter && word != "i" && word != "a")
    }

    /// One line of plain text: the model's line breaks and doubled spaces are flattened.
    static func tidy(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Cut to `maxChars`: after the last whole sentence that fits, else at a word with an ellipsis.
    static func cut(_ text: String) -> String {
        let head = Array(text.prefix(maxChars))
        if let last = head.lastIndex(where: { enders.contains($0) }), last > maxChars / 3 { return String(head[...last]) }
        let words = String(head.prefix(maxChars - 1))
        let atWord = words.lastIndex(of: " ").map { String(words[..<$0]) } ?? words
        return atWord.trimmingCharacters(in: .whitespaces) + "…"
    }
}

// MARK: - her care on this path

public enum PhoneCare {
    /// The `care` on the last event of a turn the iPhone answered. The Bridge's verdict (POST /brain/screen) when it
    /// answered in time: it has the crisis guard and the medical rule. Without one, the rules here: the phrase backstop
    /// (CrisisBackstop, card only when his switch is on) and the medical rule (MedicalRule, the note whatever the
    /// switch). nil: nothing to show.
    public static func onReply(screen: BrainScreenResponse?, userText: String, cardEnabled: Bool) -> StreamCare? {
        if let screen, screen.screened { return screen.care }
        let card = CrisisBackstop.care(forUserText: userText, cardEnabled: cardEnabled)
        let medical = MedicalRule.isMedical(userText)
        guard card != nil || medical else { return nil }
        guard let card else { return StreamCare(kind: "medical", notes: ["medical"]) }
        return StreamCare(kind: card.kind, categories: card.categories.map(\.rawValue), sources: card.sources, version: card.version,
                          notes: medical ? ["medical"] : [])
    }
}

// MARK: - measuring the Mac without a slow turn

/// POST /brain/probe (bridge/phone_brain.py): her brain answers a fixed short prompt, nothing filed, spoken or logged
/// but the time. While the iPhone answers for a slow Mac, no turn of his measures the Mac, so this does.
public struct BrainProbeResult: Codable, Sendable, Equatable {
    public var probed: Bool
    public var firstWordMs: Double?
    /// "" | "talking" (a Talk is being answered) | "busy" (her brain is answering or wiping) | "no_route" | "unreachable"
    public var reason: String

    enum CodingKeys: String, CodingKey { case probed, firstWordMs = "first_word_ms", reason }

    public init(probed: Bool, firstWordMs: Double? = nil, reason: String = "") {
        self.probed = probed
        self.firstWordMs = firstWordMs
        self.reason = reason
    }
}

public enum BrainProbe {
    /// At most this often.
    public static let every: TimeInterval = 30 * 60
    /// Her brain on an Intel Mac may take several seconds for its first token.
    public static let timeout: TimeInterval = 30

    /// Ask now? Only when the Mac is reachable, no Talk is running here, and the last probe (asked, whatever came of
    /// it) is `every` old. Only Auto uses the number, so nothing is asked under the other settings.
    public static func due(setting: BrainSetting, macReachable: Bool, talking: Bool, lastAskedAt: TimeInterval?,
                           now: TimeInterval) -> Bool {
        guard setting == .auto, macReachable, !talking else { return false }
        guard let lastAskedAt else { return true }
        return now - lastAskedAt >= every || now < lastAskedAt  // a clock set back never stops the probe for good
    }
}

// MARK: - the Lab (docs/LAB.md)

/// What the Lab shows about her two minds: each one's last turns, and which Auto would pick now and why.
public enum BrainLab {
    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var detail: String
    }

    public static let notMeasured = "not measured yet"

    /// "8.1 s"; under a second "640 ms".
    public static func seconds(_ ms: Double) -> String {
        ms < 1_000 ? "\(Int(ms.rounded())) ms" : String(format: "%.1f s", ms / 1_000)
    }

    /// One line per mind: medians of the last 5, and how many turns are kept.
    public static func summary(_ brain: BrainKind, speed: BrainSpeed) -> String {
        let kept = speed.samples(brain).count
        guard let word = speed.medianFirstWordMs(brain) else { return "\(brain.name): \(notMeasured)" }
        let sound = speed.medianFirstSoundMs(brain).map(seconds) ?? "no voice measured"
        return "\(brain.name): first word \(seconds(word)), first sound \(sound) (median of the last \(min(kept, BrainChoice.window)); \(kept) kept)"
    }

    /// The last turns of one mind, newest first: "8.1 s to her first word, 9.4 s to her first sound".
    public static func turns(_ brain: BrainKind, speed: BrainSpeed) -> [Row] {
        speed.samples(brain).reversed().enumerated().map { index, sample in
            let sound = sample.probe ? "probe: her brain's first token, no voice"
                : sample.firstSoundMs.map { "\(seconds($0)) to her first sound" } ?? "no voice"
            return Row(id: "\(brain.rawValue)-\(index)", title: "\(seconds(sample.firstWordMs)) to her first word", detail: sound)
        }
    }

    /// What Auto would pick now for an ordinary turn, whatever the setting is.
    public static func autoNow(iPhoneAvailable: Bool, macAway: Bool, speed: BrainSpeed, now: TimeInterval) -> String {
        "Auto would pick the " + BrainChoice.decide(setting: .auto, need: nil, iPhoneAvailable: iPhoneAvailable, macAway: macAway,
                                                    speed: speed, now: now).line
    }
}

// MARK: - one turn on the iPhone, as a Bridge stream

/// Runs one reply of the on-device model as the events a Bridge stream is made of, so the iPhone's StreamingRelay
/// (Stop, barge-in, who speaks, the crisis card, the Watch's chunks) treats it as it treats a turn from the Mac.
/// The model, the voice and the Bridge's screening are handed in; tests hand in fakes.
public enum PhoneBrainTurn {
    public enum Ending: Sendable, Equatable {
        /// Her whole reply went out, ended by a `done` event.
        case answered(text: String, honestyFired: Bool)
        /// The model refused, failed or said nothing. `sentAnything` false: no event went out, the turn can still go
        /// to the Mac (BrainChoice.afterIPhoneFailure). True: the caller ends the stream as broken.
        case failed(sentAnything: Bool)
    }

    /// - `snapshots`: the model's whole reply so far, each time it grows.
    /// - `voice`: her voice for one sentence (base64 PCM16, 24 kHz mono), nil when there is none.
    /// - `care`: the Bridge's verdict on his words (POST /brain/screen), nil when it has none or cannot be asked. It is
    ///   awaited only after her last sentence went out: her words never wait for it.
    /// - `shared`: her context carries text shared from another app (SharedReply): her reply waits until it is whole and
    ///   is read before any of it goes out.
    /// - `tone`: how her mind said a sentence (LineTones); nil: guessed from its marks, as her mind does untagged. It
    ///   goes out with the sentence, so her face shows it while it is heard (Feeling.swift).
    public static func run(snapshots: AsyncThrowingStream<String, Error>, holdWhole: Bool = false,
                           repair: (@Sendable (String) -> (text: String, fired: Bool))? = nil,
                           tone: @Sendable (String) -> String? = { _ in nil },
                           voice: @Sendable (String) async -> String?,
                           care: @Sendable () async -> StreamCare?,
                           shared: Bool = SharedReply.shared.carried,
                           emit: @Sendable (StreamEvent) async -> Void) async -> Ending {
        var stream = PhoneReplyStream(holdWhole: holdWhole || shared)
        let repair = shared ? SharedReply.repair(after: repair) : repair
        var latest = ""
        var sent = false
        var felt = ReplyFeeling()
        func send(_ pieces: [PhoneReplyStream.Piece]) async {
            for piece in pieces {
                sent = true
                switch piece {
                case .text(let delta): await emit(.text(delta))
                case .sentence(let index, let text):
                    let how = felt.takes(text, tone: tone(text) ?? BrainReply.guessTone(text))
                    await emit(.sentence(StreamSentence(index: index, text: text, emotion: how,
                                                        avatarState: Feeling.avatarState(tone: how), audioBase64: await voice(text))))
                }
            }
        }
        do {
            for try await snapshot in snapshots {
                latest = snapshot
                await send(stream.feed(snapshot))
            }
        } catch {
            // Broke off after a sentence (the app review's crisis finding): the turn's care still goes out, so the
            // closing message carries the card. Nothing sent: the turn is answered another way, which screens it.
            if sent, let care = await care() { await emit(.care(care)) }
            return .failed(sentAnything: sent)
        }
        TurnStages.mark("snapshots-done")
        let end = stream.finish(latest, repair: repair)
        guard !end.text.isEmpty else {
            if sent, let care = await care() { await emit(.care(care)) }
            return .failed(sentAnything: sent)
        }
        await send(end.pieces)
        TurnStages.mark("voiced")
        var done = StreamDone(text: end.text)
        done.care = await care()
        TurnStages.mark("cared")
        if done.care == nil { (done.emotion, done.avatarState) = (felt.last, felt.ending) }
        await emit(.done(done))
        return .answered(text: end.text, honestyFired: end.fired)
    }
}

// MARK: - the Bridge's routes for this path (bridge/phone_brain.py)

extension BridgeClient {
    /// POST /brain/recall. The caller gives her memory `PhoneMemoryCache.recallBudget` in all: late or failed, it uses
    /// the cached core facts (`PhoneMemory.forTurn(recall: nil, ...)`).
    public func brainRecall(_ text: String) async throws -> BrainRecall {
        let response = try await raw("POST", "brain/recall", json: BrainTextRequest(text: text), timeout: PhoneMemoryCache.recallBudget)
        return try phoneBrainDecode(BrainRecall.self, response, allow: [200])
    }

    /// POST /brain/turns. Returns nil when her brain is away or busy (HTTP 503): keep the turns for the next try.
    public func fileBrainTurns(_ turns: [PhoneTurn]) async throws -> PhoneTurnsFiled? {
        let response = try await raw("POST", "brain/turns", json: PhoneTurnsUpload(turns: turns), timeout: 15)
        if response.status == 503 { return nil }
        return try phoneBrainDecode(PhoneTurnsFiled.self, response, allow: [200])
    }

    /// POST /brain/screen: the crisis guard and the medical rule on his words.
    public func brainScreen(_ text: String) async throws -> BrainScreenResponse {
        let response = try await raw("POST", "brain/screen", json: BrainTextRequest(text: text), timeout: 8)
        return try phoneBrainDecode(BrainScreenResponse.self, response, allow: [200])
    }

    /// POST /brain/probe: her brain's first token for a fixed short prompt.
    public func brainProbe() async throws -> BrainProbeResult {
        let response = try await raw("POST", "brain/probe", json: [String: String](), timeout: BrainProbe.timeout)
        return try phoneBrainDecode(BrainProbeResult.self, response, allow: [200])
    }

    private func phoneBrainDecode<T: Decodable>(_ type: T.Type, _ response: HTTPResponse, allow: Set<Int>) throws -> T {
        switch response.status {
        case 401: throw BridgeError.unauthorized
        case 429: throw BridgeError.rateLimited
        case let status where !allow.contains(status): throw BridgeError.badStatus(status)
        default: break
        }
        do { return try JSONDecoder().decode(type, from: response.body) } catch { throw BridgeError.invalidResponse }
    }
}

// MARK: - The Mac is away and the turn needs it

/// A turn the word rule gives the Mac (MacNeed) while the Mac cannot be reached: no mind here can do it, so she says
/// so, in her voice, with a fixed line. No model is asked, so nothing can be made up ("you have two new emails").
/// The line promises nothing: nothing here keeps the request for later. (The lead's design point on D-70.)
public enum MacAway {
    public static func line(for need: MacNeed) -> String {
        let cannot: String
        switch need {
        case .look: cannot = "I can't look"
        case .mail: cannot = "I can't check your messages"
        case .approvals: cannot = "I can't see or answer approvals"
        case .tools: cannot = "I can't do that"
        }
        return "I can't reach your Mac right now, so \(cannot). Ask me again when it's back."
    }

    /// The line for a Mac that was never paired (fable-review-app round 3): true, and no promise it comes back.
    public static func line(for need: MacNeed, paired: Bool) -> String {
        guard !paired else { return line(for: need) }
        let what: String
        switch need {
        case .look: what = "Looking through the camera"
        case .mail: what = "Checking your messages"
        case .approvals: what = "Seeing and answering approvals"
        case .tools: what = "That"
        }
        return "\(what) needs a Mac, and no Mac is set up with me, so I can't do it here."
    }

    /// The line to say instead of any model, or nil when this turn is not one of those. `careShown`: the turn's
    /// crisis verdict shows a card; with her mind ready she answers with care and no Mac line comes first
    /// (`careFirst`, fable-review-app round 3: "I can't reach your Mac" was the first thing he heard).
    public static func answer(_ choice: BrainChoice, macAway: Bool, paired: Bool = true, careShown: Bool = false,
                              herMindReady: Bool = false) -> String? {
        guard macAway, case .needsMac(let need) = choice.reason else { return nil }
        if careFirst(choice, macAway: macAway, careShown: careShown, herMindReady: herMindReady) { return nil }
        return line(for: need, paired: paired)
    }

    /// A flagged turn that also reads as a Mac request, the Mac away, her mind ready: her own turn, with the crisis
    /// note, and no Mac line. Without her mind the fixed line stays, with the card beside it.
    public static func careFirst(_ choice: BrainChoice, macAway: Bool, careShown: Bool, herMindReady: Bool) -> Bool {
        guard macAway, careShown, herMindReady, case .needsMac = choice.reason else { return false }
        return true
    }

    /// The fixed line as the one snapshot of a reply, for PhoneBrainTurn.run: the same sentences, voice, label, care
    /// (the crisis card and the medical note on his words) and Stop as any reply of hers on this path.
    public static func reply(_ line: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { go in
            go.yield(line)
            go.finish()
        }
    }
}
