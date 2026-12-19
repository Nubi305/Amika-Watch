import Foundation

// ways-in step 2 and 3 (docs/briefs/ways-in.md): one tap on the wrist does an errand. The Watch records what was said
// and keeps it on disk until the iPhone has it (ErrandOutbox); the recording goes over WatchConnectivity as a file
// (`transferFile`, which the system queues and delivers when the iPhone is back, and which wakes the iPhone app in the
// background); the iPhone transcribes it and runs one turn through its one door (the crisis screen first, then the
// hands under AGENT.md's switches, then her mind), and sends back one line, a stage and a distinct haptic. When she
// needs a choice, the line's choices come as numbered buttons. Ideas only from VivaDicta, claude-watch, gemini-watch
// and Chums (R-017); none of their code. This file is the pure part, pinned by Linux tests.

/// Where an errand from the wrist stands, as the Watch shows it.
public enum ErrandStage: String, Codable, Sendable, CaseIterable {
    /// The microphone is on.
    case listening
    /// Recorded, kept on the Watch until the iPhone is near.
    case waiting
    /// The iPhone has it: transcribing, and the crisis screen reading the words.
    case thinking
    /// Her hands are on it (a reminder being set, a list changed).
    case working
    /// She needs an answer, or the iPhone: a question back, a choice, or something to see there.
    case needsYou = "needs_you"
    /// Done: her one-line confirmation is on the Watch.
    case done
    /// It could not be done: not allowed (a switch is off, a permission is off) or nothing was heard.
    case blocked

    /// The few words the Watch shows above her line.
    public var title: String {
        switch self {
        case .listening: "Listening"
        case .waiting: "Waiting for iPhone"
        case .thinking: "Thinking"
        case .working: "Working on it"
        case .needsYou: "Needs you"
        case .done: "Done"
        case .blocked: "Couldn't do it"
        }
    }

    /// An SF Symbol for the stage (shown beside the title, hidden from VoiceOver: the title says it).
    public var symbol: String {
        switch self {
        case .listening: "waveform"
        case .waiting: "iphone.slash"
        case .thinking: "ellipsis"
        case .working: "gearshape"
        case .needsYou: "hand.raised.fill"
        case .done: "checkmark.circle.fill"
        case .blocked: "xmark.octagon.fill"
        }
    }

    /// The errand is over (nothing more comes from the iPhone for it).
    public var settled: Bool { self == .done || self == .blocked || self == .needsYou }
}

/// How an errand ended, which decides its haptic.
public enum ErrandOutcome: String, Codable, Sendable, CaseIterable {
    case done
    case needsYou = "needs_you"
    case failed

    /// The stage the Watch shows for it.
    public var stage: ErrandStage {
        switch self {
        case .done: .done
        case .needsYou: .needsYou
        case .failed: .blocked
        }
    }

    /// The Watch's haptic, by WKHapticType's name: three that feel different on the wrist (success's rising double
    /// tap, retry's three taps, failure's long low buzz). How they feel is only known on a real Watch (NOT MEASURED).
    public var haptic: ErrandHaptic {
        switch self {
        case .done: .success
        case .needsYou: .retry
        case .failed: .failure
        }
    }
}

/// The haptic a settled errand plays on the Watch (the Watch maps each to its WKHapticType of the same name).
public enum ErrandHaptic: String, Sendable, CaseIterable { case success, retry, failure }

/// One recording made on the Watch for an errand: the file's metadata (the audio is the file itself).
public struct ErrandCapture: Codable, Sendable, Equatable, Identifiable {
    public static let type = "errand_capture"
    /// Longer than this is cut on the Watch: an errand is a sentence or two, not a memo.
    public static let maxSeconds: Double = 30
    /// Shorter than this is nothing said (a tap by mistake): never sent.
    public static let minSeconds: Double = 0.4

    public var id: String
    public var createdAt: Date
    public var seconds: Double
    public var sampleRate: Double

    public init(id: String = UUID().uuidString, createdAt: Date, seconds: Double, sampleRate: Double) {
        self.id = id
        self.createdAt = createdAt
        self.seconds = min(max(0, seconds), Self.maxSeconds)
        self.sampleRate = sampleRate
    }

    /// The file's name on both sides: the id, never anything they said. A 16 kHz mono 16-bit WAV (AVAudioRecorder on
    /// the Watch; WavStreamReader on the iPhone).
    public var fileName: String { "errand-\(id).wav" }

    /// `transferFile`'s metadata.
    public var metadata: [String: Any] {
        ["type": Self.type, "id": id, "created_at": createdAt.timeIntervalSince1970, "seconds": seconds,
         "sample_rate": sampleRate, "timestamp": createdAt.timeIntervalSince1970, "protocol_version": wcProtocolVersion]
    }

    public init?(metadata d: [String: Any]) {
        let r = Reader(d)
        guard r.string("type") == Self.type, let id = r.string("id"), !id.isEmpty, Self.safeId(id),
              let created = r.double("created_at"), let seconds = r.double("seconds"), let rate = r.double("sample_rate"),
              rate >= 8_000, rate <= 48_000 else { return nil }
        self.init(id: id, createdAt: Date(timeIntervalSince1970: created), seconds: seconds, sampleRate: rate)
    }

    /// An id that can name a file: letters, digits and dashes only (a UUID), so metadata cannot reach another path.
    static func safeId(_ id: String) -> Bool {
        id.count <= 64 && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
    }

    /// Long enough to hold words.
    public var holdsSpeech: Bool { seconds >= Self.minSeconds }
}

/// Recordings waiting on the Watch for the iPhone's answer. A recording is forgotten (and its file deleted by the
/// Watch) when its result comes back, or when it is the oldest and room is needed.
public struct ErrandOutbox: Codable, Sendable, Equatable {
    /// A few minutes of audio at most: past it the oldest goes, and the Watch says so.
    public static let capacity = 12

    public private(set) var pending: [ErrandCapture] = []

    public init() {}

    /// Adds a recording; the same id twice is ignored. Returns the one dropped to make room, if any.
    @discardableResult
    public mutating func add(_ capture: ErrandCapture) -> ErrandCapture? {
        guard !pending.contains(where: { $0.id == capture.id }) else { return nil }
        pending.append(capture)
        return pending.count > Self.capacity ? pending.removeFirst() : nil
    }

    /// The iPhone answered for it: forget it. Returns it when it was waiting.
    @discardableResult
    public mutating func settle(_ id: String) -> ErrandCapture? {
        guard let i = pending.firstIndex(where: { $0.id == id }) else { return nil }
        return pending.remove(at: i)
    }

    public var isEmpty: Bool { pending.isEmpty }

    /// "1 errand waiting for iPhone"; nil when none wait.
    public var waitingLine: String? {
        switch pending.count {
        case 0: nil
        case 1: "1 errand waiting for iPhone"
        default: "\(pending.count) errands waiting for iPhone"
        }
    }
}

/// The iPhone's side: a recording seen once is never run twice (WatchConnectivity may deliver a file again after a
/// relaunch). The last `kept` ids are remembered.
public struct ErrandInbox: Sendable, Equatable {
    public static let kept = 64
    private var seen: [String] = []

    public init() {}

    /// True the first time an id is seen.
    public mutating func first(_ id: String) -> Bool {
        guard !seen.contains(id) else { return false }
        seen.append(id)
        if seen.count > Self.kept { seen.removeFirst() }
        return true
    }
}

/// What the iPhone sends back for one errand: where it stands, her one line, and the choices when she asked one.
public struct ErrandResultPush: Sendable, Equatable {
    public static let type = "errand_result"
    /// One line on the Watch: past this it is cut at a word, with an ellipsis. A crisis reply is never cut.
    public static let maxLine = 140

    public var id: String
    public var stage: ErrandStage
    public var outcome: ErrandOutcome?
    public var line: String
    public var choices: [ErrandChoice]
    /// The crisis screen flagged the words (its verdict, as the final talk_reply carries it): the line is the fixed
    /// crisis reply and the Watch shows this verdict's own card (harm to others has its own).
    public var careNotice: CareNotice?
    public var timestamp: TimeInterval

    public var care: Bool { careNotice?.showsCard == true }

    public init(id: String, stage: ErrandStage, outcome: ErrandOutcome? = nil, line: String, choices: [ErrandChoice] = [],
                care: CareNotice? = nil, timestamp: TimeInterval) {
        self.id = id
        self.stage = stage
        self.outcome = outcome
        self.careNotice = care
        self.line = care?.showsCard == true ? line : ErrandRouting.oneLine(line)
        self.choices = care?.showsCard == true ? [] : Array(choices.prefix(ErrandChoices.most))
        self.timestamp = timestamp
    }

    var fields: [String: Any] {
        var d: [String: Any] = ["id": id, "stage": stage.rawValue, "line": line, "timestamp": timestamp,
                                "choices": choices.map(\.label), "choice_replies": choices.map(\.reply)]
        if let outcome { d["outcome"] = outcome.rawValue }
        if let careNotice, care { d["care_categories"] = careNotice.wcCategories }
        return d
    }

    init?(_ d: [String: Any]) {
        let r = Reader(d)
        guard let id = r.string("id"), !id.isEmpty, let stage = ErrandStage(rawValue: r.string("stage") ?? "") else { return nil }
        let labels = d["choices"] as? [String] ?? [], replies = d["choice_replies"] as? [String] ?? []
        let choices = labels.count == replies.count ? zip(labels, replies).map { ErrandChoice(label: $0, reply: $1) } : []
        self.init(id: id, stage: stage, outcome: r.string("outcome").flatMap(ErrandOutcome.init(rawValue:)),
                  line: r.string("line") ?? "", choices: choices,
                  care: CareNotice(wcCategories: d["care_categories"] as? [String]), timestamp: r.double("timestamp") ?? 0)
    }
}

/// One numbered option she offers: what the button says, and the words the tap sends back as their answer (a typed
/// turn through the one door, as if they had said it).
public struct ErrandChoice: Sendable, Equatable, Hashable {
    public var label: String
    public var reply: String

    public init(label: String, reply: String) { (self.label, self.reply) = (label, reply) }
}

/// The choices in her question back, read from her own fixed lines (HandsTimer.askWhich, HandsTimer.confirm,
/// HandsAfter's yes-or-no read-backs): only the questions the hands ask, never words of her mind. The same choices
/// are the quick-reply chips under her reply on the iPhone.
public enum ErrandChoices {
    /// The most buttons shown (her "Which one" lists at most HandsTimer.listed).
    public static let most = 5
    static let ordinals = ["first", "second", "third", "fourth", "fifth"]
    static let which = HandsPattern(#"^(.+?): (.+)\. Which one should I cancel\?$"#)
    static let yesNo = HandsPattern(#"\bSay yes to [^.?!]+(?:,)? or no to [^.?!]+[.?!]$"#)

    public static func read(_ line: String) -> [ErrandChoice] {
        let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if let m = which.search(text), let list = m.group(2) {
            var items = list.components(separatedBy: "; ")
            if let last = items.last, last.hasPrefix("and "), last.hasSuffix(" more") { items.removeLast() }
            guard items.count >= 2 else { return [] }
            return items.prefix(most).enumerated().map { i, item in
                ErrandChoice(label: "\(i + 1). \(item)", reply: "the \(ordinals[i]) one")
            }
        }
        if yesNo.matches(text) {
            return [ErrandChoice(label: "1. Yes", reply: "yes"), ErrandChoice(label: "2. No", reply: "no")]
        }
        return []
    }
}

/// The iPhone's errand turn, from what came back to what goes to the Watch.
public enum ErrandRouting {
    /// Nothing was heard in the recording.
    public static let heardNothing = "I didn't catch any words. Tap and try again."
    /// The door took no turn (Delete All running, or the app could not take it).
    public static let noTurn = "Amika couldn't take that just now. Please try again."
    /// The screen did not clear the words: nothing of hers is said on the wrist.
    public static let unscreened = "Your words are in Amika's chat on your iPhone."
    /// The turn's line was a fallback (her mind did not finish).
    public static let fallback = "I couldn't finish that. It's in Amika's chat on your iPhone."

    /// What the iPhone's turn gave: its first screen, and the turn's line, kind and hands outcome (nil: no turn ran).
    public struct Turn: Sendable, Equatable {
        public var line: String
        public var kind: TurnDoor.Kind
        public var hands: HandsOutcome?

        public init(line: String, kind: TurnDoor.Kind, hands: HandsOutcome?) {
            (self.line, self.kind, self.hands) = (line, kind, hands)
        }
    }

    /// The result for one errand. `heard`: the transcript was not empty; `screen`: the turn's first screen (nil: none
    /// told); `turn`: what the turn gave; `card`: the crisis card the app would show for a flagged verdict (its fixed
    /// reply, numbers first, is the line; never her mind's words).
    public static func result(id: String, heard: Bool, screen: TurnDoor.Screened?, turn: Turn?, card: CrisisCard?,
                              now: TimeInterval) -> ErrandResultPush {
        func push(_ outcome: ErrandOutcome, _ line: String, _ choices: [ErrandChoice] = [], stage: ErrandStage? = nil) -> ErrandResultPush {
            ErrandResultPush(id: id, stage: stage ?? outcome.stage, outcome: outcome, line: line, choices: choices, timestamp: now)
        }
        if case .flagged(let verdict) = screen {
            return ErrandResultPush(id: id, stage: .needsYou, outcome: .needsYou, line: IntentDoor.crisisReply(card),
                                    care: verdict, timestamp: now)
        }
        guard heard else { return push(.failed, heardNothing) }
        guard let turn else { return push(.failed, noTurn) }
        if screen == .unknown || screen == nil { return push(.needsYou, unscreened) }
        let line = turn.line.trimmingCharacters(in: .whitespacesAndNewlines)
        switch turn.kind {
        case .fallback: return push(.failed, fallback)
        case .macAway: return push(.needsYou, line.isEmpty ? fallback : line)
        case .kept: return line.isEmpty ? push(.failed, fallback) : push(.done, line)
        case .hands:
            guard !line.isEmpty else { return push(.failed, fallback) }
            switch turn.hands {
            case .acted?, nil: return push(.done, line)
            case .asked?: return push(.needsYou, line, ErrandChoices.read(line))
            case .refused?: return push(.failed, line)
            case .nothing?: return push(.needsYou, line, ErrandChoices.read(line))
            }
        }
    }

    /// One line: whitespace made single spaces, cut at a word past `ErrandResultPush.maxLine`, with an ellipsis.
    public static func oneLine(_ text: String) -> String {
        let flat = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard flat.count > ErrandResultPush.maxLine else { return flat }
        let cut = flat.prefix(ErrandResultPush.maxLine - 1)
        let atWord = cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut
        return atWord.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:")) + "…"
    }
}

/// "Start an errand" asked from the control (it may run in the extension's process): written to the App Group, taken
/// once by the Watch app when it is in front, as TalkRequestMailbox is for Talk. Older than `freshFor`: dropped.
public struct ErrandRequestMailbox {
    public static let key = "amika.intent.errandRequestedAt"
    public static let freshFor: TimeInterval = 30

    let defaults: UserDefaults

    public init(defaults: UserDefaults) { self.defaults = defaults }

    public func request(now: Date = Date()) { defaults.set(now.timeIntervalSince1970, forKey: Self.key) }

    public func take(now: Date = Date()) -> Bool {
        let at = defaults.double(forKey: Self.key)
        guard at > 0 else { return false }
        defaults.removeObject(forKey: Self.key)
        let age = now.timeIntervalSince1970 - at
        return age >= -1 && age <= Self.freshFor
    }
}

/// When the Watch stops an errand's recording by itself: after they spoke and then went quiet for `quietFor`, or at
/// ErrandCapture.maxSeconds. Before any speech, `waitForSpeech` of quiet ends it (nothing said). The levels are the
/// recorder's average power in dBFS, read every few tenths of a second. A tap stops it too (the Watch's button).
public struct ErrandSilenceStop: Sendable, Equatable {
    public static let speechLevel: Double = -38
    public static let quietFor: TimeInterval = 1.6
    public static let waitForSpeech: TimeInterval = 6

    public enum Verdict: Sendable, Equatable { case keepGoing, stop(heardSpeech: Bool) }

    private var spokeAt: TimeInterval?
    private var lastLoudAt: TimeInterval?

    public init() {}

    /// One level reading `elapsed` seconds into the recording.
    public mutating func add(level: Double, elapsed: TimeInterval) -> Verdict {
        if level >= Self.speechLevel {
            if spokeAt == nil { spokeAt = elapsed }
            lastLoudAt = elapsed
        }
        if elapsed >= ErrandCapture.maxSeconds { return .stop(heardSpeech: spokeAt != nil) }
        if let lastLoudAt { return elapsed - lastLoudAt >= Self.quietFor ? .stop(heardSpeech: true) : .keepGoing }
        return elapsed >= Self.waitForSpeech ? .stop(heardSpeech: false) : .keepGoing
    }
}
