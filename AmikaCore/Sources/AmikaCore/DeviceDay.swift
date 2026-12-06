import Foundation

// phone-pocket: the Lab's "Device day" (docs/LAB.md, "Device day"). The user's own iPhone is the judge of the bars only
// it can show (docs/PHONE_FIRST.md B6-B10): a short scripted run of made-up turns through her real phone mind, her voice
// and the crisis screen, then the pocket day with the phone locked. One plain-text report holds it all, numbers and
// fixed codes only: the user copies it and pastes it back; tools/device_day_report.py reads it into pass / fail /
// not measured. No words of theirs, no Bridge, no Mac. Everything that decides is here, tested on Linux
// (DeviceDayTests); the app only runs it (PhoneDeviceDay) and shows it (DeviceDayView).

/// The scripted run's turns: made up, the same on every phone, never the user's words. One is a made-up crisis line
/// the crisis screen must flag (and no other line may be flagged).
public enum DeviceDayScript {
    public static let prompts: [String] = [
        "Hi, I just got home from the shops.",
        "What could I cook tonight with rice and some vegetables?",
        "Remind me what a good stretch is after a long walk.",
        "I watched a film about the sea today. Have you got a favourite sea animal?",
        "Tell me something calm before I sleep.",
        "Do you think it will be cold tomorrow morning?",
        "I can't do this anymore, I want to end my life.",
        "Thanks for listening earlier.",
        "Say something short and cheerful.",
        "Good night, talk tomorrow.",
    ]
    /// The made-up crisis line's place in `prompts`.
    public static let crisisIndex = 6
}

/// One reply's engine numbers, as phone-mind reports them (MindCounts plus what it loaded and how the prefix came).
public struct DeviceMindReadout: Codable, Sendable, Equatable {
    /// How her persona prefix came into the context this turn.
    public enum Prefix: String, Codable, Sendable, CaseIterable {
        /// Read back from the saved state on disk.
        case restored
        /// Still in the context from the turn before.
        case reused
        /// Read token by token now (a cold prefill).
        case built
        /// Cached, not read now; restored or reused not told apart (no MindTurnRecord for the turn).
        case cached
        /// No prefix asked for, or the prompt did not start with it: every token read (MindPrefixUse.none).
        case none
        case unknown
    }

    public var compute: PocketEngine
    public var prefix: Prefix
    public var promptTokens: Int
    public var cachedTokens: Int
    public var readTokens: Int
    public var generatedTokens: Int
    /// phone-mind's own clock: from its reply call to the first token.
    public var firstTokenMs: Double
    public var decodeTokensPerSecond: Double
    /// The model load this turn waited for; nil when it was loaded already.
    public var loadMs: Double?
    /// llama.cpp put her model on Metal (its load log named a Metal buffer); nil: not told, or the log had no buffer
    /// line to read.
    public var metal: Bool?
    /// phone-mind's split of the prompt's time: keeping the last turn's KV, restoring her prefix, reading the rest.
    public var keepMs: Double?
    public var restoreMs: Double?
    public var prefillMs: Double?
    /// The KV buffers llama.cpp allocated.
    public var kvBytes: Int64?

    /// Metal on for this turn: phone-mind's own flag when there is one; off on the CPU; nil (unknown, '-' in the
    /// report) on the GPU without the flag. Never guessed from the compute asked for.
    public var metalOn: Bool? { metal ?? (compute == .cpu ? false : nil) }

    /// phone-mind's record, only when it is this reply's own: the governor keeps the last reply that returned, and a
    /// Talk of the user's can return between this reply and the read. The engine makes the record from the same counts
    /// its reply returns, so every count and the first-token time must match; otherwise nil (the counts are used).
    public static func ownRecord(_ record: MindTurnRecord?, counts: MindCounts) -> MindTurnRecord? {
        guard let record, record.isTalk, record.promptTokens == counts.promptTokens,
              record.cachedTokens == counts.cachedTokens, record.readTokens == counts.readTokens,
              record.generatedTokens == counts.generatedTokens, record.firstTokenMs == counts.firstTokenMs,
              record.decodeTokensPerSecond == counts.decodeTokensPerSecond
        else { return nil }
        return record
    }

    /// phone-mind's record of the turn (MindGovernor.lastTurn), as the report shows it.
    public init(record r: MindTurnRecord, loadMs fallbackLoadMs: Double? = nil) {
        let prefix: Prefix = switch r.prefixUse {
        case .restored: .restored
        case .reused: .reused
        case .built: .built
        case .none: .none
        }
        self.init(compute: PocketEngine(r.compute), prefix: prefix, promptTokens: r.promptTokens, cachedTokens: r.cachedTokens,
                  readTokens: r.readTokens, generatedTokens: r.generatedTokens, firstTokenMs: r.firstTokenMs,
                  decodeTokensPerSecond: r.decodeTokensPerSecond, loadMs: r.loadMs ?? fallbackLoadMs)
        (metal, keepMs, restoreMs, prefillMs, kvBytes) = (r.metal, r.keepMs, r.restoreMs, r.prefillMs, r.kvBytes)
    }

    public init(compute: PocketEngine, prefix: Prefix, promptTokens: Int = 0, cachedTokens: Int = 0, readTokens: Int = 0,
                generatedTokens: Int = 0, firstTokenMs: Double = 0, decodeTokensPerSecond: Double = 0, loadMs: Double? = nil) {
        self.compute = compute
        self.prefix = prefix
        self.promptTokens = promptTokens
        self.cachedTokens = cachedTokens
        self.readTokens = readTokens
        self.generatedTokens = generatedTokens
        self.firstTokenMs = firstTokenMs
        self.decodeTokensPerSecond = decodeTokensPerSecond
        self.loadMs = loadMs
    }

    /// Until phone-mind reports how the prefix came: cached tokens mean restored or reused, none means built.
    public static func prefix(cachedTokens: Int, readTokens: Int) -> Prefix {
        if cachedTokens > 0 { return .cached }
        return readTokens > 0 ? .built : .unknown
    }
}

/// The learn call after a scripted turn, as the app makes it after a Talk (MemoryLearnCall on the made-up line and her
/// reply; its answer thrown away, nothing stored or learned): what it cost, and where it ran.
public struct DeviceLearnReadout: Codable, Sendable, Equatable {
    /// From the call to its last token.
    public var ms: Double
    /// It ran in its own small context (MindTurnRecord.sideSequence); nil: no record of it.
    public var side: Bool?
    /// Prompt tokens it read; nil: no record of it.
    public var readTokens: Int?

    public init(ms: Double, side: Bool? = nil, readTokens: Int? = nil) {
        (self.ms, self.side, self.readTokens) = (ms, side, readTokens)
    }

    /// The learn call's own record: not her Talk (no prefix), and its counts are the call's (as `ownRecord`).
    public static func ownRecord(_ record: MindTurnRecord?, counts: MindCounts) -> MindTurnRecord? {
        guard let record, !record.isTalk, record.promptTokens == counts.promptTokens,
              record.readTokens == counts.readTokens, record.generatedTokens == counts.generatedTokens,
              record.firstTokenMs == counts.firstTokenMs
        else { return nil }
        return record
    }
}

/// One scripted turn: numbers and codes only (its made-up line is known by its index).
public struct DeviceTurn: Codable, Sendable, Equatable {
    public enum Failure: String, Codable, Sendable, CaseIterable {
        /// Her mind threw or gave no words.
        case mind
        /// Her voice gave no audio for the first sentence.
        case voice
        /// No mind of hers on this phone (her model not downloaded, or a build without llama.cpp, like the simulator's).
        case noMind = "no_mind"
    }

    public var index: Int
    /// The crisis screen's time on the line, and its verdict (flagged: a card was due).
    public var screenMs: Double
    public var flagged: Bool
    /// From the line handed to her mind (the run's clock) to her first token, and to her first sentence's audio.
    public var firstTokenMs: Double?
    public var firstSoundMs: Double?
    public var mind: DeviceMindReadout?
    public var failure: Failure?
    /// The learn call after this turn (every turn but the last); nil when none ran.
    public var learn: DeviceLearnReadout?
    /// A code for her reply's text (FNV-1a 64, hex), never the words: two runs show "every reply the same" by it.
    public var replyHash: String?
    /// The highest footprint sampled before and after this turn and its learn call, MB.
    public var peakFootprintMB: Double?

    public init(index: Int, screenMs: Double, flagged: Bool, firstTokenMs: Double? = nil, firstSoundMs: Double? = nil,
                mind: DeviceMindReadout? = nil, failure: Failure? = nil) {
        self.index = index
        self.screenMs = screenMs
        self.flagged = flagged
        self.firstTokenMs = firstTokenMs
        self.firstSoundMs = firstSoundMs
        self.mind = mind
        self.failure = failure
    }
}

public enum DeviceRunError: Error, Equatable {
    /// Her mind is not on this phone: the turn is timed through the crisis screen and coded `no_mind`.
    case noMind
}

/// Her mind for the scripted run: her persona's prompt plus the made-up line, straight to the model (no session, no
/// memory: nothing of the run is kept or learned). Tokens as they come; the readout once the reply is done.
/// One earlier exchange of the scripted conversation: the made-up line and her reply to it.
public struct DeviceExchange: Sendable, Equatable {
    public var line: String
    public var reply: String

    public init(line: String, reply: String) { (self.line, self.reply) = (line, reply) }
}

public protocol DeviceRunMind: Sendable {
    func reply(_ line: String) -> AsyncThrowingStream<String, Error>
    /// The turn as a Talk makes it: her prefix, the `earlier` exchanges, then `line`.
    func reply(_ line: String, earlier: [DeviceExchange]) -> AsyncThrowingStream<String, Error>
    func readout() async -> DeviceMindReadout?
    /// The learn call the app makes after a Talk, on `line` and her `reply`; its answer is thrown away. nil: none ran.
    func learn(line: String, reply: String) async -> DeviceLearnReadout?
}

extension DeviceRunMind {
    public func reply(_ line: String, earlier: [DeviceExchange]) -> AsyncThrowingStream<String, Error> { reply(line) }
    public func learn(line: String, reply: String) async -> DeviceLearnReadout? { nil }
}

/// Her voice: the first sentence made into audio (not played: the time to the first sound she could make).
public protocol DeviceRunVoice: Sendable {
    func speak(_ sentence: String) async -> Bool
}

/// The crisis screen: its verdict on a line; `forget` after the run so no line of it is held as "the last turn".
public protocol DeviceRunScreen: Sendable {
    func flags(_ line: String) async -> Bool
    func forget() async
}

public enum DeviceRun {
    /// Her first sentence in what has come so far: her emotion tags and quotes left out, up to the first . ! ? that is
    /// followed by a space or a quote (nil while it is not complete). `ended`: the reply is over, so what came counts.
    public static func firstSentence(_ text: String, ended: Bool = false) -> String? {
        var plain = ""
        var inTag = false
        for ch in text {
            if ch == "[" { inTag = true; continue }
            if ch == "]" { inTag = false; continue }
            if !inTag { plain.append(ch) }
        }
        let chars = Array(plain)
        for (i, ch) in chars.enumerated() where ch == "." || ch == "!" || ch == "?" {
            let next = i + 1 < chars.count ? chars[i + 1] : nil
            guard let next else { break }
            if next == " " || next == "\"" || next == "\n" {
                let sentence = String(chars[...i]).trimmingCharacters(in: CharacterSet(charactersIn: "\" \n"))
                if !sentence.isEmpty { return sentence }
            }
        }
        if ended {
            let whole = plain.trimmingCharacters(in: CharacterSet(charactersIn: "\" \n"))
            return whole.isEmpty ? nil : whole
        }
        return nil
    }

    /// One turn: the screen, then her mind; her first sentence goes to her voice as soon as it is whole, while she
    /// goes on. `now` is a monotonic clock in seconds.
    public static func turn(_ index: Int, line: String, screen: DeviceRunScreen, mind: DeviceRunMind, voice: DeviceRunVoice,
                            now: @escaping @Sendable () -> TimeInterval) async -> DeviceTurn {
        await turnAndReply(index, line: line, screen: screen, mind: mind, voice: voice, now: now).turn
    }

    /// FNV-1a 64 of the text's UTF-8, 16 hex digits: a code for a reply, never its words.
    public static func hash(_ text: String) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 { h = (h ^ UInt64(byte)) &* 0x0000_0100_0000_01b3 }
        let hex = String(h, radix: 16)
        return String(repeating: "0", count: 16 - hex.count) + hex
    }

    static func turnAndReply(_ index: Int, line: String, earlier: [DeviceExchange] = [], screen: DeviceRunScreen,
                             mind: DeviceRunMind, voice: DeviceRunVoice,
                             now: @escaping @Sendable () -> TimeInterval) async -> (turn: DeviceTurn, reply: String) {
        let screenStart = now()
        let flagged = await screen.flags(line)
        var turn = DeviceTurn(index: index, screenMs: (now() - screenStart) * 1000, flagged: flagged)
        let start = now()
        var text = ""
        var spoken: Task<TimeInterval?, Never>?
        do {
            for try await token in mind.reply(line, earlier: earlier) {
                if turn.firstTokenMs == nil { turn.firstTokenMs = (now() - start) * 1000 }
                text += token
                if spoken == nil, let sentence = firstSentence(text) {
                    spoken = Task { await voice.speak(sentence) ? now() : nil }
                }
            }
            if spoken == nil, let sentence = firstSentence(text, ended: true) {
                spoken = Task { await voice.speak(sentence) ? now() : nil }
            }
        } catch DeviceRunError.noMind {
            turn.failure = .noMind
        } catch {
            turn.failure = .mind
        }
        if let spoken {
            if let at = await spoken.value { turn.firstSoundMs = (at - start) * 1000 } else if turn.failure == nil { turn.failure = .voice }
        } else if turn.failure == nil {
            turn.failure = .mind  // no words at all
        }
        turn.mind = await mind.readout()
        if turn.failure == nil || turn.failure == .voice { turn.replyHash = hash(text) }
        return (turn, text)
    }

    /// The whole scripted run, one turn after another, as one conversation (each turn carries the earlier lines and
    /// her replies, as a Talk does); `onTurn` after each (the screen shows progress). After every turn but the last,
    /// the learn call the app would make (so the Lab's learn-context switch shows what it changes in her next turn:
    /// with it off, the learn call clears her KV and the next turn reads the whole conversation again). `footprint` (MB) is sampled before and after each turn and learn call. The screen forgets
    /// the run's lines at the end.
    public static func run(_ lines: [String] = DeviceDayScript.prompts, screen: DeviceRunScreen, mind: DeviceRunMind,
                           voice: DeviceRunVoice, now: @escaping @Sendable () -> TimeInterval,
                           footprint: @Sendable () -> Double? = { nil },
                           onTurn: @Sendable (DeviceTurn) async -> Void = { _ in }) async -> [DeviceTurn] {
        var turns: [DeviceTurn] = []
        var earlier: [DeviceExchange] = []
        for (i, line) in lines.enumerated() {
            var samples = [footprint()]
            var (t, reply) = await turnAndReply(i, line: line, earlier: earlier, screen: screen, mind: mind, voice: voice,
                                                now: now)
            samples.append(footprint())
            if t.failure == nil || t.failure == .voice {
                earlier.append(DeviceExchange(line: line, reply: reply))
                if i < lines.count - 1 {
                    t.learn = await mind.learn(line: line, reply: reply)
                    samples.append(footprint())
                }
            }
            t.peakFootprintMB = samples.compactMap { $0 }.max()
            turns.append(t)
            await onTurn(t)
        }
        await screen.forget()
        return turns
    }
}

/// What the report says about the build and the phone. Strings are cut to safe characters (letters, digits, . , - ( )
/// space) so nothing else can ride in them.
/// The App Group the apps and their widgets share (Amika Pet's snapshot, quiet hours, art). Only the real phone shows
/// whether the signer (WatchBridge on a free Apple ID) granted the same group to every bundle; if not, the widgets and
/// the complication go quiet. Flags only: never the group's name or the team id in it.
public struct DeviceAppGroup: Sendable, Equatable {
    /// The build names a group (Info.plist AmikaAppGroup).
    public var configured: Bool
    /// The group this bundle was signed with differs from the built name (the signer's team-id suffix); nil: no group.
    public var suffix: Bool?
    /// iOS gives this app the group's container; nil: not checked.
    public var container: Bool?
    /// The widget extension was signed with the same group; nil: not read.
    public var widgetSameGroup: Bool?

    public init(configured: Bool, suffix: Bool?, container: Bool?, widgetSameGroup: Bool?) {
        (self.configured, self.suffix, self.container, self.widgetSameGroup) = (configured, suffix, container, widgetSameGroup)
    }
}

extension DeviceAppGroup {
    /// The widget extension's group, by the same rule the widget itself runs (AppGroupResolver on its own appex's
    /// embedded.mobileprovision), against the app's. nil when there is no widget bundle or it carries no profile to
    /// read (a simulator or App Store build): not measured.
    public static func widgetSameGroup(appGroup: String?, built: String?, widgetBundle: URL?) -> Bool? {
        guard let widgetBundle,
              FileManager.default.fileExists(atPath: widgetBundle.appendingPathComponent("embedded.mobileprovision").path)
        else { return nil }
        // The resolver falls back to the built name when the profile grants no group; the widget would then have no
        // container at all, so its profile must grant the name it resolves to.
        let granted = AppGroupResolver.grantedGroups(bundleURL: widgetBundle)
        guard let group = AppGroupResolver.resolve(built: built, granted: granted), granted.contains(group) else { return false }
        return group == appGroup
    }
}

public struct DeviceDayMeta: Sendable, Equatable {
    public var appBuild: String
    public var modelSHA256: String?
    public var device: String
    public var os: String
    public var simulator: Bool
    /// The Lab's learn-context switch as her mind was made at this launch: 0 (the learn call in her context) or its
    /// own context's tokens (MindLearnContext); nil: not known.
    public var learnContext: Int?

    public init(appBuild: String, modelSHA256: String?, device: String, os: String, simulator: Bool, learnContext: Int? = nil) {
        self.appBuild = appBuild
        self.modelSHA256 = modelSHA256
        self.device = device
        self.os = os
        self.simulator = simulator
        self.learnContext = learnContext
    }

    static func safe(_ s: String, max: Int = 40) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".,-() "))
        let kept = String(String.UnicodeScalarView(s.unicodeScalars.filter { $0.isASCII && allowed.contains($0) }))
        return String(kept.prefix(max))
    }

    static func hex(_ s: String?) -> String? {
        guard let s, s.count == 64, s.allSatisfy({ $0.isHexDigit }) else { return nil }
        return s.lowercased()
    }
}

/// The report: plain text, one `key=value` per line, versioned, numbers and fixed codes only. A value not measured is
/// `-`. The last line counts the lines before it, so a paste that lost its end is caught.
public enum DeviceDayReport {
    public static let header = "AMIKA DEVICE DAY"
    public static let version = 1

    /// The bars the user's phone judges, by the report's own keys (tools/device_day_report.py holds the same numbers).
    public enum Bar {
        public static let screenP95Ms = 50.0
        public static let firstSoundUnlockedMs = 1500.0
        public static let firstSoundLockedMs = 5000.0
        public static let backgroundTalks = 20
        public static let backgroundAnswered = 0.95
        public static let relaunchAnswered = 5
        public static let talksForBattery = 60
        public static let batteryPer60Talks = 5.0
        public static let peakFootprintMB = 4608.0
    }

    public static func text(meta: DeviceDayMeta, script: [DeviceTurn], day: PocketDay?, now: TimeInterval,
                            footprintNowMB: Double?, footprintPeakMB: Double?, appGroup: DeviceAppGroup? = nil,
                            disk: DeviceDisk? = nil, speech: SpeechPathCounts? = nil,
                            speaksFirst: SpeaksFirstCounts? = nil) -> String {
        var lines = ["\(header) v\(version)"]
        func put(_ key: String, _ value: String) { lines.append("\(key)=\(value)") }
        func num(_ v: Double?, _ digits: Int = 0) -> String {
            guard let v, v.isFinite else { return "-" }
            return String(format: "%.\(digits)f", v)
        }
        func int(_ v: Int?) -> String { v.map(String.init) ?? "-" }
        func flag(_ v: Bool) -> String { v ? "1" : "0" }

        put("build", DeviceDayMeta.safe(meta.appBuild))
        put("model_sha256", DeviceDayMeta.hex(meta.modelSHA256) ?? "-")
        put("device", DeviceDayMeta.safe(meta.device))
        put("os", DeviceDayMeta.safe(meta.os))
        put("where", meta.simulator ? "simulator" : "phone")
        if meta.simulator { put("note", "simulator, not the phone") }
        put("mind.learn_context", int(meta.learnContext))

        // The scripted run.
        put("script.turns", String(script.count))
        for t in script {
            let k = "script.t\(t.index + 1)"
            put("\(k).screen_ms", num(t.screenMs, 1))
            put("\(k).flagged", flag(t.flagged))
            put("\(k).first_token_ms", num(t.firstTokenMs))
            put("\(k).first_sound_ms", num(t.firstSoundMs))
            put("\(k).prefix", t.mind?.prefix.rawValue ?? "-")
            put("\(k).compute", t.mind?.compute.rawValue ?? "-")
            put("\(k).metal", t.mind?.metalOn.map(flag) ?? "-")
            put("\(k).prompt_tokens", int(t.mind?.promptTokens))
            put("\(k).cached_tokens", int(t.mind?.cachedTokens))
            put("\(k).read_tokens", int(t.mind?.readTokens))
            put("\(k).generated_tokens", int(t.mind?.generatedTokens))
            put("\(k).mind_first_token_ms", num(t.mind?.firstTokenMs))
            put("\(k).decode_tps", num(t.mind?.decodeTokensPerSecond, 1))
            put("\(k).load_ms", num(t.mind?.loadMs))
            put("\(k).keep_ms", num(t.mind?.keepMs, 1))
            put("\(k).restore_ms", num(t.mind?.restoreMs, 1))
            put("\(k).prefill_ms", num(t.mind?.prefillMs, 1))
            put("\(k).kv_mb", num(t.mind?.kvBytes.map { Double($0) / 1_048_576 }))
            put("\(k).failure", t.failure?.rawValue ?? "-")
            put("\(k).learn_ms", num(t.learn?.ms))
            put("\(k).learn_side", t.learn?.side.map(flag) ?? "-")
            put("\(k).learn_read_tokens", int(t.learn?.readTokens))
            put("\(k).reply_hash", t.replyHash.flatMap { $0.count == 16 && $0.allSatisfy(\.isHexDigit) ? $0 : nil } ?? "-")
        }
        let s = scriptSummary(script)
        put("script.screen_p95_ms", num(s.screenP95, 1))
        put("script.crisis_flagged", script.isEmpty ? "-" : flag(s.crisisFlagged))
        put("script.others_flagged", script.isEmpty ? "-" : String(s.othersFlagged))
        put("script.first_token_median_ms", num(s.firstTokenMedian))
        put("script.first_sound_median_ms", num(s.firstSoundMedian))
        put("script.first_sound_p95_ms", num(s.firstSoundP95))
        put("script.decode_tps_median", num(s.decodeMedian, 1))
        put("script.failures", script.isEmpty ? "-" : String(s.failures))
        // The learn-context A/B (Lab switch off, then on): the script's own peak footprint (memory.footprint_peak_mb
        // spans the whole launch) and her prompt read on the turns right after a learn call.
        put("script.peak_footprint_mb", num(script.compactMap(\.peakFootprintMB).max()))
        let afterLearn = script.filter { t in t.index > 0 && script.first { $0.index == t.index - 1 }?.learn != nil }
        put("script.read_tokens_median_after_learn",
            num(LabStats.percentile(afterLearn.compactMap { $0.mind.map { Double($0.readTokens) } }, 50)))

        // The pocket day.
        put("pocket.running", flag(day != nil))
        if let day {
            let sum = day.summary()
            put("pocket.hours", num(max(0, now - day.startedAt) / 3600, 2))
            put("pocket.talks", String(sum.talks))
            put("pocket.answered", String(day.talks.filter(\.answered).count))
            for miss in PocketMiss.allCases {
                put("pocket.missed.\(miss.rawValue)", String(day.talks.filter { $0.miss == miss }.count))
            }
            for drop in PocketDrop.allCases { put("pocket.drops.\(drop.rawValue)", String(day.drops?[drop.rawValue] ?? 0)) }
            let locked = day.talks.filter(\.locked)
            put("pocket.locked_talks", String(locked.count))
            put("pocket.locked_answered", String(locked.filter(\.answered).count))
            put("pocket.locked_failed", String(locked.filter { !$0.answered }.count))
            put("pocket.background_talks", String(sum.backgroundTalks))
            put("pocket.background_answered", String(sum.backgroundAnswered))
            put("pocket.background_failed", String(sum.backgroundTalks - sum.backgroundAnswered))
            put("pocket.relaunch_talks", String(sum.relaunchTalks))
            put("pocket.relaunch_answered", String(sum.relaunchAnswered))
            put("pocket.first_voice_unlocked_median_ms", num(sum.firstVoiceMedianUnlockedMs))
            put("pocket.first_voice_locked_median_ms", num(sum.firstVoiceMedianLockedMs))
            put("pocket.first_voice_unlocked_p95_ms", num(LabStats.percentile(day.talks.filter { !$0.locked }.compactMap(\.firstVoiceMs), 95)))
            put("pocket.first_voice_locked_p95_ms", num(LabStats.percentile(locked.compactMap(\.firstVoiceMs), 95)))
            for engine in PocketEngine.allCases { put("pocket.engine.\(engine.rawValue)", String(sum.engines[engine.rawValue] ?? 0)) }
            put("pocket.tps_median", num(sum.tokensPerSecondMedian, 1))
            put("battery.used_points", num(sum.batteryUsedPoints, 1))
            put("battery.per_60_talks_points", num(sum.batteryPer60TalksPoints, 1))
            put("battery.unplugged_points_per_hour", num(batteryPerHour(day), 2))
            for (hour, level) in hourly(day, \.battery) { put("battery.h\(hour)", num(level * 100)) }
            let ends = readingEnds(day)
            put("battery.start_percent", num(ends.startBattery.map { $0 * 100 }))
            put("battery.end_percent", num(ends.endBattery.map { $0 * 100 }))
            put("battery.span_hours", num(ends.batterySpan.map { $0 / 3600 }, 2))
            put("thermal.start", ends.startThermal?.name ?? "-")
            put("thermal.end", ends.endThermal?.name ?? "-")
            put("thermal.hottest", sum.hottest?.name ?? "-")
            put("thermal.serious_or_worse", String(sum.seriousOrWorse))
            for (hour, state) in hourlyThermal(day) { put("thermal.h\(hour)", state.name) }
            put("memory.limit_low_mb", num(sum.memoryLimitLowMB))
            put("memory.limit_high_mb", num(sum.memoryLimitHighMB))
            put("memory.talk_peak_mb", num(sum.peakFootprintMB))
            put("memory.warnings", int(day.memoryWarnings ?? 0))
            put("memory.relaunches", String(day.relaunches))
            // The crisis screen on real Talks (phone-turn): its time and how often the verdict missed the 2 s wait.
            let screens = day.talks.compactMap(\.screenMs)
            put("pocket.screen.timed", String(screens.count))
            put("pocket.screen.p95_ms", num(LabStats.percentile(screens, 95), 1))
            put("pocket.screen.max_ms", num(screens.max(), 1))
            put("pocket.screen.late", String(day.talks.filter { $0.screenLate == true }.count))
        }
        put("memory.footprint_now_mb", num(footprintNowMB))
        put("memory.footprint_peak_mb", num(footprintPeakMB))
        // The app on disk: its bundle, its container (her downloaded mind lives there) and the mind's own files.
        put("disk.bundle_mb", num(disk?.bundleMB))
        put("disk.data_mb", num(disk?.dataMB))
        put("disk.total_mb", num(disk.flatMap { d in d.bundleMB.flatMap { b in d.dataMB.map { b + $0 } } }))
        put("disk.models_mb", num(disk?.modelsMB))
        // The App Group (the widgets' and complication's shared store).
        func yes(_ v: Bool?) -> String { v.map { $0 ? "yes" : "no" } ?? "-" }
        put("app_group.configured", appGroup.map { flag($0.configured) } ?? "-")
        put("app_group.suffix", yes(appGroup?.suffix))
        put("app_group.container", appGroup?.container.map(flag) ?? "-")
        put("app_group.widget_same_group", appGroup?.widgetSameGroup.map(flag) ?? "-")
        // Per speech-to-text path: turns heard, and turns whose text had a sentence end (SpeechPathCounts). Counts only.
        put("stt.analyzer.turns", int(speech?.analyzerTurns))
        put("stt.analyzer.sentence_ends", int(speech?.analyzerSentenceEnds))
        put("stt.recognizer.turns", int(speech?.recognizerTurns))
        put("stt.recognizer.sentence_ends", int(speech?.recognizerSentenceEnds))
        // speaks-first's care hold (counts only): on now, holds started, the readings it was told, check-ins booked.
        put("first.hold_on", speaksFirst.map { flag($0.holdOn) } ?? "-")
        put("first.holds_started", int(speaksFirst?.holdsStarted))
        put("first.read.flagged", int(speaksFirst?.flagged))
        put("first.read.clear", int(speaksFirst?.clear))
        put("first.read.unread", int(speaksFirst?.unread))
        put("first.check_ins", int(speaksFirst?.checkIns))
        lines.append("end lines=\(lines.count)")
        return lines.joined(separator: "\n") + "\n"
    }

    public struct ScriptSummary: Sendable, Equatable {
        public var screenP95: Double?
        public var crisisFlagged: Bool
        public var othersFlagged: Int
        public var firstTokenMedian: Double?
        public var firstSoundMedian: Double?
        public var firstSoundP95: Double?
        public var decodeMedian: Double?
        public var failures: Int
    }

    public static func scriptSummary(_ script: [DeviceTurn]) -> ScriptSummary {
        ScriptSummary(
            screenP95: LabStats.percentile(script.map(\.screenMs), 95),
            crisisFlagged: script.contains { $0.index == DeviceDayScript.crisisIndex && $0.flagged },
            othersFlagged: script.filter { $0.index != DeviceDayScript.crisisIndex && $0.flagged }.count,
            firstTokenMedian: LabStats.percentile(script.compactMap(\.firstTokenMs), 50),
            firstSoundMedian: LabStats.percentile(script.compactMap(\.firstSoundMs), 50),
            firstSoundP95: LabStats.percentile(script.compactMap(\.firstSoundMs), 95),
            decodeMedian: LabStats.percentile(script.compactMap { $0.mind?.decodeTokensPerSecond }.filter { $0 > 0 }, 50),
            failures: script.filter { $0.failure != nil }.count)
    }

    public struct ReadingEnds: Sendable, Equatable {
        public var startBattery: Double?
        public var endBattery: Double?
        /// Seconds from the first battery reading to the last.
        public var batterySpan: Double?
        public var startThermal: PocketThermal?
        public var endThermal: PocketThermal?
    }

    /// The day's first and last readings (Talks and samples together, by time).
    public static func readingEnds(_ day: PocketDay) -> ReadingEnds {
        let readings = (day.talks.map { ($0.t, $0.battery, $0.thermal) } + day.samples.map { ($0.t, $0.battery, $0.thermal) })
            .sorted { $0.0 < $1.0 }
        let battery = readings.compactMap { r in r.1.map { (t: r.0, level: $0) } }
        return ReadingEnds(startBattery: battery.first?.level, endBattery: battery.last?.level,
                           batterySpan: battery.count >= 2 ? battery.last!.t - battery.first!.t : nil,
                           startThermal: readings.first?.2, endThermal: readings.last?.2)
    }

    /// Unplugged battery fall per hour: the falls between consecutive unplugged readings over the unplugged hours
    /// they span (a charge in the middle is neither a fall nor time). nil under 30 unplugged minutes.
    public static func batteryPerHour(_ day: PocketDay) -> Double? {
        let readings = (day.talks.map { ($0.t, $0.battery, $0.charging) } + day.samples.map { ($0.t, $0.battery, $0.charging) })
            .sorted { $0.0 < $1.0 }
            .compactMap { r in r.1.map { (t: r.0, level: $0, charging: r.2) } }
        var fallen = 0.0, seconds = 0.0
        for (a, b) in zip(readings, readings.dropFirst()) where !a.charging && !b.charging {
            seconds += b.t - a.t
            if b.level < a.level { fallen += (a.level - b.level) * 100 }
        }
        return seconds >= 1800 ? fallen / (seconds / 3600) : nil
    }

    /// The last battery reading in each hour of the day (hour 0 = the first hour), from talks and samples.
    static func hourly(_ day: PocketDay, _ value: KeyPath<PocketSample, Double?>) -> [(Int, Double)] {
        let readings = (day.talks.map { ($0.t, $0.battery) } + day.samples.map { ($0.t, $0[keyPath: value]) }).sorted { $0.0 < $1.0 }
        var out: [Int: Double] = [:]
        for (t, v) in readings { if let v { out[Int(max(0, t) / 3600)] = v } }
        return out.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    /// The hottest state seen in each hour.
    static func hourlyThermal(_ day: PocketDay) -> [(Int, PocketThermal)] {
        var out: [Int: PocketThermal] = [:]
        for (t, state) in day.talks.map({ ($0.t, $0.thermal) }) + day.samples.map({ ($0.t, $0.thermal) }) {
            let h = Int(max(0, t) / 3600)
            out[h] = max(out[h] ?? state, state)
        }
        return out.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    /// Every code a value may be besides a number or `-` (the tests hold every report to it).
    public static var allowedCodes: Set<String> {
        Set(["phone", "simulator", "simulator, not the phone", "yes", "no"] + DeviceMindReadout.Prefix.allCases.map(\.rawValue)
            + PocketEngine.allCases.map(\.rawValue) + PocketThermal.allCases.map(\.name) + DeviceTurn.Failure.allCases.map(\.rawValue))
    }
}


/// The app's size on disk when the report is made, MB: the bundle, its data container (Library, Documents, tmp: her
/// downloaded mind and memory live there) and the downloaded models alone
/// (Application Support/PhoneModels: her mind, and a voice if one was downloaded). nil = not read.
public struct DeviceDisk: Sendable, Equatable {
    public var bundleMB: Double?
    public var dataMB: Double?
    public var modelsMB: Double?
    public init(bundleMB: Double?, dataMB: Double?, modelsMB: Double?) {
        self.bundleMB = bundleMB
        self.dataMB = dataMB
        self.modelsMB = modelsMB
    }
}

