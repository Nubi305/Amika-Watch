import Foundation

// Amika Pet (steal list #7, docs/V15_DESIGN.md section 8, decision D-006): one code-drawn Amika whose look follows what
// she is doing, on the Watch home, the complication, the Smart Stack, the iPhone Live Activity and the iPhone widgets.
// Everything here is plain values so it is tested on Linux; the SwiftUI drawing (Shared/AmikaFace.swift) only reads it.

public enum PetState: String, Codable, Sendable, CaseIterable {
    case idle, listening, thinking, talking, working, waitingForYou, happy, sad, sleeping
    /// Opt-in "Always Listening" is armed and she is waiting to hear her name: a soft glow, distinct from `listening`
    /// (a turn in progress). Drawn here; the listening itself belongs to another piece.
    case listeningForWakeWord

    /// How long happy/sad stays on after a turn or a job ends (V15_DESIGN section 8).
    public static let outcomeWindow: TimeInterval = 10

    /// V15_DESIGN section 8 precedence: waitingForYou > talking > listening > thinking > working > the last outcome
    /// (happy/sad, for 10 s) > listeningForWakeWord > sleeping (quiet hours) > idle.
    /// The wake-word glow outranks sleeping on purpose: while the mic is armed, she never looks asleep.
    public static func derive(talk: PetTalkPhase, jobs: PetJobs, approvals: Int, quietHours: Bool,
                              lastOutcome: PetOutcome?, now: Date, wakeWordArmed: Bool = false) -> PetState {
        if approvals > 0 || jobs.needsYou > 0 { return .waitingForYou }
        switch talk {
        case .talking: return .talking
        case .listening: return .listening
        case .thinking: return .thinking
        case .none: break
        }
        if jobs.running > 0 { return .working }
        if let lastOutcome, lastOutcome.isFresh(at: now) { return lastOutcome.success ? .happy : .sad }
        if wakeWordArmed { return .listeningForWakeWord }
        if quietHours { return .sleeping }
        return .idle
    }

    /// Same, straight from the Watch's Talk state machine.
    public static func derive(talk: TalkState, jobs: PetJobs = PetJobs(), approvals: Int = 0, quietHours: Bool,
                              lastOutcome: PetOutcome?, now: Date, wakeWordArmed: Bool = false) -> PetState {
        derive(talk: PetTalkPhase(talk), jobs: jobs, approvals: approvals, quietHours: quietHours,
               lastOutcome: lastOutcome, now: now, wakeWordArmed: wakeWordArmed)
    }

    /// The v1 avatar_state the Bridge sends, for screens that only have that (spec 4.5).
    public init(avatar: AvatarState) {
        switch avatar {
        case .idle: self = .idle
        case .listening: self = .listening
        case .thinking: self = .thinking
        case .talking: self = .talking
        case .happy: self = .happy
        case .sad: self = .sad
        case .alert, .surprised: self = .waitingForYou
        }
    }

    /// VoiceOver (spec 16.9): the state in words, never only a picture.
    public var spokenLabel: String {
        switch self {
        case .idle: "Amika"
        case .listening: "Amika is listening"
        case .thinking: "Amika is thinking"
        case .talking: "Amika is talking"
        case .working: "Amika is working"
        case .waitingForYou: "Amika is waiting for you"
        case .happy: "Amika is happy"
        case .sad: "Amika is sad"
        case .sleeping: "Amika is sleeping"
        case .listeningForWakeWord: "Amika is listening for her name"
        }
    }

    /// Watch PNG set (spec 4.5: amika_idle ... amika_alert) when the asset catalog has it; nil = no matching art,
    /// draw her with AmikaFace instead (decision D-008: generated art may arrive; code-drawn Amika is the fallback).
    public var pngAsset: String? {
        switch self {
        case .idle: "amika_idle"
        case .listening, .listeningForWakeWord: "amika_listening"
        case .thinking: "amika_thinking"
        case .talking: "amika_talking"
        case .happy: "amika_happy"
        case .waitingForYou: "amika_alert"
        case .working, .sad, .sleeping: nil
        }
    }

    /// Blink frame of the private PNG set (lead, 2026-12-02): shown instead of amika_idle for 120 ms every 4 s.
    public static let blinkAsset = "amika_blink"
    public static let pngBlinkEvery: TimeInterval = 4
    public static let pngBlinkFor: TimeInterval = 0.12

    /// The PNG for this instant. Talking alternates amika_talking / amika_idle every 0.3 s; an amika_idle frame
    /// becomes amika_blink for 120 ms every 4 s. Under Reduce Motion: no flap, no blink (spec 19.1).
    public func pngFrame(elapsed: TimeInterval, reduceMotion: Bool) -> String? {
        guard let base = pngAsset else { return nil }
        guard !reduceMotion else { return base }
        let frame = self == .talking ? (Int(elapsed / 0.3) % 2 == 0 ? "amika_talking" : "amika_idle") : base
        let blinking = elapsed.truncatingRemainder(dividingBy: Self.pngBlinkEvery) < Self.pngBlinkFor
        return frame == "amika_idle" && blinking ? Self.blinkAsset : frame
    }

    /// A short status line for the Live Activity and the Smart Stack. Never message text (spec 17.7).
    public var shortLine: String {
        switch self {
        case .idle: "Here for you"
        case .listening: "Listening..."
        case .thinking: "Thinking..."
        case .talking: "Speaking"
        case .working: "Working on it"
        case .waitingForYou: "Needs you"
        case .happy: "Done!"
        case .sad: "That didn't work"
        case .sleeping: "Sleeping"
        case .listeningForWakeWord: "Listening for \"Amika\""
        }
    }
}

/// The part of Talk the pet cares about.
public enum PetTalkPhase: String, Codable, Sendable, CaseIterable {
    case none, listening, thinking, talking

    public init(_ talk: TalkState) {
        switch talk {
        case .listening: self = .listening
        case .thinking: self = .thinking
        case .speaking: self = .talking
        case .idle, .replayOffered, .failed, .paused: self = .none
        }
    }
}

/// Helper jobs (V15_DESIGN section 3) reduced to two counts, so this file does not depend on the jobs piece's types.
public struct PetJobs: Codable, Sendable, Equatable {
    public var running: Int
    public var needsYou: Int

    public init(running: Int = 0, needsYou: Int = 0) {
        self.running = max(0, running)
        self.needsYou = max(0, needsYou)
    }
}

/// How the last turn or job ended.
public struct PetOutcome: Codable, Sendable, Equatable {
    public var success: Bool
    public var at: Date

    public init(success: Bool, at: Date) {
        self.success = success
        self.at = at
    }

    /// How a Talk turn ended, from the phase before and the state now: a reply that was spoken is happy, a failure
    /// is sad, a turn the user stopped (or one still going) is no outcome.
    public static func after(previous: PetTalkPhase, now talk: TalkState, at date: Date) -> PetOutcome? {
        if case .failed = talk { return previous == .none ? nil : PetOutcome(success: false, at: date) }
        guard previous == .talking, PetTalkPhase(talk) == .none else { return nil }
        if case .replayOffered = talk { return PetOutcome(success: false, at: date) }
        return PetOutcome(success: true, at: date)
    }

    /// Inside [at, at + 10 s). A clock that went backwards (at in the future) does not count as fresh.
    public func isFresh(at now: Date) -> Bool {
        let age = now.timeIntervalSince(at)
        return age >= 0 && age < PetState.outcomeWindow
    }
}

// MARK: - the look of each state (drawn by AmikaFace)

public enum PetEyes: String, Sendable, CaseIterable {
    case open, closed, focused, lookUp, happyArcs, droopy, wide
}

public enum PetMouth: String, Sendable, CaseIterable {
    case smile, flat, open, bigSmile, frown, small
}

public enum PetExtra: String, Sendable, CaseIterable {
    case none, zzz, gear, raisedHand, sparkle, earGlow, dots, soundWaves, softGlow
}

public struct PetLook: Sendable, Equatable {
    public var eyes: PetEyes
    public var mouth: PetMouth
    public var extra: PetExtra
    /// Blush on the cheeks.
    public var blush: Bool
    /// Hair tilt in degrees (droops when sad).
    public var headTilt: Double

    public static func of(_ state: PetState) -> PetLook {
        switch state {
        case .idle: PetLook(eyes: .open, mouth: .smile, extra: .none, blush: true, headTilt: 0)
        case .listening: PetLook(eyes: .wide, mouth: .small, extra: .earGlow, blush: false, headTilt: -6)
        case .thinking: PetLook(eyes: .lookUp, mouth: .flat, extra: .dots, blush: false, headTilt: 4)
        case .talking: PetLook(eyes: .open, mouth: .open, extra: .soundWaves, blush: true, headTilt: 0)
        case .working: PetLook(eyes: .focused, mouth: .flat, extra: .gear, blush: false, headTilt: 0)
        case .waitingForYou: PetLook(eyes: .wide, mouth: .smile, extra: .raisedHand, blush: true, headTilt: -4)
        case .happy: PetLook(eyes: .happyArcs, mouth: .bigSmile, extra: .sparkle, blush: true, headTilt: 3)
        case .sad: PetLook(eyes: .droopy, mouth: .frown, extra: .none, blush: false, headTilt: 8)
        case .sleeping: PetLook(eyes: .closed, mouth: .small, extra: .zzz, blush: true, headTilt: 10)
        case .listeningForWakeWord: PetLook(eyes: .open, mouth: .smile, extra: .softGlow, blush: true, headTilt: -2)
        }
    }
}

/// The palette of spec 19.1 plus Amika's own tones. Hex so it is testable without SwiftUI.
public enum PetPalette {
    public static let pink = "#FF6FAE"  // spec 19.1 Amika pink: accents, Talk button
    // Her own look, from OpenAmika's portrait (docs/images/amika-avatar.png, commit eaf2a641; decision D-008).
    public static let hair = "#F7A8C4"  // pastel pink twin-tails
    public static let hairShade = "#E07BA3"
    public static let skin = "#FFE9DF"
    public static let eye = "#2C3E73"  // dark lid line and pupil
    public static let iris = "#5DB8EC"  // blue eyes
    public static let eyeShine = "#FFFFFF"
    public static let blush = "#FFA3BE"
    public static let blossom = "#FFE0EB"  // cherry-blossom hair ornaments
    public static let blossomCenter = "#F27BA4"
    public static let ribbon = "#A9DCF5"  // light-blue ribbons
    public static let collarRed = "#D7334B"  // kimono-style collar
    public static let collarWhite = "#FFFFFF"
    public static let accentGlow = "#8FE3FF"  // listening ear glow
    public static let gear = "#FFD60A"  // spec 19.1 yellow
    public static let sparkle = "#FFFFFF"
}

// MARK: - motion (spec 19.1)

/// One frame of animation. Every number is "no motion" when `reduceMotion` is on or she is asleep.
public struct PetFrame: Sendable, Equatable {
    /// Breathing: 1.0 -> 1.03 over 2 s.
    public var scale: Double
    /// Vertical bounce in points per 100 pt of face (waitingForYou, happy).
    public var bounce: Double
    /// Eyes closed for a blink (100 ms every 4 s).
    public var blinking: Bool
    /// 0 = closed, 1 = open. Talking flaps every 0.3 s.
    public var mouthOpen: Double
    /// Gear rotation in degrees (working).
    public var gearAngle: Double
    /// 0...2: how many thinking dots are lit, or which z is drifting.
    public var step: Int

    public static let still = PetFrame(scale: 1, bounce: 0, blinking: false, mouthOpen: 0, gearAngle: 0, step: 2)

    public static func at(_ t: TimeInterval, state: PetState, reduceMotion: Bool) -> PetFrame {
        let look = PetLook.of(state)
        var frame = PetFrame.still
        frame.mouthOpen = look.mouth == .open ? 0.6 : 0
        // V15_DESIGN section 8: during quiet hours she sleeps, with no motion. Reduce Motion: static (spec 19.1).
        guard !reduceMotion, state != .sleeping else { return frame }
        let phase = t.truncatingRemainder(dividingBy: 2) / 2  // 0..<1 over 2 s
        frame.scale = 1 + 0.03 * (1 - cos(phase * 2 * .pi)) / 2
        frame.blinking = look.eyes != .closed && look.eyes != .happyArcs && t.truncatingRemainder(dividingBy: 4) < 0.1
        if state == .talking { frame.mouthOpen = Int(t / 0.3) % 2 == 0 ? 1 : 0.2 }
        if state == .waitingForYou || state == .happy {
            frame.bounce = -abs(sin(t * .pi * (state == .happy ? 2 : 1))) * 4
        }
        if state == .working { frame.gearAngle = (t * 120).truncatingRemainder(dividingBy: 360) }
        frame.step = Int(t / 0.4) % 3
        return frame
    }
}

// MARK: - what the complication and the widgets read (spec 4.3, 17.7)

/// Written by the Watch app (and the iPhone app for its widgets), read by the WidgetKit extensions.
/// Counts and first names only: WidgetKit stores timeline entries on disk, so no subject, snippet or address.
public struct PetSnapshot: Codable, Sendable, Equatable {
    public static let maxNames = 3

    public var state: PetState
    public var needsReply: Int
    public var waiting: Int
    public var approvals: Int
    public var names: [String]
    public var updatedAt: Date

    public init(state: PetState, needsReply: Int, waiting: Int, approvals: Int, names: [String], updatedAt: Date) {
        self.state = state
        self.needsReply = max(0, needsReply)
        self.waiting = max(0, waiting)
        self.approvals = max(0, approvals)
        self.names = Array(names.map(PetSnapshot.firstName).filter { !$0.isEmpty }.prefix(Self.maxNames))
        self.updatedAt = updatedAt
    }

    /// From the Watch's cached digest: NEEDS_REPLY senders' first names, newest first.
    public init(state: PetState, digest: DigestPush?, approvals: Int, updatedAt: Date) {
        self.init(state: state, needsReply: digest?.needsReplyCount ?? 0, waiting: digest?.waitingCount ?? 0,
                  approvals: approvals, names: ComplicationText.names(from: digest?.items ?? []), updatedAt: updatedAt)
    }

    /// What the gallery and previews show (spec 17.7: "Amika + 2 need you", not empty).
    public static let placeholder = PetSnapshot(state: .waitingForYou, needsReply: 2, waiting: 1, approvals: 0,
                                                names: ["Sarah", "Mike"], updatedAt: Date(timeIntervalSince1970: 0))

    /// "Sarah Lee" -> "Sarah"; an address -> the part before @; control characters dropped.
    static func firstName(_ name: String) -> String {
        let clean = String(name.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) })
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let word = clean.split(separator: " ").first.map(String.init) ?? ""
        let local = word.split(separator: "@").first.map(String.init) ?? word
        return String(local.prefix(16))
    }

    public func encoded() -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)) ?? Data()
    }

    public static func decode(_ data: Data?) -> PetSnapshot? {
        guard let data else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(PetSnapshot.self, from: data)
    }

    // Texts per family (spec 4.3).
    public var circularText: String { ComplicationText.circular(needsReply: needsReply) }
    public var inlineText: String {
        approvals > 0 ? "Amika • \(approvals) to approve" : ComplicationText.inline(needsReply: needsReply)
    }
    public func rectangularText(hourLabel: String) -> String {
        ComplicationText.rectangular(hourLabel: hourLabel, needsReply: needsReply, names: names)
    }
    public var cornerShowsDot: Bool { ComplicationText.cornerShowsDot(needsReply: needsReply) || approvals > 0 }
    /// VoiceOver for the whole complication.
    public var spokenSummary: String {
        var parts = [state.spokenLabel]
        parts.append(needsReply == 0 ? "all caught up" : "\(needsReply) need\(needsReply == 1 ? "s" : "") reply")
        if !names.isEmpty { parts.append("from " + names.joined(separator: ", ")) }
        if approvals > 0 { parts.append("\(approvals) to approve") }
        return parts.joined(separator: ", ")
    }
}

/// One timeline entry: what the complication shows from `date` on.
public struct PetTimelineEntry: Sendable, Equatable {
    public var date: Date
    public var hourLabel: String
    public var snapshot: PetSnapshot
}

/// Minimum hourly timeline for the complication (spec 4.3, 17.7): now, then the next 23 hours at :00, refreshed
/// `.after(next hour)`. Transient states (talking, thinking...) are not projected into the future: later entries
/// are idle, waitingForYou (something needs her user) or sleeping (quiet hours).
public enum PetTimeline {
    public static let entryCount = 24

    public static func entries(from snapshot: PetSnapshot, now: Date, quietHours: QuietHours, calendar: Calendar,
                               clock: HourClock) -> [PetTimelineEntry] {
        let nextHour = nextTopOfHour(after: now, calendar: calendar)
        var dates = [now]
        var t = nextHour
        while dates.count < entryCount {
            dates.append(t)
            t = calendar.date(byAdding: .hour, value: 1, to: t) ?? t.addingTimeInterval(3600)
        }
        return dates.enumerated().map { index, date in
            var s = snapshot
            if index > 0 {
                s.state = PetState.derive(talk: .none, jobs: PetJobs(), approvals: snapshot.approvals,
                                          quietHours: quietHours.contains(date, calendar: calendar), lastOutcome: nil, now: date)
                if snapshot.needsReply > 0, s.state == .idle { s.state = .waitingForYou }
            } else if quietHours.contains(date, calendar: calendar), s.state == .idle {
                s.state = .sleeping
            }
            return PetTimelineEntry(date: date, hourLabel: TimeText.spoken(topOfHour(date, calendar: calendar),
                                                                         calendar: calendar, clock: clock), snapshot: s)
        }
    }

    /// Spec 17.7: `.after(nextHour)`.
    public static func nextTopOfHour(after date: Date, calendar: Calendar) -> Date {
        let top = topOfHour(date, calendar: calendar)
        return calendar.date(byAdding: .hour, value: 1, to: top) ?? top.addingTimeInterval(3600)
    }

    static func topOfHour(_ date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .hour, for: date)?.start ?? date
    }
}

/// Spec 17.7: reload the complication at most 4 times an hour, and only when what it shows changed.
public struct PetReloadGate: Sendable, Equatable {
    public static let maxPerHour = 4
    public private(set) var recent: [Date] = []
    public private(set) var last: PetSnapshot?

    public init() {}

    /// True when the caller should call WidgetCenter reload now (and it is counted).
    public mutating func shouldReload(_ snapshot: PetSnapshot, now: Date) -> Bool {
        recent = recent.filter { now.timeIntervalSince($0) < 3600 && now >= $0 }
        guard snapshot.differsForDisplay(from: last) else { return false }
        guard recent.count < Self.maxPerHour else { return false }
        recent.append(now)
        last = snapshot
        return true
    }
}

extension PetSnapshot {
    /// updatedAt alone is not a reason to reload.
    func differsForDisplay(from other: PetSnapshot?) -> Bool {
        guard let other else { return true }
        return state != other.state || needsReply != other.needsReply || waiting != other.waiting
            || approvals != other.approvals || names != other.names
    }
}

// MARK: - iPhone Live Activity (steal list #19)

/// The Live Activity's dynamic content (ActivityKit ContentState). Short status only, never message text.
public struct PetActivityContent: Codable, Sendable, Hashable {
    public var state: PetState
    public var line: String
    public var jobsRunning: Int
    public var needsYou: Int

    public init(state: PetState, jobs: PetJobs, approvals: Int) {
        self.state = state
        self.jobsRunning = jobs.running
        self.needsYou = jobs.needsYou + max(0, approvals)
        switch state {
        case .working: line = jobs.running == 1 ? "1 job running" : "\(jobs.running) jobs running"
        case .waitingForYou: line = needsYou == 1 ? "1 needs you" : "\(needsYou) need you"
        default: line = state.shortLine
        }
    }
}

/// When the iPhone starts, updates and ends the Live Activity: it runs during Talk and while jobs run, and ends
/// once neither is going and the outcome window (10 s of happy/sad) has passed.
public enum PetActivityPlan {
    public enum Action: Sendable, Equatable {
        case start(PetActivityContent)
        case update(PetActivityContent)
        case end(PetActivityContent)
        case nothing
    }

    public static func next(active: PetActivityContent?, talk: PetTalkPhase, jobs: PetJobs, approvals: Int,
                            quietHours: Bool, lastOutcome: PetOutcome?, now: Date) -> Action {
        let state = PetState.derive(talk: talk, jobs: jobs, approvals: approvals, quietHours: quietHours,
                                    lastOutcome: lastOutcome, now: now)
        let content = PetActivityContent(state: state, jobs: jobs, approvals: approvals)
        let busy = talk != .none || jobs.running > 0 || jobs.needsYou > 0
        guard let active else { return busy ? .start(content) : .nothing }
        if busy || state == .happy || state == .sad { return active == content ? .nothing : .update(content) }
        return .end(content)
    }
}
