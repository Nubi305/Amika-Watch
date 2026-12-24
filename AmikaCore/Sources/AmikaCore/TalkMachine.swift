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
    /// watch-real: the mic watchdog found no buffers or only silence (MicWatchdog). The cause goes to the Lab.
    case micSilent
    /// watch-alive step 3: the link to the iPhone stayed down in the middle of the turn. `notSent`: none of the
    /// person's words left the Watch; `unknown`: some may have (watch-link's states and words).
    case linkLost(ActionOutcome)
    case bridge(String)

    /// Her answer may still come after this was shown, and is then taken.
    public var answerMayCome: Bool { self == .tooSlow || self == .linkLost(.unknown) }

    /// Spec 16.10 / 22.5 wording.
    public var message: String {
        switch self {
        case .iPhoneNotReachable: "iPhone not connected - check Bluetooth"
        case .watchNotPaired: "Watch not paired - Check iPhone"
        case .micDenied: "Mic not allowed - type instead"
        case .didNotHear: "Couldn't hear you - Try again"
        case .tooSlow: "Amika is taking too long - Try again"
        case .micSilent: "\(MicFault.message) - type instead"
        case .linkLost(let outcome): WatchLinkText.gaveUp(outcome)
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
    /// A paused reply carries on (spec 16.4: resume after the call). The Watch keeps her text while paused.
    case resumed(text: String, fallback: Bool)
    case tick
    /// "Tap to replay audio" (watch-screens): her last reply plays again. `fallback`: with the system voice.
    case replay(text: String, fallback: Bool)
    /// A typed line went to the iPhone as `text_request` (the mic-denied fallback): wait for her like a spoken turn.
    case typedSent
    /// Her voice was queued to play until `playsUntil` (or a chunk came): the stall rule's clock (review B2).
    case audioProgress(playsUntil: TimeInterval)
    /// Her voice started playing (handed to the player) and runs until `playsUntil`. Moves Thinking to Speaking even
    /// when the chunk with her text was lost, so Talk never sits on Thinking while she speaks (re-review N1).
    case audioPlaying(playsUntil: TimeInterval)
    /// v1.5 streaming: part of her reply's text arrived before its end. While Thinking, the give-up (giveUpAfter) counts
    /// from the last part, so a long streamed answer without voice is not cut off as "taking too long".
    case replyProgress
    /// v1.5 streaming: her turn was stopped and its end came from the iPhone (error "interrupted"). Whatever of it had
    /// reached the Watch, the turn ends quietly: Thinking or Speaking goes to idle and nothing is spoken.
    case replyCancelled
    /// watch-real: the Watch app ran again after being suspended (wrist down) while she was thinking. The give-up
    /// counts from now: her answer, if the iPhone has it, is on its way (ReplyParts.swift), and "taking too long" must
    /// not come first.
    case linkResumed
    /// watch-real: her whole reply's text came by transferUserInfo (the Watch was away): it is shown, nothing is
    /// spoken, and the turn ends, from Thinking, Speaking or a "taking too long" the Watch had already shown.
    case wholeTextShown(text: String)
    /// Message E (care-after): a flag took her words back while she answered: `text` stands in their place, said by the
    /// system voice (`spoken`), or shown only.
    case takenBack(text: String, spoken: Bool)
    /// watch-real: the Watch app was relaunched inside a turn it had open (ReplyReceiver.OpenTurn): it waits for the
    /// rest of her reply again, from idle, as a slow Thinking.
    case reopened
    /// The iPhone keeps nothing of the turn waited for, and nothing of it came (ReplyReceiver.phoneGone).
    case nothingKept
    /// watch-real: the mic watchdog tripped while listening (no buffer within 1 s, or 1.5 s of zeros).
    case micFault
    /// watch-alive step 3: words of this turn could not leave the Watch and the link stayed down (TalkUplink).
    case linkLost(ActionOutcome)
    /// review-64: the app was closed while words of a turn were still on the Watch; the next launch says so, once.
    case relaunchedHolding(ActionOutcome)
}

public struct TalkMachine: Sendable, Equatable {
    public static let maxListen: TimeInterval = AudioFormat.maxRecordSeconds
    public static let slowAfter: TimeInterval = 10
    /// After this long with no reply at all, give up and offer Retry (spec 22.5 "Reply timeout"). Longer than the
    /// iPhone's wait for the Bridge (BridgeClient.turnTimeout, 35 s) plus 5 s for the relay, so on a slow Intel Mac the
    /// Bridge's own fallback line reaches the Watch before the Watch gives up (intel-waits; was 30 s, D-41).
    public static let giveUpAfter: TimeInterval = BridgeClient.turnTimeout + 5

    public private(set) var state: TalkState = .idle
    /// watch-alive step 3: the iPhone is not reachable now, so a turn that waited too long is not blamed on her.
    public var iPhoneAway = false
    /// Words of this turn never left the Watch (`linkLost`), so the iPhone cannot have the whole of it.
    private var wordsHeldBack = false
    /// When the voice queued for this turn runs out; nil until a chunk of her voice came (review B2).
    private var audioPlaysUntil: TimeInterval?
    /// After the queued voice ran out, how long Speaking waits for more before it ends (review B2).
    public static let speakingGrace: TimeInterval = 3

    public init() {}

    /// True when Speaking has played everything that came and nothing more came for `speakingGrace`: a reply whose
    /// end was lost. The Watch then ends it as finished (`audioFinished`), so "Speaking..." never stays until Stop.
    /// Never for the system voice (no audio chunks).
    public func audioStalled(at now: TimeInterval) -> Bool {
        guard case .speaking = state, let until = audioPlaysUntil else { return false }
        return now - until >= Self.speakingGrace
    }

    /// Applies an event at time `now`. Returns true when the recorder must stop (15 s cap or Stop).
    @discardableResult
    public mutating func handle(_ event: TalkEvent, now: TimeInterval) -> Bool {
        if case .audioProgress(let until) = event {
            audioPlaysUntil = max(audioPlaysUntil ?? until, until)
            return false
        }
        if case .audioPlaying(let until) = event {
            audioPlaysUntil = max(audioPlaysUntil ?? until, until)
            if case .thinking = state { state = .speaking(text: "", fallback: false) }  // her text follows, or never comes
            if case .failed(let why) = state, why.answerMayCome { state = .speaking(text: "", fallback: false) }  // her answer came late
            return false
        }
        switch (state, event) {
        case (_, .tapTalk(let reachable, let micAllowed)):
            audioPlaysUntil = nil
            wordsHeldBack = false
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
            if now - since >= Self.giveUpAfter { state = .failed(iPhoneAway ? .linkLost(.unknown) : .tooSlow) }
            else if now - since >= Self.slowAfter { state = .thinking(since: since, slow: true) }
        case (.thinking(_, let slow), .replyProgress):
            state = .thinking(since: now, slow: slow)
        case (.idle, .reopened):
            state = .thinking(since: now, slow: true)
        case (.thinking(_, let slow), .linkResumed):
            state = .thinking(since: now, slow: slow)
        case (.failed(let why), .replyProgress) where why.answerMayCome:
            // watch-real: her answer was only late (a lowered wrist): the turn goes on.
            state = .thinking(since: now, slow: true)
        case (.failed(let why), .reply(let text, let hasAudio, let fallback)) where why.answerMayCome:
            state = .speaking(text: text, fallback: fallback || !hasAudio)
            if !hasAudio { audioPlaysUntil = nil }
        case (.thinking, .wholeTextShown), (.speaking, .wholeTextShown):
            state = .idle
        case (.thinking, .takenBack(let text, let spoken)), (.speaking, .takenBack(let text, let spoken)):
            state = spoken ? .speaking(text: text, fallback: false) : .idle
            audioPlaysUntil = nil  // her voice's stall clock is over: the system voice ends the line
        case (.failed(let why), .wholeTextShown) where why.answerMayCome:
            state = .idle
        case (.idle, .relaunchedHolding(let outcome)):
            state = .failed(.linkLost(outcome))
        case (.listening, .linkLost(let outcome)):
            wordsHeldBack = true
            state = .failed(.linkLost(outcome))
            return true
        case (.thinking, .linkLost(let outcome)):
            wordsHeldBack = true
            state = .failed(.linkLost(outcome))
        case (.thinking, .replyCancelled), (.speaking, .replyCancelled):
            state = .idle
        case (.thinking, .stop):
            // Stop while she is still thinking (review r2): the turn is over on the Watch; a late reply does not start
            // Speaking, and no "taking too long" follows giveUpAfter later.
            state = .idle
        case (.thinking, .reply(let text, let hasAudio, let fallback)):
            // No audio from the Bridge: speak the text with the system voice (spec 4.6 fallback), never stay silent.
            state = .speaking(text: text, fallback: fallback || !hasAudio)
            if !hasAudio { audioPlaysUntil = nil }  // the system voice: the stall rule never cuts it
        case (.speaking(let shown, _), .reply(let text, _, let fallback)) where shown.isEmpty:
            // Her voice started before her text came (re-review N1): show the text, keep playing.
            state = .speaking(text: text, fallback: fallback)
        case (.failed(.linkLost(.unknown)), .timeoutFromPhone):
            // review-64: "not sure" is now known. With words held back, the iPhone waited for the rest and answers
            // nothing: not sent. With none held back it may have heard them and has no answer coming (PhonePocket sends
            // the same talk_timeout): that is not "not sent". Both offer Retry.
            state = .failed(wordsHeldBack ? .linkLost(.notSent) : .tooSlow)
        case (.thinking, .timeoutFromPhone):
            state = .failed(.didNotHear)
        case (.thinking, .nothingKept):
            state = .failed(.tooSlow)  // offers Talk again at once, and her answer is taken if it comes after all
        case (.listening, .micFault):
            state = .failed(.micSilent)
            return true
        case (.listening, .timeoutFromPhone):
            // The iPhone heard nothing of this turn for 5 s (spec 22.3; audit 22.3-u6): stop the mic, say so now.
            state = .failed(.didNotHear)
            return true
        case (.speaking(let text, _), .audioFailed):
            state = .replayOffered(text: text)
        case (.speaking, .audioFinished), (.speaking, .stop), (.replayOffered, .stop), (.failed, .stop), (.paused, .stop):
            state = .idle
        case (.speaking, .interrupted(let reason)):
            state = .paused(reason: reason)
        case (.idle, .replay(let text, let fallback)), (.replayOffered, .replay(let text, let fallback)),
             (.failed, .replay(let text, let fallback)), (.paused, .replay(let text, let fallback)):
            audioPlaysUntil = nil  // the last turn's stall clock must not end a replay; the player ends it
            state = .speaking(text: text, fallback: fallback)
        case (.idle, .typedSent), (.replayOffered, .typedSent), (.failed, .typedSent), (.paused, .typedSent):
            wordsHeldBack = false
            state = .thinking(since: now, slow: false)
        case (.paused, .resumed(let text, let fallback)):
            state = .speaking(text: text, fallback: fallback)
        default:
            break
        }
        return false
    }

    /// `event` ended the turn with no answer to wait for: the person stopped it, the microphone failed, nothing was heard,
    /// or the iPhone keeps nothing of it. The Watch closes it then (ReplyReceiver.close), or the next launch waits for it
    /// again and a tap on Talk does nothing for `giveUpAfter` or more (F-crash-storm-83824).
    public static func closesTurn(_ event: TalkEvent, from before: TalkState, to after: TalkState) -> Bool {
        switch event {
        case .stop: true
        case .micFault, .recordingEnded, .timeoutFromPhone, .nothingKept, .linkLost:
            if before != after, case .failed(let why) = after { why == .tooSlow ? event == .nothingKept : !why.answerMayCome } else { false }
        default: false
        }
    }

    /// True only for the .audioFinished that ends her reply: a repeated one (barge-in stop, a late player callback)
    /// arrives while already idle and must not count, or Voice Chat would start listening twice.
    public static func replyEnded(by event: TalkEvent, from before: TalkState) -> Bool {
        guard event == .audioFinished, case .speaking = before else { return false }
        return true
    }
}
