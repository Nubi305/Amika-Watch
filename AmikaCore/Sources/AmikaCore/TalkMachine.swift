import Foundation

// The Watch's Talk screen as a state machine (spec 4.1 screen 3, 4.6, 16.4, 16.10, 22.5).
// idle -> listening (max 15 s) -> thinking (10 s, then "Amika is thinking...") -> speaking -> idle.
// Every state that waits has a timeout, so no spinner runs forever (spec 16.10).

public enum TalkState: Sendable, Equatable {
    case idle
    case listening(startedAt: TimeInterval)
    case thinking(since: TimeInterval, slow: Bool)
    /// `fallback`: use the system voice (Bridge sent no audio, or OpenAmika is down).
    case speaking(text: String, fallback: Bool)
    /// Text shown, audio failed: "Tap to replay audio" (spec 4.1 "Never silent-fail").
    case replayOffered(text: String)
    case failed(TalkFailure)
    case paused(reason: String)

    public var label: String {
        switch self {
        case .idle: "Tap to Talk"
        case .listening: "Listening..."
        case .thinking(_, let slow): slow ? "Amika is thinking..." : "Thinking..."
        case .speaking: "Speaking..."
        case .replayOffered: "Tap to replay audio"
        case .failed(let failure): failure.message
        case .paused(let reason): reason
        }
    }

    public var avatar: AvatarState {
        switch self {
        case .idle, .paused: .idle
        case .listening: .listening
        case .thinking: .thinking
        case .speaking, .replayOffered: .talking
        case .failed: .sad
        }
    }
}

public enum TalkFailure: Sendable, Equatable {
    case iPhoneNotReachable
    case watchNotPaired
    case micDenied
    case didNotHear
    case tooSlow
    case bridge(String)

    /// Spec 16.10 / 22.5 wording.
    public var message: String {
        switch self {
        case .iPhoneNotReachable: "iPhone not connected - check Bluetooth"
        case .watchNotPaired: "Watch not paired - Check iPhone"
        case .micDenied: "Mic not allowed - type instead"
        case .didNotHear: "Couldn't hear you - Try again"
        case .tooSlow: "Amika is taking too long - Try again"
        case .bridge(let text): text
        }
    }
}

public enum TalkEvent: Sendable, Equatable {
    case tapTalk(reachable: Bool, micAllowed: Bool)
    case stop
    case recordingEnded(hadAudio: Bool)
    case reply(text: String, hasAudio: Bool, fallback: Bool)
    case audioFailed
    case audioFinished
    case timeoutFromPhone
    case interrupted(reason: String)
    case tick
    /// "Tap to replay audio" (watch-screens): her last reply plays again. `fallback`: with the system voice.
    case replay(text: String, fallback: Bool)
    /// A typed line went to the iPhone as `text_request` (the mic-denied fallback): wait for her like a spoken turn.
    case typedSent
}

public struct TalkMachine: Sendable {
    public static let maxListen: TimeInterval = AudioFormat.maxRecordSeconds
    public static let slowAfter: TimeInterval = 10
    /// After this long with no reply at all, give up and offer Retry (spec 22.5 "Reply timeout").
    public static let giveUpAfter: TimeInterval = 30

    public private(set) var state: TalkState = .idle

    public init() {}

    /// Applies an event at time `now`. Returns true when the recorder must stop (15 s cap or Stop).
    @discardableResult
    public mutating func handle(_ event: TalkEvent, now: TimeInterval) -> Bool {
        switch (state, event) {
        case (_, .tapTalk(let reachable, let micAllowed)):
            if !reachable { state = .failed(.iPhoneNotReachable); return false }
            if !micAllowed { state = .failed(.micDenied); return false }
            state = .listening(startedAt: now)
        case (.listening, .stop):
            state = .idle
            return true
        case (.listening, .recordingEnded(let hadAudio)):
            state = hadAudio ? .thinking(since: now, slow: false) : .failed(.didNotHear)
        case (.listening(let started), .tick) where now - started >= Self.maxListen:
            state = .thinking(since: now, slow: false)
            return true
        case (.thinking(let since, _), .tick):
            if now - since >= Self.giveUpAfter { state = .failed(.tooSlow) }
            else if now - since >= Self.slowAfter { state = .thinking(since: since, slow: true) }
        case (.thinking, .reply(let text, let hasAudio, let fallback)):
            // No audio from the Bridge: speak the text with the system voice (spec 4.6 fallback), never stay silent.
            state = .speaking(text: text, fallback: fallback || !hasAudio)
        case (.thinking, .timeoutFromPhone):
            state = .failed(.didNotHear)
        case (.speaking(let text, _), .audioFailed):
            state = .replayOffered(text: text)
        case (.speaking, .audioFinished), (.speaking, .stop), (.replayOffered, .stop), (.failed, .stop), (.paused, .stop):
            state = .idle
        case (.speaking, .interrupted(let reason)):
            state = .paused(reason: reason)
        case (.idle, .replay(let text, let fallback)), (.replayOffered, .replay(let text, let fallback)),
             (.failed, .replay(let text, let fallback)), (.paused, .replay(let text, let fallback)):
            state = .speaking(text: text, fallback: fallback)
        case (.idle, .typedSent), (.replayOffered, .typedSent), (.failed, .typedSent), (.paused, .typedSent):
            state = .thinking(since: now, slow: false)
        default:
            break
        }
        return false
    }
}
