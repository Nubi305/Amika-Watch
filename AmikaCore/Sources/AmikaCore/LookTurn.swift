import Foundation

// MARK: - A Look as her turn (docs/LOOK.md)

/// How long a Look may take, from the Watch's tap to her first sentence. The Bridge gives her VISION_TIMEOUT_S
/// (10 s by default, as amika-watch-bridge/.env.example; setup-mac.sh sets more on an Intel Mac, where gemma3:4b looks
/// at a photo on the processor). The Watch does not know which Mac answers, so its deadline is past the longest
/// Bridge wait of every tier, with room for the camera, the upload and the relay (`margin`).
///
/// Two clocks on the Watch: until the iPhone says it is looking (`isLooking`), only `phoneAnswer` (the iPhone did not
/// answer at all: "is it locked?"); once it has, `watchDeadline`, during which the Watch says "still looking", never
/// "is it locked?". amika-watch-bridge/tests/test_look_timing.py reads these numbers against the Bridge's.
public enum LookTiming {
    /// Where the Bridge runs, as far as a Look's wait goes.
    public enum Tier: String, CaseIterable, Sendable {
        /// A Mac with Apple silicon (Metal) or a PC with a GPU: the Bridge's default.
        case fast
        /// An Intel Mac: her model looks on the processor (setup-mac.sh's VISION_TIMEOUT_INTEL).
        case intelMac
    }

    /// The Bridge's VISION_TIMEOUT_S per tier.
    public static func bridgeTimeout(_ tier: Tier) -> TimeInterval {
        switch tier {
        case .fast: 10
        case .intelMac: 120
        }
    }

    /// The iPhone's part after the Bridge gave up or answered: the photo, its upload, the relay of her first sentence.
    public static let margin: TimeInterval = 15

    /// Until the iPhone says it is looking: a locked or absent iPhone (spec 16.5, the Watch's old 10 s).
    public static let phoneAnswer: TimeInterval = 10

    /// The Watch's deadline for a Look the iPhone is working on: past every tier's Bridge wait.
    public static var watchDeadline: TimeInterval {
        (Tier.allCases.map(bridgeTimeout).max() ?? 10) + margin
    }

    /// The deadline that applies now: `phoneAnswer` until the iPhone has said it is looking.
    public static func deadline(phoneIsLooking: Bool) -> TimeInterval {
        phoneIsLooking ? watchDeadline : phoneAnswer
    }

    /// Her line while she looks (the Bridge's STILL_LOOKING, bridge/look_words.py): honest, never "is it locked?".
    public static let stillLooking = "Still looking... give me a moment."

    /// The Watch's line when the iPhone was looking but no words came by `watchDeadline` (the Bridge's LOOK_TOO_SLOW).
    public static let tooSlow = "I couldn't get a good look in time. Try again?"

    /// The note the iPhone sends the Watch as soon as it has the photo: not an answer, a sign of life.
    public static let lookingError = "looking"

    public static func lookingNote(id: String, at timestamp: TimeInterval) -> LookAnswer {
        LookAnswer(id: id, description: stillLooking, timestamp: timestamp, photoTaken: true, error: lookingError)
    }

    public static func isLooking(_ answer: LookAnswer) -> Bool { answer.error == lookingError }

    /// The note that ends a Look that went out as her turn (talk_reply messages with the Look's id): the Watch shows
    /// her words and says nothing more (her voice already did, or the iPhone's on the charger).
    public static let answeredAsTurnError = "answered_as_turn"

    public static func isAnsweredAsTurn(_ answer: LookAnswer) -> Bool { answer.error == answeredAsTurnError }
}

/// Her first sound on a Look (docs/LOOK.md): once the iPhone has the photo, one of her own short clips ("Hmm.",
/// "Okay.", docs/PRESENCE.md) on the device that will say her answer, so a slow look (an Intel Mac: about a minute) is
/// not a silent one. The presence rules that still apply: the Presence switch, Voice, haptics only, quiet hours, and
/// never the same clip twice running. Not "Mm." (a spoken turn's) or "Let me think." (she is looking, not thinking).
public enum LookPresence {
    public static let clips: [PresenceClipID] = [.hmm, .okay]

    public static func choose(settings s: AmikaSettings, now: Date, calendar: Calendar, speaksHere: Bool,
                              available: Set<PresenceClipID>, last: PresenceClipID?,
                              pick: ((Int) -> Int)? = nil) -> PresenceClipID? {
        guard s.presence, speaksHere, s.voice, !s.hapticsOnly, !s.quietHours.contains(now, calendar: calendar) else { return nil }
        let allowed = clips.filter { available.contains($0) && $0 != last }
        guard !allowed.isEmpty else { return nil }
        return allowed[pick.map { min(max($0(allowed.count), 0), allowed.count - 1) } ?? 0]
    }
}

/// Who says her Look answer: the same rule as a Talk's (D-57, `TalkVoice`). A Look asked on the Watch is spoken on the
/// Watch, unless the Watch is on its charger; a Look asked on the iPhone is said on the iPhone. Never with Voice off or
/// in quiet hours.
public enum LookVoice {
    public static func phoneSpeaks(source: LookSource, turnCharging: Bool?, lastReport: WatchStateReport?,
                                   settings: AmikaSettings, now: Date, calendar: Calendar) -> Bool {
        TalkVoice.phoneSpeaks(origin: origin(of: source), turnCharging: turnCharging, lastReport: lastReport,
                              settings: settings, now: now, calendar: calendar)
    }

    public static func origin(of source: LookSource) -> TurnOrigin {
        source == .phoneButton ? .phone : .watch
    }
}

/// POST /look/stream (docs/LOOK.md): the photo and the Talk session it belongs to, answered as /talk/stream answers.
public struct LookStreamRequest: Codable, Sendable, Equatable {
    public var userId: String
    public var photoBase64: String
    public var source: LookSource
    public var mode: LookMode
    public var sessionId: String
    public var context: TalkContext

    enum CodingKeys: String, CodingKey {
        case userId = "user_id", photoBase64 = "photo_base64", source, mode, sessionId = "session_id", context
    }

    public init(userId: String = "main", photoBase64: String, source: LookSource, sessionId: String, context: TalkContext) {
        self.userId = userId
        self.photoBase64 = photoBase64
        self.source = source
        self.mode = .single
        self.sessionId = sessionId
        self.context = context
    }
}

public extension BridgeClient {
    /// A Look as her turn: the events of `talkStream` (her words, her voice per sentence, `done`), plus a `look` event
    /// the parser skips. A slow look says "still looking" in a `status` event; past the Bridge's VISION_TIMEOUT_S, an
    /// `error` event `look_timeout` with her fallback line.
    func lookStream(_ request: LookStreamRequest) -> AsyncThrowingStream<StreamEvent, Error> {
        streamedEvents("look/stream") { try JSONEncoder().encode(request) }
    }
}
