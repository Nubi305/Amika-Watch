import Foundation

// Always Listening (decision D-007, docs/ALWAYS_LISTENING.md): an opt-in wake phrase ("Hey Amika") the user can
// leave on. watchOS has no Speech framework, so the Watch only decides "someone is speaking" (EnergyVAD) and sends a
// short snippet (0.5 s pre-roll + up to 2 s of speech) to the iPhone, which runs on-device speech recognition and
// WakePhraseMatcher on the text. Everything here is plain logic, tested on Linux; the apps wire it to the mic.
// Audio lives only in memory: nothing in this file writes to disk or logs content.

// MARK: - settings values

/// Which device listens for the wake phrase.
public enum ListeningDevice: String, Codable, Sendable, CaseIterable {
    case watch, phone, both

    public var title: String {
        switch self {
        case .watch: "Watch"
        case .phone: "iPhone"
        case .both: "Watch and iPhone"
        }
    }

    public var usesWatch: Bool { self != .phone }
    public var usesPhone: Bool { self != .watch }
}

/// Default values for the Always Listening settings, so settings saved before they existed still decode
/// (a missing key keeps its default instead of resetting every other setting).
public protocol ListeningSettingDefault {
    associatedtype Value: Codable & Sendable & Equatable
    static var value: Value { get }
}

public enum ListeningOffByDefault: ListeningSettingDefault { public static let value = false }
public enum ListeningDefaultPhrase: ListeningSettingDefault { public static let value = WakePhraseMatcher.defaultPhrase }
public enum ListeningDefaultBatteryFloor: ListeningSettingDefault { public static let value = 20 }
public enum ListeningDefaultDevice: ListeningSettingDefault { public static let value = ListeningDevice.watch }

@propertyWrapper
public struct ListeningSetting<D: ListeningSettingDefault>: Codable, Sendable, Equatable {
    public var wrappedValue: D.Value

    public init(wrappedValue: D.Value = D.value) {
        self.wrappedValue = wrappedValue
    }

    public init(from decoder: Decoder) throws {
        wrappedValue = (try? decoder.singleValueContainer().decode(D.Value.self)) ?? D.value
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(wrappedValue)
    }
}

extension KeyedDecodingContainer {
    public func decode<D>(_ type: ListeningSetting<D>.Type, forKey key: Key) throws -> ListeningSetting<D> {
        (try? decodeIfPresent(type, forKey: key)) ?? ListeningSetting<D>()
    }
}

// MARK: - wake phrase

/// Decides whether a recognizer transcript contains the wake phrase. Case and punctuation do not matter, and the
/// spellings recognizers produce for an unusual name are accepted ("hey a mika", "hey amica", "Amika,"), while
/// near words are not ("America", "a Mike", "Monica"). The name counts when it follows the greeting, or when the
/// utterance starts with it ("Amika, what time is it?"): a name in the middle of a sentence is not a wake.
public struct WakePhraseMatcher: Sendable, Equatable {
    public static let defaultPhrase = "Hey Amika"
    /// Greetings recognizers may write for the spoken "hey".
    static let greetingAliases: Set<String> = ["hey", "hay", "hei", "heh", "hi", "hej", "ey", "eh", "okay", "ok", "hello", "yo"]

    public let phrase: String
    let greeting: String?
    let name: String
    let nameTokenCount: Int

    public init(phrase: String) {
        let clean = Self.sanitizedPhrase(phrase)
        self.phrase = clean
        var tokens = Self.tokens(clean)
        if tokens.count > 1, Self.greetingAliases.contains(tokens[0]) {
            greeting = tokens.removeFirst()
        } else {
            greeting = nil
        }
        name = Self.canonical(tokens.joined())
        nameTokenCount = tokens.count
    }

    /// The phrase as stored: trimmed, at most 40 characters, at least 3 letters; anything else is the default.
    public static func sanitizedPhrase(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let letters = trimmed.unicodeScalars.filter { CharacterSet.letters.contains($0) }.count
        guard letters >= 3, trimmed.count <= 40 else { return defaultPhrase }
        return trimmed
    }

    /// Words a recognizer should favour (SFSpeechRecognitionRequest.contextualStrings).
    public var contextualStrings: [String] {
        let words = phrase.split(separator: " ").map(String.init)
        return Array(Set([phrase] + (words.count > 1 ? [words.dropFirst().joined(separator: " ")] : [])))
            .sorted()
    }

    public func matchesAny(_ transcripts: [String]) -> Bool {
        transcripts.contains(where: matches)
    }

    public func matches(_ transcript: String) -> Bool {
        guard !name.isEmpty else { return false }
        let words = Self.tokens(transcript)
        guard !words.isEmpty else { return false }
        // Try every window of up to nameTokenCount + 2 words (recognizers split names: "a mika", "ah mika"; not "ah mee ka").
        let maxWidth = nameTokenCount + 2
        for start in words.indices {
            for width in 1...maxWidth where start + width <= words.count {
                let window = words[start..<start + width].map { Self.vowelSounds[$0] ?? $0 }
                guard Self.canonical(window.joined()) == name else { continue }
                if start == 0 { return true }
                if Self.isGreeting(words[start - 1], phraseGreeting: greeting) { return true }
            }
        }
        return false
    }

    /// Recognizers write a lone "a" sound as "ah" or "uh" ("hey ah mika").
    static let vowelSounds = ["ah": "a", "uh": "a", "eh": "e"]

    static func isGreeting(_ word: String, phraseGreeting: String?) -> Bool {
        if let phraseGreeting, canonical(word) == canonical(phraseGreeting) { return true }
        return greetingAliases.contains(word)
    }

    /// Lowercased words with accents folded and punctuation removed. "Hey, Amika's!" -> ["hey", "amika", "s"].
    static func tokens(_ text: String) -> [String] {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
        var words: [String] = []
        var current = ""
        for scalar in folded.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                current.unicodeScalars.append(scalar)
            } else if !current.isEmpty {
                words.append(current)
                current = ""
            }
        }
        if !current.isEmpty { words.append(current) }
        return words
    }

    /// A sound-alike key: c/q/ck/k all become k, ph becomes f, doubled letters collapse. "Amica" == "amika",
    /// "Ammika" == "amika", while "America" ("amerika") and "Monica" ("monika") stay different.
    static func canonical(_ word: String) -> String {
        var s = word.lowercased()
        s = s.replacingOccurrences(of: "ck", with: "k")
        s = s.replacingOccurrences(of: "ph", with: "f")
        s = s.replacingOccurrences(of: "q", with: "k")
        s = s.replacingOccurrences(of: "c", with: "k")
        var out = ""
        for ch in s where ch.isLetter || ch.isNumber {
            if out.last != ch { out.append(ch) }
        }
        return out
    }
}

// MARK: - voice activity

/// One 16-bit mono frame in dBFS (0 = full scale). Silence is -120.
public enum AudioLevel {
    public static func dbfs(_ samples: [Int16]) -> Double {
        guard !samples.isEmpty else { return -120 }
        var sum = 0.0
        for s in samples {
            let v = Double(s) / 32_768
            sum += v * v
        }
        let rms = (sum / Double(samples.count)).squareRoot()
        return rms > 0 ? max(-120, 20 * log10(rms)) : -120
    }
}

public enum VADEvent: Sendable, Equatable {
    case speechStarted
    case speechEnded
}

/// An energy gate with hysteresis: speech starts after `startFrames` frames above the start level, and ends after
/// `hangFrames` frames below the (lower) stop level, so a word's quiet tail does not end it. The start level rises
/// with the room's noise floor (tracked slowly while nobody speaks), so a steady fan or traffic does not count.
public struct EnergyVAD: Sendable, Equatable {
    public struct Config: Sendable, Equatable {
        public var startDBFS: Double = -40
        public var stopDBFS: Double = -47
        /// How far above the noise floor speech must be.
        public var noiseMarginDB: Double = 10
        public var startFrames = 3  // 60 ms at 20 ms frames
        public var hangFrames = 15  // 300 ms
        /// "Speech" this long without a pause is a steady noise (a fan switched on, traffic): it becomes the floor.
        public var relearnFrames = 250  // 5 s

        public init() {}
    }

    public let config: Config
    public private(set) var isSpeech = false
    public private(set) var noiseFloorDBFS: Double = -60
    private var above = 0
    private var below = 0
    private var speechFrames = 0
    private var speechLevelSum = 0.0

    public init(config: Config = Config()) {
        self.config = config
    }

    public var startLevel: Double { max(config.startDBFS, noiseFloorDBFS + config.noiseMarginDB) }
    public var stopLevel: Double { max(config.stopDBFS, noiseFloorDBFS + config.noiseMarginDB - 7) }

    public mutating func process(frame: [Int16]) -> VADEvent? {
        process(level: AudioLevel.dbfs(frame))
    }

    public mutating func process(level: Double) -> VADEvent? {
        if isSpeech {
            speechFrames += 1
            speechLevelSum += level
            if speechFrames >= config.relearnFrames {
                noiseFloorDBFS = speechLevelSum / Double(speechFrames)
                reset()
                return .speechEnded
            }
            if level < stopLevel {
                below += 1
                if below >= config.hangFrames {
                    isSpeech = false
                    below = 0
                    above = 0
                    return .speechEnded
                }
            } else {
                below = 0
            }
            return nil
        }
        if level >= startLevel {
            above += 1
            if above >= config.startFrames {
                isSpeech = true
                above = 0
                below = 0
                speechFrames = 0
                speechLevelSum = 0
                return .speechStarted
            }
        } else {
            above = 0
            // Track the floor: fall fast to quieter levels, rise slowly to louder ones (1% a frame).
            noiseFloorDBFS = level < noiseFloorDBFS ? level : noiseFloorDBFS + 0.01 * (level - noiseFloorDBFS)
        }
        return nil
    }

    public mutating func reset() {
        isSpeech = false
        above = 0
        below = 0
        speechFrames = 0
        speechLevelSum = 0
    }
}

/// The last `capacity` samples, oldest first: the half second before speech was detected, so the snippet keeps
/// the start of "Hey".
public struct PreRollBuffer: Sendable, Equatable {
    public let capacity: Int
    private var storage: [Int16]
    private var head = 0
    public private(set) var count = 0

    public init(capacity: Int) {
        self.capacity = max(0, capacity)
        storage = Array(repeating: 0, count: max(0, capacity))
    }

    public mutating func append(_ samples: [Int16]) {
        guard capacity > 0 else { return }
        for s in samples.suffix(capacity) {
            storage[head] = s
            head = (head + 1) % capacity
            count = min(count + 1, capacity)
        }
    }

    public func contents() -> [Int16] {
        guard count > 0 else { return [] }
        let start = (head - count + capacity) % capacity
        return (0..<count).map { storage[(start + $0) % capacity] }
    }

    /// Zeroes the samples too: audio does not linger in memory after use.
    public mutating func clear() {
        for i in storage.indices { storage[i] = 0 }
        head = 0
        count = 0
    }
}

/// Turns a stream of mic samples into wake snippets: pre-roll + speech, cut at the end of speech or at
/// `maxSpeechSeconds`. Shorter blips than `minSpeechSeconds` (a cough, a tap) are dropped. After a cut at the cap
/// it waits for the speaker to stop before it can make another snippet, so a long monologue makes one snippet.
public struct WakeSnippetCollector: Sendable {
    public struct Config: Sendable, Equatable {
        public var sampleRate = 16_000
        public var frameSeconds = 0.02
        public var preRollSeconds = 0.5
        public var maxSpeechSeconds = 2.0
        public var minSpeechSeconds = 0.25
        public var vad = EnergyVAD.Config()

        public init() {}

        public var frameSize: Int { max(1, Int(Double(sampleRate) * frameSeconds)) }
    }

    public let config: Config
    public private(set) var vad: EnergyVAD
    private var preRoll: PreRollBuffer
    private var leftover: [Int16] = []
    private var snippet: [Int16] = []
    private var speechSamples = 0
    private var collectedSamples = 0
    private var collecting = false
    private var waitingForSilence = false

    public init(config: Config = Config()) {
        self.config = config
        vad = EnergyVAD(config: config.vad)
        preRoll = PreRollBuffer(capacity: Int(Double(config.sampleRate) * config.preRollSeconds))
    }

    public var isCollecting: Bool { collecting }

    /// Feeds any number of samples; returns the snippets completed by them (usually none).
    public mutating func feed(_ samples: [Int16]) -> [[Int16]] {
        var out: [[Int16]] = []
        leftover.append(contentsOf: samples)
        let size = config.frameSize
        var offset = 0
        while leftover.count - offset >= size {
            let frame = Array(leftover[offset..<offset + size])
            offset += size
            if let done = process(frame) { out.append(done) }
        }
        leftover.removeFirst(offset)
        return out
    }

    private mutating func process(_ frame: [Int16]) -> [Int16]? {
        let level = AudioLevel.dbfs(frame)
        let event = vad.process(level: level)
        if waitingForSilence {
            if event == .speechEnded { waitingForSilence = false }
            preRoll.append(frame)
            return nil
        }
        switch event {
        case .speechStarted:
            collecting = true
            // The VAD needs a few frames to decide: those frames are already in the pre-roll.
            snippet = preRoll.contents()
            snippet.append(contentsOf: frame)
            speechSamples = frame.count * config.vad.startFrames
            collectedSamples = speechSamples
            preRoll.clear()
            return capIfLong()
        case .speechEnded:
            guard collecting else { return nil }
            snippet.append(contentsOf: frame)
            return finish(cutAtCap: false)
        case nil:
            if collecting {
                snippet.append(contentsOf: frame)
                collectedSamples += frame.count  // the cap counts everything, pauses too
                if level >= vad.stopLevel { speechSamples += frame.count }  // the blip check counts only loud frames
                return capIfLong()
            }
            preRoll.append(frame)
            return nil
        }
    }

    private mutating func capIfLong() -> [Int16]? {
        collectedSamples >= Int(Double(config.sampleRate) * config.maxSpeechSeconds) ? finish(cutAtCap: true) : nil
    }

    private mutating func finish(cutAtCap: Bool) -> [Int16]? {
        let done = snippet
        let speech = speechSamples
        snippet = []
        speechSamples = 0
        collectedSamples = 0
        collecting = false
        waitingForSilence = cutAtCap
        return speech >= Int(Double(config.sampleRate) * config.minSpeechSeconds) ? done : nil
    }

    /// Drops everything held (on stop or pause), zeroing it.
    public mutating func reset() {
        for i in snippet.indices { snippet[i] = 0 }
        snippet = []
        leftover = []
        speechSamples = 0
        collecting = false
        waitingForSilence = false
        preRoll.clear()
        vad.reset()
    }
}

public enum PCM16 {
    /// Little-endian 16-bit PCM bytes.
    public static func data(_ samples: [Int16]) -> Data {
        var data = Data(capacity: samples.count * 2)
        for s in samples {
            let le = UInt16(bitPattern: s).littleEndian
            data.append(UInt8(le & 0xFF))
            data.append(UInt8(le >> 8))
        }
        return data
    }

    public static func samples(_ data: Data) -> [Int16] {
        let bytes = [UInt8](data)
        return stride(from: 0, to: bytes.count - 1, by: 2).map { Int16(bitPattern: UInt16(bytes[$0]) | UInt16(bytes[$0 + 1]) << 8) }
    }
}

// MARK: - rate limit

/// At most `maxPerMinute` snippets in any 60 s window (default 20). 0 means none at all.
public struct SnippetRateLimiter: Sendable, Equatable {
    public let maxPerMinute: Int
    private var sent: [TimeInterval] = []

    public init(maxPerMinute: Int = 20) {
        self.maxPerMinute = max(0, maxPerMinute)
    }

    /// Records and allows a snippet now, or refuses it.
    public mutating func allow(at now: TimeInterval) -> Bool {
        sent.removeAll { now - $0 >= 60 }
        guard sent.count < maxPerMinute else { return false }
        sent.append(now)
        return true
    }

    public func recentCount(at now: TimeInterval) -> Int { sent.filter { now - $0 < 60 }.count }
}

// MARK: - policy and state machine

public enum ListeningPauseReason: String, Sendable, Equatable, CaseIterable {
    /// A call, Siri or other audio took the mic. watchOS cannot restart recording by itself: the user taps.
    case interrupted
    case lowBattery = "low_battery"
    case lowPowerMode = "low_power_mode"
    case micDenied = "mic_denied"
    case speechDenied = "speech_denied"
    /// The mic could not start (or restart from the background after a turn).
    case captureFailed = "capture_failed"

    public var text: String {
        switch self {
        case .interrupted: "Paused - tap to resume"
        case .lowBattery: "Paused - battery low"
        case .lowPowerMode: "Paused - Low Power Mode"
        case .micDenied: "Paused - microphone not allowed"
        case .speechDenied: "Paused - speech recognition not allowed"
        case .captureFailed: "Paused - tap to resume"
        }
    }
}

public enum ListeningState: Sendable, Equatable {
    case off
    /// The switch is on but the one-time consent screen has not been accepted.
    case needsConsent
    /// Allowed and on; waiting for the user's tap in the foreground (watchOS requires it to start recording).
    case armed
    case listening
    /// A snippet is with the iPhone's recognizer.
    case verifying(since: TimeInterval)
    /// The wake phrase was heard: a Talk turn is running; the mic belongs to it.
    case triggered(at: TimeInterval)
    case paused(ListeningPauseReason)

    public var key: String {
        switch self {
        case .off: "off"
        case .needsConsent: "needs_consent"
        case .armed: "armed"
        case .listening: "listening"
        case .verifying: "verifying"
        case .triggered: "triggered"
        case .paused: "paused"
        }
    }

    /// When the other device needs a new `listening_status`: not for each snippet's listening -> verifying ->
    /// listening (review N11: two radio messages per snippet), but for a new pause reason.
    public var statusKey: String {
        switch self {
        case .verifying: "listening"
        case .paused(let reason): "paused.\(reason.rawValue)"
        default: key
        }
    }

    /// True while the mic is open for the wake phrase (the pet's listening-for-wake look, the indicator).
    public var isCapturing: Bool {
        switch self {
        case .listening, .verifying: true
        default: false
        }
    }

    /// What the status line says. Never claims listening when the mic is not open.
    public func statusText(phrase: String, verifierReachable: Bool = true) -> String {
        switch self {
        case .off: "Always Listening is off"
        case .needsConsent: "Always Listening needs your OK"
        case .armed: "Tap Start listening"
        case .listening, .verifying:
            verifierReachable ? "Listening for \"\(phrase)\"" : "Can't check \"\(phrase)\" - iPhone not connected"
        case .triggered: "Heard you"
        case .paused(let reason): reason.text
        }
    }
}

public enum ListeningEvent: Sendable, Equatable {
    /// The synced switch and the consent flag (the Watch gets the switch only after consent, so it passes true).
    case configure(enabled: Bool, consented: Bool)
    case startTapped
    case captureStarted
    case captureFailed(micDenied: Bool)
    /// A snippet is ready; `verifierReachable` = the iPhone (or the on-device recognizer) can check it now.
    case snippetReady(verifierReachable: Bool)
    case verified(matched: Bool)
    /// The other device heard the phrase (the iPhone engine telling the Watch to answer).
    case remoteWake
    /// The iPhone answered that it cannot check (speech permission revoked, no on-device recognition).
    case verifierUnavailable
    case interruptionBegan
    /// The user started a Talk turn by hand: the mic is the turn's until it ends, then listening resumes.
    case talkStartedElsewhere
    case turnFinished
    case conditions(batteryPercent: Int?, lowPowerMode: Bool)
    case stopTapped
    case tick
    /// Her own voice plays from this device (the hourly line, a reply) or is about to, until `until` (seconds since
    /// 1970; a guess when the length is unknown). The line can hold anyone's words (an email subject), so nothing
    /// heard meanwhile may wake her (D-56). `source`: which player; two can overlap (her clip and a reply).
    case ownVoice(until: TimeInterval, source: OwnVoiceSource = .hourLine)
    /// That player stopped now: wake detection comes back after `ownVoiceTail`, unless another source still plays.
    case ownVoiceEnded(source: OwnVoiceSource = .hourLine)
}

/// Who plays her voice on this device. Each reports its own start and end; one ending never cuts another's window.
public enum OwnVoiceSource: String, Sendable, Equatable, Hashable, CaseIterable {
    /// Companion Mode / the smart alarm at :00 (HourVoice).
    case hourLine
    /// Her clip played by the app or by the hourly notification (HourlyVoiceClips, OwnVoiceWindow).
    case hourlyClip
    /// The system voice reading the hourly line (HourlyScheduler).
    case systemVoice
    /// A Talk or Look reply said on this device.
    case reply
}

public enum ListeningAction: Sendable, Equatable {
    case startCapture
    case stopCapture
    case sendSnippet
    /// Start a Talk turn. `quiet`: quiet hours, so her reply is text + haptic only.
    case startTurn(quiet: Bool)
    case notifyResume(ListeningPauseReason)
}

public enum ListeningSkip: String, Sendable, Equatable {
    case rateLimited = "rate_limited"
    case unreachable
    case busy
    /// Her own voice was playing: the snippet is her, not the user.
    case ownVoice = "own_voice"
}

/// Counters for the Debug row and the measurement plan. Counts only: never audio or words.
public struct ListeningCounters: Codable, Sendable, Equatable {
    public var snippetsSent = 0
    public var snippetsChecked = 0
    public var skippedUnreachable = 0
    public var skippedRateLimited = 0
    public var wakes = 0
    public var falseWakesReported = 0
    public var pauses = 0

    public init() {}

    public static func + (a: ListeningCounters, b: ListeningCounters) -> ListeningCounters {
        var c = ListeningCounters()
        c.snippetsSent = a.snippetsSent + b.snippetsSent
        c.snippetsChecked = a.snippetsChecked + b.snippetsChecked
        c.skippedUnreachable = a.skippedUnreachable + b.skippedUnreachable
        c.skippedRateLimited = a.skippedRateLimited + b.skippedRateLimited
        c.wakes = a.wakes + b.wakes
        c.falseWakesReported = a.falseWakesReported + b.falseWakesReported
        c.pauses = a.pauses + b.pauses
        return c
    }
}

/// The rules (D-007): off until the user turns it on and consents; starts only from a tap; pauses below the battery
/// floor (0 = never) and in Low Power Mode; keeps listening in quiet hours but her answer is text + haptic only;
/// ignores wakes for `cooldown` seconds after a trigger; gives up on a check after `verifyTimeout`.
public struct AlwaysListeningPolicy: Sendable, Equatable {
    public var batteryFloor: Int
    public var cooldown: TimeInterval = 2
    public var verifyTimeout: TimeInterval = 4
    public var maxSnippetsPerMinute = 20
    /// Wake detection stays off this long after her own voice ends: the room's echo, the snippet still being cut,
    /// and the other device's check of what it heard from this speaker.
    public var ownVoiceTail: TimeInterval = 3
    /// The longest her own voice is believed to play when no end was reported (a lost "ended" must not leave her deaf).
    public var ownVoiceMax: TimeInterval = 60

    public init(batteryFloor: Int = 20) {
        self.batteryFloor = min(max(batteryFloor, 0), 100)
    }

    public init(settings: AmikaSettings) {
        self.init(batteryFloor: settings.listeningBatteryFloor)
    }

    /// Why listening may not run under these conditions, or nil. Unknown battery (nil, simulators) never pauses.
    public func blockReason(batteryPercent: Int?, lowPowerMode: Bool) -> ListeningPauseReason? {
        if lowPowerMode { return .lowPowerMode }
        if batteryFloor > 0, let batteryPercent, batteryPercent >= 0, batteryPercent < batteryFloor { return .lowBattery }
        return nil
    }
}

public struct ListeningMachine: Sendable {
    public private(set) var state: ListeningState = .off
    public private(set) var counters = ListeningCounters()
    public private(set) var lastSkip: ListeningSkip?
    public var policy: AlwaysListeningPolicy
    /// Quiet hours right now (set by the app each tick).
    public var quietHours = false
    /// Always Listening is on (whichever device listens): a wake the iPhone heard starts a turn here. Set by the app.
    public var answersRemoteWakes = false
    private var limiter: SnippetRateLimiter
    private var cooldownUntil: TimeInterval = 0
    /// Her own voice plays until then (plus the tail): no snippet, check result or remote wake starts a turn.
    public private(set) var deafUntil: TimeInterval = 0
    /// When each source that is playing now should be over (capped at `ownVoiceMax` from its report).
    private var ownVoices: [OwnVoiceSource: TimeInterval] = [:]
    private var batteryPercent: Int?
    private var lowPowerMode = false
    private var enabled = false
    private var consented = false
    /// What to go back to after a turn: listen again only if the mic was open before it (never without a tap).
    private var resumeAfterTurn = false
    private var stateBeforeTurn: ListeningState = .off
    /// The mic is open (startCapture sent and not stopped).
    public private(set) var captureOpen = false

    public init(policy: AlwaysListeningPolicy = AlwaysListeningPolicy(), counters: ListeningCounters = ListeningCounters()) {
        self.policy = policy
        self.counters = counters
        limiter = SnippetRateLimiter(maxPerMinute: policy.maxSnippetsPerMinute)
    }

    public mutating func reportFalseWake() { counters.falseWakesReported += 1 }

    /// True while her own voice plays (and for the tail after it): the capture drops what the mic hears.
    public func isDeaf(at now: TimeInterval) -> Bool { now < deafUntil }

    public mutating func handle(_ event: ListeningEvent, now: TimeInterval) -> [ListeningAction] {
        switch event {
        case .configure(let on, let ok):
            enabled = on
            consented = ok
            if isTriggered, !on || !ok { return [] }  // the turn runs to its end; turnFinished then settles the state
            if !on { return go(.off) }
            if !ok { return go(.needsConsent) }
            if state == .off || state == .needsConsent { return go(.armed) }
            return []

        case .startTapped:
            guard enabled, consented else { return [] }
            switch state {
            case .armed, .paused:
                if let reason = policy.blockReason(batteryPercent: batteryPercent, lowPowerMode: lowPowerMode) {
                    return go(.paused(reason))
                }
                state = .armed
                captureOpen = true
                return [.startCapture]
            default:
                return []
            }

        case .captureStarted:
            guard captureOpen else { return [.stopCapture] }
            if state == .armed || isTriggered { state = .listening }
            return []

        case .captureFailed(let micDenied):
            captureOpen = false
            counters.pauses += 1
            state = .paused(micDenied ? .micDenied : .captureFailed)
            return micDenied ? [] : [.notifyResume(.captureFailed)]

        case .ownVoice(let until, let source):
            let end = min(until, now + policy.ownVoiceMax)
            ownVoices[source] = end
            deafUntil = max(deafUntil, end + policy.ownVoiceTail)
            return []

        case .ownVoiceEnded(let source):
            // Only this source is over: another that still plays keeps her deaf to its own end.
            guard ownVoices.removeValue(forKey: source) != nil else { return [] }
            ownVoices = ownVoices.filter { $0.value > now }
            deafUntil = max(now, ownVoices.values.max() ?? now) + policy.ownVoiceTail
            return []

        case .snippetReady(let reachable):
            guard now >= deafUntil else { lastSkip = .ownVoice; return [] }
            guard state == .listening, now >= cooldownUntil else { lastSkip = .busy; return [] }
            guard reachable else {
                counters.skippedUnreachable += 1
                lastSkip = .unreachable
                return []
            }
            guard limiter.allow(at: now) else {
                counters.skippedRateLimited += 1
                lastSkip = .rateLimited
                return []
            }
            lastSkip = nil
            counters.snippetsSent += 1
            state = .verifying(since: now)
            return [.sendSnippet]

        case .verified(let matched):
            guard case .verifying = state else { return [] }
            counters.snippetsChecked += 1
            guard matched, now >= cooldownUntil, now >= deafUntil else {
                state = .listening
                return []
            }
            return trigger(now: now)

        case .remoteWake:
            // With Listen on = iPhone the Watch's own listening is off, but the iPhone's wake still starts the turn here.
            // Not while her own voice plays: the other device's mic hears this speaker too.
            guard (enabled && consented) || answersRemoteWakes, now >= cooldownUntil, now >= deafUntil else { return [] }
            switch state {
            case .listening, .verifying, .armed, .paused, .off:
                return trigger(now: now)
            default:
                return []
            }

        case .interruptionBegan:
            guard captureOpen || state.isCapturing else { return [] }
            counters.pauses += 1
            return go(.paused(.interrupted)) + [.notifyResume(.interrupted)]

        case .talkStartedElsewhere:
            guard captureOpen || state.isCapturing else { return [] }
            captureOpen = false
            resumeAfterTurn = true
            stateBeforeTurn = .listening
            state = .triggered(at: now)
            return [.stopCapture]

        case .turnFinished:
            guard isTriggered else { return [] }
            cooldownUntil = max(cooldownUntil, now + policy.cooldown)
            guard enabled else { return go(.off) }
            guard consented else { return go(.needsConsent) }
            guard resumeAfterTurn else {
                // A wake the iPhone heard while this mic was closed: back to where it was; only a tap opens the mic.
                if case .paused = stateBeforeTurn { return go(stateBeforeTurn) }
                return go(.armed)
            }
            if let reason = policy.blockReason(batteryPercent: batteryPercent, lowPowerMode: lowPowerMode) {
                return go(.paused(reason))
            }
            captureOpen = true
            return [.startCapture]  // state becomes .listening on captureStarted, or paused on captureFailed

        case .conditions(let battery, let lowPower):
            batteryPercent = battery
            lowPowerMode = lowPower
            let reason = policy.blockReason(batteryPercent: battery, lowPowerMode: lowPower)
            switch state {
            case .listening, .verifying, .armed:
                guard let reason else { return [] }
                let wasCapturing = captureOpen
                counters.pauses += wasCapturing ? 1 : 0
                return go(.paused(reason)) + (wasCapturing ? [.notifyResume(reason)] : [])
            case .paused(let current) where current == .lowBattery || current == .lowPowerMode:
                if let reason { state = .paused(reason); return [] }
                state = .armed  // conditions are fine again; the mic still needs the user's tap
                return []
            default:
                return []
            }

        case .stopTapped:
            guard enabled, consented else { return go(.off) }
            return go(.armed)

        case .verifierUnavailable:
            guard captureOpen || state.isCapturing else { return [] }
            counters.pauses += 1
            return go(.paused(.speechDenied)) + [.notifyResume(.speechDenied)]

        case .tick:
            if case .verifying(let since) = state, now - since >= policy.verifyTimeout {
                state = .listening  // the iPhone never answered: drop the snippet, keep listening
            }
            return []
        }
    }

    private var isTriggered: Bool {
        if case .triggered = state { return true }
        return false
    }

    private mutating func trigger(now: TimeInterval) -> [ListeningAction] {
        counters.wakes += 1
        cooldownUntil = now + policy.cooldown
        resumeAfterTurn = captureOpen || state.isCapturing
        stateBeforeTurn = state
        let wasOpen = captureOpen
        captureOpen = false
        state = .triggered(at: now)
        // No haptic here: the Talk turn's own start plays it (TalkModes' wake input), so it is felt once.
        return (wasOpen ? [.stopCapture] : []) + [.startTurn(quiet: quietHours)]
    }

    private mutating func go(_ next: ListeningState) -> [ListeningAction] {
        let wasOpen = captureOpen
        captureOpen = false
        state = next
        return wasOpen ? [.stopCapture] : []
    }
}

// MARK: - Watch <-> iPhone messages (WCMessage.listening)

/// One piece of a wake snippet (16 kHz 16-bit mono PCM, in 9,600-byte chunks like Talk audio). In memory only.
public struct WakeSnippetChunk: Sendable, Equatable {
    public static let sampleRate = 16_000
    public var id: String
    public var audioData: Data
    public var chunkIndex: Int
    public var totalChunks: Int
    public var timestamp: TimeInterval

    public init(id: String, audioData: Data, chunkIndex: Int, totalChunks: Int, timestamp: TimeInterval) {
        self.id = id
        self.audioData = audioData
        self.chunkIndex = chunkIndex
        self.totalChunks = totalChunks
        self.timestamp = timestamp
    }

    public var isFinal: Bool { chunkIndex == totalChunks - 1 }

    /// A whole snippet as messages, each under the sendMessage limit.
    public static func split(id: String, pcm: Data, timestamp: TimeInterval) -> [WakeSnippetChunk] {
        let parts = AudioChunker.split(pcm)
        return parts.enumerated().map {
            WakeSnippetChunk(id: id, audioData: $0.element, chunkIndex: $0.offset, totalChunks: parts.count, timestamp: timestamp)
        }
    }
}

/// The iPhone's answer for one snippet: matched or not. Never the transcript.
public struct WakeResult: Sendable, Equatable {
    /// `error` values that mean the iPhone cannot check at all (not just "no match"): the Watch pauses and says so.
    public static let verifierUnavailableErrors: Set<String> = ["speech_not_authorized", "on_device_unavailable"]
    public var id: String
    public var matched: Bool
    /// "watch_snippet" (answer to a snippet) or "phone" (the iPhone's own engine heard it: start a turn).
    public var origin: String
    public var error: String
    public var timestamp: TimeInterval

    public init(id: String, matched: Bool, origin: String = "watch_snippet", error: String = "", timestamp: TimeInterval) {
        self.id = id
        self.matched = matched
        self.origin = origin
        self.error = error
        self.timestamp = timestamp
    }
}

/// What one device's engine is doing, for the other's status line and Debug row.
public struct ListeningStatus: Sendable, Equatable {
    public var id: String
    public var device: String
    public var state: String
    public var reason: String
    public var counters: ListeningCounters
    public var timestamp: TimeInterval

    public init(id: String, device: String, state: String, reason: String = "", counters: ListeningCounters, timestamp: TimeInterval) {
        self.id = id
        self.device = device
        self.state = state
        self.reason = reason
        self.counters = counters
        self.timestamp = timestamp
    }

    public init(id: String, device: String, state: ListeningState, counters: ListeningCounters, timestamp: TimeInterval) {
        var reason = ""
        if case .paused(let r) = state { reason = r.rawValue }
        self.init(id: id, device: device, state: state.key, reason: reason, counters: counters, timestamp: timestamp)
    }

    /// The other device's line, e.g. "Watch: listening".
    public var line: String {
        let who = device == "phone" ? "iPhone" : "Watch"
        switch state {
        case "listening", "verifying": return "\(who): listening for the wake phrase"
        case "triggered": return "\(who): heard you"
        case "armed": return "\(who): tap Start listening on the \(who)"
        case "paused": return "\(who): " + (ListeningPauseReason(rawValue: reason)?.text ?? "Paused")
        case "needs_consent": return "\(who): needs your OK"
        default: return "\(who): off"
        }
    }
}

public enum ListeningMessage: Sendable, Equatable {
    case wakeSnippet(WakeSnippetChunk)
    case wakeResult(WakeResult)
    case listeningStatus(ListeningStatus)

    public static let types: Set<String> = ["wake_snippet", "wake_result", "listening_status"]

    public var type: String {
        switch self {
        case .wakeSnippet: "wake_snippet"
        case .wakeResult: "wake_result"
        case .listeningStatus: "listening_status"
        }
    }

    func fields() -> [String: Any] {
        switch self {
        case .wakeSnippet(let m):
            ["id": m.id, "audio_format": "pcm16_16k_mono", "audio_data": m.audioData, "chunk_index": m.chunkIndex,
             "total_chunks": m.totalChunks, "timestamp": m.timestamp]
        case .wakeResult(let m):
            ["id": m.id, "matched": m.matched, "origin": m.origin, "error": m.error, "timestamp": m.timestamp]
        case .listeningStatus(let m):
            ["id": m.id, "device": m.device, "state": m.state, "reason": m.reason, "timestamp": m.timestamp,
             "snippets_sent": m.counters.snippetsSent, "snippets_checked": m.counters.snippetsChecked,
             "skipped_unreachable": m.counters.skippedUnreachable, "skipped_rate_limited": m.counters.skippedRateLimited,
             "wakes": m.counters.wakes, "false_wakes_reported": m.counters.falseWakesReported, "pauses": m.counters.pauses]
        }
    }

    init?(type: String, dictionary d: [String: Any]) {
        let r = Reader(d)
        let id = r.string("id") ?? ""
        let ts = r.double("timestamp") ?? 0
        switch type {
        case "wake_snippet":
            guard let audio = d["audio_data"] as? Data, let index = r.int("chunk_index"), let total = r.int("total_chunks"),
                  index >= 0, total > index, !id.isEmpty else { return nil }
            self = .wakeSnippet(WakeSnippetChunk(id: id, audioData: audio, chunkIndex: index, totalChunks: total, timestamp: ts))
        case "wake_result":
            guard let matched = r.bool("matched") else { return nil }
            self = .wakeResult(WakeResult(id: id, matched: matched, origin: r.string("origin") ?? "watch_snippet",
                                          error: r.string("error") ?? "", timestamp: ts))
        case "listening_status":
            var c = ListeningCounters()
            c.snippetsSent = r.int("snippets_sent") ?? 0
            c.snippetsChecked = r.int("snippets_checked") ?? 0
            c.skippedUnreachable = r.int("skipped_unreachable") ?? 0
            c.skippedRateLimited = r.int("skipped_rate_limited") ?? 0
            c.wakes = r.int("wakes") ?? 0
            c.falseWakesReported = r.int("false_wakes_reported") ?? 0
            c.pauses = r.int("pauses") ?? 0
            self = .listeningStatus(ListeningStatus(id: id, device: r.string("device") ?? "watch", state: r.string("state") ?? "off",
                                                    reason: r.string("reason") ?? "", counters: c, timestamp: ts))
        default:
            return nil
        }
    }
}

/// The iPhone side: collects a snippet's chunks; gives the PCM once all are here. A snippet that does not complete
/// within `timeout` is dropped (released, not reliably zeroed). At most `maxPending` snippets are held at once.
public struct WakeSnippetAssembler: Sendable {
    public var timeout: TimeInterval = 3
    public var maxPending = 3
    private var pending: [String: (started: TimeInterval, total: Int, parts: [Int: Data])] = [:]

    public init() {}

    public var pendingCount: Int { pending.count }

    public mutating func add(_ chunk: WakeSnippetChunk, now: TimeInterval) -> Data? {
        expire(now: now)
        // A count or index the Watch cannot have sent (crash-audit item 18): `0..<total` trapped on a negative total.
        guard AudioChunker.validTotal(chunk.totalChunks) != nil, (0..<chunk.totalChunks).contains(chunk.chunkIndex) else { return nil }
        if pending[chunk.id] == nil {
            if pending.count >= maxPending, let oldest = pending.min(by: { $0.value.started < $1.value.started })?.key {
                pending[oldest] = nil
            }
            pending[chunk.id] = (now, chunk.totalChunks, [:])
        }
        pending[chunk.id]?.parts[chunk.chunkIndex] = chunk.audioData
        guard let entry = pending[chunk.id], entry.parts.count >= entry.total else { return nil }
        pending[chunk.id] = nil
        return (0..<entry.total).reduce(into: Data()) { $0.append(entry.parts[$1] ?? Data()) }
    }

    public mutating func expire(now: TimeInterval) {
        pending = pending.filter { now - $0.value.started < timeout }
    }
}

// MARK: - the request after a wake (iPhone answering by itself)

/// Records what the user says after the wake phrase when the iPhone answers by itself (no Watch reachable):
/// ends 1.5 s after speech stops, at `maxSeconds`, or with nothing when nobody speaks within `noSpeechSeconds`.
/// It never ends before speech: the microphone's first moments and a click do not count as their first word.
public struct UtteranceRecorder: Sendable {
    public enum Outcome: Sendable, Equatable {
        case recording
        case done([Int16])
        case nothingHeard
    }

    public let sampleRate: Int
    /// The most that is kept and sent on: from half a second before their first word.
    public var maxSeconds: Double = 10
    /// Someone who says nothing: this long, then "I didn't catch that" (ship-fix, live hearing: was 5).
    public var noSpeechSeconds: Double = 8
    /// The microphone's first moments (its start, the tap on the glass) are never the start of speech.
    public var settleSeconds: Double = 0.3
    /// Sound shorter than this is a click, not a word: it does not start the turn, so the pause after it cannot
    /// end it. On a real iPhone a click at the tap ended listening 1.6 s later, before anyone could speak.
    public var shortestSpeechSeconds: Double = 0.2
    /// Kept from before the first word, so its start is whole.
    public var preRollSeconds: Double = 0.5
    private var vad: EnergyVAD
    private let hangFrames: Int
    private var samples: [Int16] = []
    private var leftover: [Int16] = []
    private var heard = false
    private var finished = false
    private var frames = 0
    private var startedAtFrame = 0
    private var keepFrom = 0

    public init(sampleRate: Int = AudioFormat.sampleRate) {  // the iPhone passes AudioFormat.uploadSampleRate (D-47)
        self.sampleRate = sampleRate
        var config = EnergyVAD.Config()
        config.hangFrames = 75  // 1.5 s of 20 ms frames, as the Watch Talk turn (spec 4.6)
        config.relearnFrames = .max  // a request is one long utterance: never mistake it for noise
        hangFrames = config.hangFrames
        vad = EnergyVAD(config: config)
    }

    public mutating func feed(_ input: [Int16]) -> Outcome {
        guard !finished else { return .recording }
        leftover.append(contentsOf: input)
        let size = max(1, sampleRate / 50)
        var offset = 0
        defer { leftover.removeFirst(min(offset, leftover.count)) }
        while leftover.count - offset >= size {
            let frame = Array(leftover[offset..<offset + size])
            offset += size
            samples.append(contentsOf: frame)
            frames += 1
            let seconds = Double(samples.count) / Double(sampleRate)
            // While the microphone settles the sound is kept but not judged.
            let event = seconds <= settleSeconds ? nil : vad.process(frame: frame)
            if event == .speechStarted {
                heard = true
                startedAtFrame = frames
                // The gate says so a few frames after the sound began: the pre-roll is counted from there.
                keepFrom = max(0, samples.count - vad.config.startFrames * size - Int(preRollSeconds * Double(sampleRate)))
            }
            if heard, event == .speechEnded {
                // The gate ends a sound 1.5 s after it stopped: what was sound is the rest.
                let sounded = Double(frames - startedAtFrame - hangFrames) * Double(size) / Double(sampleRate)
                if sounded >= shortestSpeechSeconds { return finish() }
                heard = false  // a click: still waiting for their first word
                keepFrom = 0
            }
            if heard, Double(samples.count - keepFrom) / Double(sampleRate) >= maxSeconds { return finish() }
            if !heard, seconds >= noSpeechSeconds {
                finished = true
                wipe()
                return .nothingHeard
            }
        }
        return .recording
    }

    private mutating func finish() -> Outcome {
        finished = true
        return .done(Array(samples[keepFrom...]))
    }

    public mutating func wipe() {
        for i in samples.indices { samples[i] = 0 }
        samples = []
        leftover = []
    }
}

// MARK: - her own voice (review of voice, B1)

/// When the iPhone's hourly notification plays her clip as its sound, the system plays it, not the app: the app only
/// knows the hour and the clip's length. The window in which the iPhone's wake detection must be deaf.
public enum OwnVoiceWindow {
    /// The notification can fire a little early or late.
    public static let lead: TimeInterval = 2
    public static let slack: TimeInterval = 5

    /// The time her clip for the current hour is over, if `now` is inside its window; nil otherwise.
    public static func hourlyClipEnd(now: TimeInterval, clips: [HourlyClipMeta]) -> TimeInterval? {
        clips.compactMap { clip -> TimeInterval? in
            let end = clip.hourStart + Double(clip.durationMs) / 1000 + slack
            return now >= clip.hourStart - lead && now < end ? end : nil
        }.max()
    }

    /// The iPhone's hourly notification plays her clip as its sound: only while the iPhone is the hourly's speaker
    /// and "Her voice on the iPhone" is on. A clip that merely exists (spare clips are made 12 h ahead) plays nowhere.
    public static func phonePlaysClip(speaker: HourlySpeaker, phoneVoice: Bool) -> Bool {
        speaker == .phone && phoneVoice
    }

    /// May a wake snippet the Watch sent be checked on the iPhone now? Not while the iPhone plays her clip for this
    /// hour: the Watch's mic can hear the iPhone's speaker. When the Watch plays her line itself its own engine is
    /// deaf and sends nothing, so with `phonePlaysClip` false every snippet is checked.
    public static func admitsWatchSnippet(now: TimeInterval, clips: [HourlyClipMeta], phonePlaysClip: Bool) -> Bool {
        !phonePlaysClip || hourlyClipEnd(now: now, clips: clips) == nil
    }
}
