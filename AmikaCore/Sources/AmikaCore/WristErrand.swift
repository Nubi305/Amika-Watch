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
    /// The longest a recording waits on the Watch for the iPhone (review-53 MUST 2): past it, it is deleted unsent and
    /// the Watch says so. A day: an errand older than that is stale, and their voice is not kept for good.
    public static let maxAge: TimeInterval = 24 * 60 * 60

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

    /// Every recording older than `maxAge` at `now` (by its own clock time), forgotten and returned so the Watch
    /// deletes its file. A recording dated ahead of `now` by more than `maxAge` (a clock set back) goes too.
    @discardableResult
    public mutating func expire(now: Date) -> [ErrandCapture] {
        let old = pending.filter { abs(now.timeIntervalSince($0.createdAt)) > Self.maxAge }
        pending.removeAll { abs(now.timeIntervalSince($0.createdAt)) > Self.maxAge }
        return old
    }

    /// Said once on the Watch when recordings were deleted unsent at `maxAge`.
    public static func expiredLine(_ count: Int) -> String {
        count == 1 ? "1 errand waited a day for your iPhone and was deleted"
                   : "\(count) errands waited a day for your iPhone and were deleted"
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

/// The iPhone's side (review-53 MUST 2): an errand runs once, and only an errand that ran is remembered. WatchConnectivity
/// may deliver a file again (after a relaunch, or when the Watch sent it again because no result came): one still
/// running is left to its run, one already settled is answered again with its result, so the Watch deletes its copy.
/// One that never ran (the app not ready) is not marked, and runs when it comes again. Settled results are kept
/// (Codable, saved by the app) for `ErrandOutbox.maxAge` past their time, at most `kept` of them, and wiped by Delete All.
public struct ErrandInbox: Codable, Sendable, Equatable {
    public static let kept = 64

    public enum Arrival: Sendable, Equatable {
        /// Never seen: run it.
        case new
        /// Running now: its result comes when it ends.
        case running
        /// Ran already: send this again.
        case settled(ErrandResultPush)
    }

    private var settled: [ErrandResultPush] = []
    private var running: Set<String> = []

    public init() {}

    private enum CodingKeys: String, CodingKey { case settled }  // a run in progress is never saved: after a relaunch it runs again

    /// What to do with errand `id`, arriving at `now`; `.new` marks it running.
    public mutating func arrive(_ id: String, now: TimeInterval) -> Arrival {
        settled.removeAll { abs(now - $0.timestamp) > ErrandOutbox.maxAge }
        if let push = settled.first(where: { $0.id == id }) { return .settled(push) }
        if running.contains(id) { return .running }
        running.insert(id)
        return .new
    }

    /// The errand ran and this is its result.
    public mutating func settle(_ push: ErrandResultPush) {
        running.remove(push.id)
        settled.removeAll { $0.id == push.id }
        settled.append(push)
        if settled.count > Self.kept { settled.removeFirst(settled.count - Self.kept) }
    }

    /// It could not run after all (nothing to answer with): forgotten, so it runs when it comes again.
    public mutating func abandon(_ id: String) { running.remove(id) }
}

/// What the iPhone sends back for one errand: where it stands, her one line, and the choices when she asked one.
public struct ErrandResultPush: Codable, Sendable, Equatable {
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
        // A crisis reply is never cut; nor is a question with choices (re-review SHOULD 3: "1.", "2." name what it lists).
        self.line = care?.showsCard == true ? line : choices.isEmpty ? ErrandRouting.oneLine(line) : ErrandRouting.flat(line)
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
public struct ErrandChoice: Codable, Sendable, Equatable, Hashable {
    public var label: String
    public var reply: String

    public init(label: String, reply: String) { (self.label, self.reply) = (label, reply) }
}

/// The choices in her question back, from what her hands are waiting for (review-53 MUST 4): never read from the words
/// of her line. "Which one should I cancel?": one numbered button per booking she listed (HandsAsked.among, in her
/// order), labelled by number only, each answering with its ordinal, which the hands read against those same ids. A
/// confirm or a read-back waiting for their yes (HandsAfter.confirm, .proposal): Yes and No. The same choices are the
/// quick-reply chips under her reply on the iPhone.
public enum ErrandChoices {
    /// The most buttons shown (her "Which one" lists at most HandsTimer.listed).
    public static let most = 5
    /// A choice is an answer to her question for as long as the hands wait for it (HandsAsked.lasts): later, the
    /// Watch drops it rather than send an answer to a question that has passed.
    public static let freshFor = HandsAsked.lasts
    /// Said on the Watch when a choice is tapped after `freshFor`.
    public static let stale = "That question has passed. Start a new errand."
    static let ordinals = ["first", "second", "third", "fourth", "fifth"]

    /// "1.", "2.", … for `count` listed bookings (two at least: one needs no choice), at most `most`.
    public static func which(count: Int) -> [ErrandChoice] {
        guard count >= 2 else { return [] }
        return (0..<min(count, most)).map { ErrandChoice(label: "\($0 + 1).", reply: "the \(ordinals[$0]) one") }
    }

    /// When the question was asked, for `freshFor` (re-review SHOULD 6): the push's own time (the iPhone's, when it
    /// sent the result), never later than its arrival; a push with no time counts from its arrival.
    public static func askedAt(pushed: TimeInterval, arrived: TimeInterval) -> TimeInterval {
        pushed > 0 ? min(pushed, arrived) : arrived
    }

    /// A tapped choice once sent as their answer (re-review SHOULD 7: the screen leaves "Thinking"; her answer comes
    /// as any typed turn's, in Talk).
    public static let sent = "Sent. Amika answers in Talk."
    /// A tapped choice that could not be sent (the iPhone is not reachable).
    public static let notSent = "Your iPhone isn't connected, so your answer wasn't sent."

    public static let yesNo = [ErrandChoice(label: "1. Yes", reply: "yes"), ErrandChoice(label: "2. No", reply: "no")]

    /// What the hands wait for now: `listed`, the ids she listed in "Which one should I cancel?" (nil when no such
    /// question waits); `confirming`, a yes or no waits.
    public static func waiting(listed: [String]?, confirming: Bool) -> [ErrandChoice] {
        if let listed, listed.count >= 2 { return which(count: listed.count) }
        return confirming ? yesNo : []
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
    /// `choices`: what the hands wait for after this turn (ErrandChoices.waiting), shown only when she asked.
    public static func result(id: String, heard: Bool, screen: TurnDoor.Screened?, turn: Turn?, card: CrisisCard?,
                              choices: [ErrandChoice] = [], now: TimeInterval) -> ErrandResultPush {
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
            case .asked?: return push(.needsYou, line, choices)
            case .refused?: return push(.failed, line)
            case .nothing?: return push(.needsYou, line, choices)
            }
        }
    }

    /// care-after M5: a flagged errand's whole result, sent as soon as the flag lands; nil for a turn not flagged.
    public static func atOnce(id: String, _ screened: TurnDoor.Screened, settings: AmikaSettings, now: TimeInterval) -> ErrandResultPush? {
        guard case .flagged(let care) = screened else { return nil }
        return result(id: id, heard: true, screen: screened, turn: nil, card: CrisisCard.forReply(care, settings: settings), now: now)
    }

    /// The screen an errand's wrist goes by (review-53 MUST 3): the first tell when it was flagged or clear; after an
    /// `unknown`, the late verdict when it came (a late flag puts the card on the wrist, a late clear lets her line).
    public static func screen(first: TurnDoor.Screened?, late: TurnDoor.Screened?) -> TurnDoor.Screened? {
        first == .unknown ? (late ?? first) : first
    }

    /// One line, whitespace made single spaces, never cut.
    public static func flat(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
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
