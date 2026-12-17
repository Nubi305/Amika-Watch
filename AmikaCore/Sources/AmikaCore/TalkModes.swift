import Foundation

// The three ways to talk to Amika on the Watch (steal list #6, #26; docs/V15_DESIGN.md section 7).
//
// - holdToTalk (default, #26): press anywhere on the Home talk area to start, release to send. A press shorter than
//   0.15 s is an accidental touch and is thrown away. Haptic on start and on release (spec 19.2 "Talk start: click").
// - tapToTalk: tap to start, tap again (or 1.5 s of silence) to send. The v1 behaviour.
// - voiceChat: one tap starts a conversation. Silence ends each turn, listening restarts after her reply, and a tap
//   while she talks stops her and starts a new turn (barge-in). Stop, or a failed turn, ends it. Interrupting her by
//   voice (`.speechWhileSpeaking`) is decided here but has no producer yet: the mic is off while she speaks until the
//   streaming piece's live voice lands, so no user-facing text promises it.
//
// Hands-free entry (#5): this piece builds no always-on wake word. watchOS gives third-party apps no on-device keyword
// detector, and spec 16.4 forbids always-on listening by default. The hands-free ways in here are the Siri / Action
// Button App Intent, Double Tap on the Talk button, and voiceChat while the app is open. The user's opt-in "Always
// Listening" switch (decision D-007) is a separate engine; when it hears the wake phrase it sends `.wake`, which starts
// a turn like a tap. This file holds only the decisions; the Watch app wires them to the mic, the player and the haptics.

public enum TalkMode: String, Codable, Sendable, CaseIterable {
    case holdToTalk = "hold_to_talk"
    case tapToTalk = "tap_to_talk"
    case voiceChat = "voice_chat"

    public var title: String {
        switch self {
        case .holdToTalk: "Hold to Talk"
        case .tapToTalk: "Tap to Talk"
        case .voiceChat: "Voice Chat"
        }
    }

    /// The idle hint under Amika on the Home screen.
    public var idleHint: String {
        switch self {
        case .holdToTalk: "Hold to talk"
        case .tapToTalk: "Tap to talk"
        case .voiceChat: "Tap to start Voice Chat"
        }
    }

    public var detail: String {
        switch self {
        case .holdToTalk: "Hold anywhere on Home, let go to send. Best in public and noisy places."
        case .tapToTalk: "Tap to start, tap again or pause to send."
        case .voiceChat: "Tap once to start. She listens again after each answer. Tap to interrupt her."
        }
    }

    /// The hold area's VoiceOver hint (swiftui-pro round 2): VoiceOver activates it with a double-tap, which is a tap
    /// (`TalkInput.tap`: it starts listening, and a second one sends), never a hold.
    public var voiceOverHint: String {
        switch self {
        case .holdToTalk: "Double-tap to talk, double-tap again to send."
        case .tapToTalk, .voiceChat: detail
        }
    }
}

/// What the user did (touches) or what happened (mic silence, her reply ended).
public enum TalkInput: Sendable, Equatable {
    /// Finger down on the hold area.
    case pressDown
    /// Finger up.
    case release
    /// The touch turned into a scroll or the system took it: whatever was heard is thrown away.
    case pressCancelled
    /// A tap on the Talk button: a finger tap, VoiceOver's activate, Double Tap (.handGestureShortcut) or an App Intent.
    case tap
    /// The mic heard 1.5 s of silence after speech (MicRecorder VAD).
    case silenceDetected
    /// A queued Look is starting (spec 23.5): Voice Chat ends, so her spoken Look answer is not recorded as the next turn.
    case lookStarted
    /// Her reply finished playing (or was shown with voice off).
    case replyFinished
    /// The mic heard the user while she was speaking.
    case speechWhileSpeaking
    /// The turn ended in a failure (did not hear, iPhone away, too slow).
    case turnFailed
    /// The Stop button.
    case stop
    /// Start a turn without a touch: the opt-in wake phrase engine (D-007) heard "Hey Amika". Ends on silence.
    case wake
    /// talk-flow: a listen ended with no speech in it (TalkMachine `.failed(.didNotHear)`). In Voice Chat she listens
    /// again, quietly, until `TalkModeController.emptyListensToEnd` such listens in a row end the talk; any other
    /// failure is still `turnFailed` and ends it at once.
    case heardNothing
}

public enum TalkAction: Sendable, Equatable {
    case none
    /// Start the mic (TalkMachine `.tapTalk`).
    case startListening
    /// Stop the mic and send the turn.
    case sendTurn
    /// Stop the mic and throw the audio away (an accidental touch): nothing is sent.
    case discardTurn
    /// Barge-in: stop her voice, tell the iPhone (`talk_interrupted`), and start listening for a new turn.
    case interruptAndListen
    /// Stop everything (mic, voice) and leave voiceChat.
    case stopAll
}

public struct TalkStep: Sendable, Equatable {
    public var action: TalkAction
    public var haptic: HapticKind?

    public init(_ action: TalkAction, haptic: HapticKind? = nil) {
        self.action = action
        self.haptic = haptic
    }

    public static let nothing = TalkStep(.none)
}

/// Turns touches and audio events into talk actions for one mode. Pure: time comes in, nothing is read from the system.
public struct TalkModeController: Sendable, Equatable {
    /// Shorter presses are accidental touches (a sleeve, a wrist turn).
    public static let minimumHold: TimeInterval = 0.15

    public var mode: TalkMode
    /// When the current press started; nil when no finger is down.
    public private(set) var pressedAt: TimeInterval?
    /// voiceChat only: the conversation is running (listening restarts after each reply).
    public private(set) var conversationActive = false {
        didSet { if !conversationActive { emptyListens = 0 } }
    }
    /// talk-flow: listens in a row that heard no speech; reset by any turn that was sent, and when the talk ends.
    public private(set) var emptyListens = 0
    /// This many empty listens in a row end Voice Chat: one more try after a listen that heard nothing, then the mic
    /// stays off (each listen is bounded by its own cap, so the mic is on for at most two caps with no speech).
    public static let emptyListensToEnd = 2

    public init(mode: TalkMode = .holdToTalk) {
        self.mode = mode
    }

    public var isPressed: Bool { pressedAt != nil }

    /// Decides what to do for `input`, given the Talk screen's state (TalkMachine) at time `now`.
    public mutating func handle(_ input: TalkInput, talk: TalkState, now: TimeInterval) -> TalkStep {
        switch input {
        case .pressDown:
            guard mode == .holdToTalk, pressedAt == nil else { return .nothing }
            switch talk {
            case .listening, .thinking:
                return .nothing  // already listening, or waiting for her: a second finger does nothing
            case .speaking:
                pressedAt = now
                return TalkStep(.interruptAndListen, haptic: .click)
            case .idle, .replayOffered, .failed, .paused:
                pressedAt = now
                return TalkStep(.startListening, haptic: .click)
            }

        case .release:
            guard let started = pressedAt else { return .nothing }
            pressedAt = nil
            guard case .listening = talk else { return .nothing }  // the 15 s cap or a failure already ended it
            if now - started < Self.minimumHold { return TalkStep(.discardTurn, haptic: .click) }
            return TalkStep(.sendTurn, haptic: .success)

        case .pressCancelled:
            guard pressedAt != nil else { return .nothing }
            pressedAt = nil
            guard case .listening = talk else { return .nothing }
            return TalkStep(.discardTurn, haptic: .click)

        case .tap:
            switch (mode, talk) {
            case (.voiceChat, .idle), (.voiceChat, .replayOffered), (.voiceChat, .failed), (.voiceChat, .paused):
                conversationActive = true
                return TalkStep(.startListening, haptic: .click)
            case (.voiceChat, .speaking):
                return TalkStep(.interruptAndListen, haptic: .click)
            case (.voiceChat, _):
                conversationActive = false  // a tap while listening or thinking ends Voice Chat
                return TalkStep(.stopAll, haptic: .click)
            case (_, .listening):
                return TalkStep(.sendTurn, haptic: .success)
            case (_, .thinking):
                return .nothing
            case (_, .speaking):
                return TalkStep(.interruptAndListen, haptic: .click)
            case (_, .idle), (_, .replayOffered), (_, .failed), (_, .paused):
                return TalkStep(.startListening, haptic: .click)
            }

        case .silenceDetected:
            guard case .listening = talk else { return .nothing }
            // In hold mode the finger decides when the turn ends; a pause mid-sentence must not cut it.
            if mode == .holdToTalk && pressedAt != nil { return .nothing }
            emptyListens = 0  // speech was heard (the VAD ends a turn only after speech)
            return TalkStep(.sendTurn, haptic: .success)

        case .heardNothing:
            pressedAt = nil
            guard mode == .voiceChat, conversationActive else { return .nothing }
            emptyListens += 1
            guard emptyListens < Self.emptyListensToEnd else {
                conversationActive = false  // the talk ends quietly: the mic stays off
                return .nothing
            }
            return TalkStep(.startListening)

        case .replyFinished:
            guard mode == .voiceChat, conversationActive else { return .nothing }
            return TalkStep(.startListening)

        case .speechWhileSpeaking:
            guard mode == .voiceChat, conversationActive, case .speaking = talk else { return .nothing }
            return TalkStep(.interruptAndListen, haptic: .click)

        case .lookStarted:
            conversationActive = false
            return .nothing

        case .turnFailed:
            // A failure ends Voice Chat, so a lost iPhone or silence cannot loop the mic on and off.
            conversationActive = false
            pressedAt = nil
            return .nothing

        case .stop:
            conversationActive = false
            pressedAt = nil
            return TalkStep(.stopAll)

        case .wake:
            switch talk {
            case .listening, .thinking:
                return .nothing  // already in a turn
            case .speaking:
                return TalkStep(.interruptAndListen, haptic: .click)
            case .idle, .replayOffered, .failed, .paused:
                if mode == .voiceChat { conversationActive = true }
                return TalkStep(.startListening, haptic: .click)
            }
        }
    }
}

// MARK: - streaming text (#4)

/// Her reply as it arrives in `text_chunk`s: shown at once, with a blinking cursor until `text_is_final`.
public struct StreamingText: Sendable, Equatable {
    public static let cursor = "▍"
    /// The cursor is on for half of each second.
    public static let blinkPeriod: TimeInterval = 1.0

    public private(set) var text = ""
    public private(set) var isFinal = false

    public init() {}

    public var isEmpty: Bool { text.isEmpty }

    public mutating func reset() {
        text = ""
        isFinal = false
    }

    public mutating func append(_ chunk: String) {
        guard !isFinal else { return }
        text += chunk
    }

    /// Marks the reply complete. `fullText`, when given and non-empty, replaces what streamed (the final word).
    public mutating func finish(fullText: String? = nil) {
        if let fullText, !fullText.isEmpty { text = fullText }
        isFinal = true
    }

    /// The text to draw at `elapsed` seconds. With Reduce Motion the cursor stays on instead of blinking.
    public func display(elapsed: TimeInterval, reduceMotion: Bool) -> String {
        guard !isFinal else { return text }
        return Self.cursorVisible(elapsed: elapsed, reduceMotion: reduceMotion) ? text + Self.cursor : text
    }

    /// What VoiceOver reads: never the cursor glyph.
    public var accessibilityText: String {
        isFinal ? text : (text.isEmpty ? "Amika is answering" : text)
    }

    public static func cursorVisible(elapsed: TimeInterval, reduceMotion: Bool) -> Bool {
        if reduceMotion { return true }
        let phase = elapsed.truncatingRemainder(dividingBy: blinkPeriod)
        return (phase < 0 ? phase + blinkPeriod : phase) < blinkPeriod / 2
    }
}

// MARK: - settings field (decodes old saved settings that have no talk mode)

/// Keeps `AmikaSettings` decodable from settings saved before `talkMode` existed: a missing or unknown value is
/// `holdToTalk`, never a decode failure that would reset every other setting.
@propertyWrapper
public struct DefaultTalkMode: Codable, Sendable, Equatable {
    public var wrappedValue: TalkMode

    public init(wrappedValue: TalkMode = .holdToTalk) {
        self.wrappedValue = wrappedValue
    }

    public init(from decoder: Decoder) throws {
        let raw = try? decoder.singleValueContainer().decode(String.self)
        wrappedValue = raw.flatMap(TalkMode.init(rawValue:)) ?? .holdToTalk
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(wrappedValue.rawValue)
    }
}

extension KeyedDecodingContainer {
    public func decode(_ type: DefaultTalkMode.Type, forKey key: Key) throws -> DefaultTalkMode {
        (try? decodeIfPresent(type, forKey: key)) ?? DefaultTalkMode()
    }
}

// MARK: - when Talk is not allowed (spec 16.3, 23.5)

public enum TalkBlock: Sendable, Equatable {
    case waterLock
    case lowBattery

    /// Spec 23.5 wording.
    public var message: String {
        switch self {
        case .waterLock: "Water Lock ON - Unlock to talk"
        case .lowBattery: "Low battery - Talk is off to save the Watch"
        }
    }
}

public enum TalkGate {
    /// Spec 23.5: at 5% battery Talk is disabled to save the Watch.
    public static let minimumBattery: Float = 0.05

    /// Why a new turn may not start, or nil when it may. `batteryLevel` is 0...1, or nil / negative when unknown
    /// (the simulator reports -1): an unknown level never blocks.
    public static func block(conditions: DeviceConditions, batteryLevel: Float?) -> TalkBlock? {
        if conditions.waterLock { return .waterLock }
        if let level = batteryLevel, level >= 0, level <= minimumBattery { return .lowBattery }
        return nil
    }
}

// MARK: - Look while Talk is active (spec 23.5: queue it, never interrupt Talk)

public enum LookScheduling {
    /// True while a Talk turn is in progress (listening, waiting for her, or her speaking): a Look waits for it.
    public static func mustWait(for talk: TalkState) -> Bool {
        switch talk {
        case .listening, .thinking, .speaking: true
        case .idle, .replayOffered, .failed, .paused: false
        }
    }
}

/// What to do with a finished user turn: a Talk, or a Look ("Amika, look", "What do you see?", "Look at me").
public enum SpokenRequest: Sendable, Equatable {
    case talk
    case look(CameraSide)

    /// The whole request must be a Look command ("Amika, look", "What do you see?", "Look at me"), optionally with
    /// "hey", "Amika", "please" around it. A sentence that only contains one ("Can you take a look at my calendar?",
    /// "Should I post a selfie?") stays a Talk: a photo nobody asked for is worse than a Look asked for twice.
    public static func route(_ utterance: String) -> SpokenRequest {
        let words = utterance.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'")).inverted)
            .filter { !$0.isEmpty }
        var core = words[...]
        let filler: Set<String> = ["hey", "ok", "okay", "amika", "please", "now", "can", "could", "you"]
        while let first = core.first, filler.contains(first) { core = core.dropFirst() }
        while let last = core.last, filler.contains(last) { core = core.dropLast() }
        let phrase = core.joined(separator: " ")
        if frontCommands.contains(phrase) { return .look(.front) }
        if backCommands.contains(phrase) { return .look(.back) }
        return .talk
    }

    static let frontCommands: Set<String> = ["look at me", "look at my face", "take a selfie", "selfie"]
    static let backCommands: Set<String> = ["look", "take a look", "look at this", "look around", "what do you see",
                                            "what can you see", "what am i looking at", "see this", "look now"]
}

// MARK: - the hold area's touch (one finger-down to finger-up)

/// Turns the hold area's drag events into talk inputs. The press starts only once the finger has stayed within
/// `scrollSlop` for `pressDelay`: a scroll that begins on her face moves past the slop sooner and gives nothing at all
/// (no mic, no Listening, no haptic). A finger lifted before the delay is a quick tap, as before the delay existed
/// (`.pressDown` then `.release`, which TalkModeController throws away as shorter than `minimumHold`). One touch gives
/// at most one `.pressDown`: a touch that turned into a scroll (or was refused, e.g. by the battery gate) stays spent
/// until the finger is up. A cancelled gesture ends the touch like a release (SwiftUI skips onEnded on a cancel).
/// Time is any monotonic seconds; the view passes it in, so this stays pure.
public struct HoldTouch: Sendable, Equatable {
    /// Moving the finger further than this (points) means the user is scrolling, not talking.
    public static let scrollSlop: Double = 24
    /// How long the finger must stay still before the mic opens. The same as TalkModeController.minimumHold, so a
    /// touch the controller would throw away never opens the mic in the first place.
    public static let pressDelay: TimeInterval = 0.15

    /// How the last touch ended up (UI tests print it; nothing else reads it).
    public enum Outcome: Sendable, Equatable {
        case none
        case held
        /// Moved past the slop this long after touch-down, before any press: nothing was sent.
        case scrolled(after: TimeInterval)
        /// Lifted this long after touch-down, before the delay.
        case tapped(after: TimeInterval)
    }

    public private(set) var touching = false
    public private(set) var pressed = false
    public private(set) var abandoned = false
    public private(set) var downAt: TimeInterval = 0
    public private(set) var lastOutcome: Outcome = .none

    public init() {}

    /// The finger is down at `translation` from where it started, at time `now`.
    public mutating func moved(dx: Double, dy: Double, at now: TimeInterval) -> TalkInput? {
        if !touching {
            touching = true
            pressed = false
            abandoned = false
            downAt = now
            return nil
        }
        guard !abandoned else { return nil }
        if (dx * dx + dy * dy).squareRoot() > Self.scrollSlop {
            abandoned = true
            if pressed { return .pressCancelled }
            lastOutcome = .scrolled(after: now - downAt)
            return nil
        }
        return tick(at: now)
    }

    /// Called by the view's timer `pressDelay` after touch-down (a still finger sends no drag changes).
    public mutating func tick(at now: TimeInterval) -> TalkInput? {
        // 1 ms of slack for timer and floating-point rounding.
        guard touching, !pressed, !abandoned, now - downAt >= Self.pressDelay - 0.001 else { return nil }
        pressed = true
        lastOutcome = .held
        return .pressDown
    }

    /// The finger is up, or the gesture was cancelled. A second call for the same touch does nothing.
    public mutating func ended(at now: TimeInterval) -> [TalkInput] {
        guard touching else { return [] }
        touching = false
        if abandoned { return [] }
        if pressed { return [.release] }
        lastOutcome = .tapped(after: now - downAt)
        return [.pressDown, .release]
    }
}
