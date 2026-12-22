import Foundation

// Mirrors of the Bridge's schemas (amika-watch-bridge/bridge/schemas.py, spec 25.4).
// JSON keys are spelled out so a rename on either side fails the contract tests (Tests/.../Fixtures).

public enum Urgency: String, Codable, Sendable, CaseIterable {
    case needsReply = "NEEDS_REPLY"
    case waiting = "WAITING"
    case done = "DONE"
    /// D-53: the message reads like orders to an AI (a prompt-injection attempt). Listed under a warning; never
    /// counted as needing a reply, never an alert haptic, never read aloud.
    case suspicious = "SUSPICIOUS"

    /// A status this app does not know is shown as WAITING (D-53): a newer Bridge's new status must never count as
    /// "needs you", buzz or be spoken. (The Bridge itself applies spec 4.9's "if unsure, NEEDS_REPLY".)
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Urgency(wire: raw)
    }

    /// The status for a raw value from the Bridge or the Watch link; unknown or missing reads as WAITING (D-53).
    public init(wire raw: String?) {
        self = raw.flatMap(Urgency.init(rawValue:)) ?? .waiting
    }

    /// Sort rank: NEEDS_REPLY first, then WAITING, SUSPICIOUS, DONE (the Bridge's order).
    public var rank: Int {
        switch self {
        case .needsReply: 0
        case .waiting: 1
        case .suspicious: 2
        case .done: 3
        }
    }
}

public enum MessageSource: String, Codable, Sendable, CaseIterable {
    case gmail, outlook
}

public struct TalkContext: Codable, Sendable, Equatable {
    public var time: String
    public var timezone: String
    public var device: String
    public var heartRate: Int?
    public var workoutActive: Bool
    public var workoutType: String?
    public var stepsToday: Int?
    public var locationCity: String?
    public var lastLookDescription: String?
    public var digestSummary: String?
    public var quietHours: Bool

    enum CodingKeys: String, CodingKey {
        case time, timezone, device
        case heartRate = "heart_rate", workoutActive = "workout_active", workoutType = "workout_type"
        case stepsToday = "steps_today", locationCity = "location_city"
        case lastLookDescription = "last_look_description", digestSummary = "digest_summary", quietHours = "quiet_hours"
    }

    public init(time: String, timezone: String = "America/New_York", device: String = "watch", heartRate: Int? = nil,
                workoutActive: Bool = false, workoutType: String? = nil, stepsToday: Int? = nil, locationCity: String? = nil,
                lastLookDescription: String? = nil, digestSummary: String? = nil, quietHours: Bool = false) {
        self.time = time
        self.timezone = timezone
        self.device = device
        self.heartRate = heartRate
        self.workoutActive = workoutActive
        self.workoutType = workoutType
        self.stepsToday = stepsToday
        self.locationCity = locationCity
        self.lastLookDescription = lastLookDescription
        self.digestSummary = digestSummary
        self.quietHours = quietHours
    }
}

public struct TalkRequest: Codable, Sendable, Equatable {
    public var userId: String
    public var sessionId: String
    public var text: String
    public var context: TalkContext

    enum CodingKeys: String, CodingKey {
        case userId = "user_id", sessionId = "session_id", text, context
    }

    public init(userId: String = "main", sessionId: String, text: String, context: TalkContext) {
        self.userId = userId
        self.sessionId = sessionId
        self.text = text
        self.context = context
    }
}

public struct TalkResponse: Codable, Sendable, Equatable {
    public var text: String
    public var audioBase64: String?
    public var audioFormat: String
    public var avatarState: String
    public var fallback: Bool
    public var error: String
    /// One of OpenAmika's 69 emotion keys (e.g. "casual_happy"), "" when unknown (spec 4.6). `avatarState` is derived
    /// from it for the Watch; the iPhone's Live2D can use the key itself.
    public var emotion: String
    /// Crisis care (D-31): present when the crisis card goes beside this reply (Crisis.swift). Additive: absent or
    /// null from a Bridge without it.
    public var care: CareNotice? = nil
    /// Wrist part 4: "remind me at 4pm to stretch" (Wrist.swift TalkReminder). Absent from a Bridge without it.
    public var reminder: TalkReminder? = nil

    enum CodingKeys: String, CodingKey {
        case text, audioBase64 = "audio_base64", audioFormat = "audio_format", avatarState = "avatar_state", fallback, error
        case emotion, care, reminder
    }

    public init(text: String, audioBase64: String? = nil, audioFormat: String = "pcm16_24k_mono",
                avatarState: String = "talking", fallback: Bool = false, error: String = "", emotion: String = "") {
        self.text = text
        self.audioBase64 = audioBase64
        self.audioFormat = audioFormat
        self.avatarState = avatarState
        self.fallback = fallback
        self.error = error
        self.emotion = emotion
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decode(String.self, forKey: .text)
        audioBase64 = try c.decodeIfPresent(String.self, forKey: .audioBase64)
        audioFormat = try c.decodeIfPresent(String.self, forKey: .audioFormat) ?? "pcm16_24k_mono"
        avatarState = try c.decodeIfPresent(String.self, forKey: .avatarState) ?? "talking"
        fallback = try c.decodeIfPresent(Bool.self, forKey: .fallback) ?? false
        error = try c.decodeIfPresent(String.self, forKey: .error) ?? ""
        emotion = try c.decodeIfPresent(String.self, forKey: .emotion) ?? ""
        // A malformed `care` never costs the user her reply; an unreadable one is dropped (CareNotice drops unknown
        // categories itself, so a newer Bridge's extra category still shows the card).
        care = (try? c.decodeIfPresent(CareNotice.self, forKey: .care)) ?? nil
        reminder = (try? c.decodeIfPresent(TalkReminder.self, forKey: .reminder)) ?? nil
    }

    /// The PCM bytes of her voice, if the Bridge sent any.
    public var audio: Data? { audioBase64.flatMap { Data(base64Encoded: $0) } }
}

/// One whole utterance from the Watch, reassembled by the iPhone (spec 5.2 POST /audio).
public struct AudioRequest: Codable, Sendable, Equatable {
    public var sessionId: String
    public var audioBase64: String
    public var audioFormat: String
    public var context: TalkContext
    /// Listen-ahead (`SpeculativeTurn`): his clip at a short pause, held by the Bridge until POST /talk/confirm. Left
    /// out (nil) on an ordinary turn, as the Bridge's examples and older apps have it.
    public var provisional: Bool?

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id", audioBase64 = "audio_base64", audioFormat = "audio_format", context, provisional
    }

    /// `sampleRate`: the rate the PCM was recorded at; 16 kHz from this build's Watch and iPhone (D-47).
    public init(sessionId: String, pcm: Data, context: TalkContext, sampleRate: Int = AudioFormat.uploadSampleRate,
                provisional: Bool = false) {
        self.sessionId = sessionId
        self.audioBase64 = pcm.base64EncodedString()
        self.audioFormat = AudioFormat.pcmFormatName(sampleRate: sampleRate)
        self.context = context
        self.provisional = provisional ? true : nil
    }

    /// The rate `audioFormat` says (24 kHz for the older "pcm16_24k_mono").
    public var sampleRate: Int? { AudioFormat.sampleRate(ofFormatName: audioFormat) }
}

/// Her reply to an utterance, plus what the Bridge heard.
public struct AudioResponse: Decodable, Sendable, Equatable {
    public var reply: TalkResponse
    public var transcript: String

    enum CodingKeys: String, CodingKey { case transcript }

    public init(reply: TalkResponse, transcript: String) {
        self.reply = reply
        self.transcript = transcript
    }

    public init(from decoder: Decoder) throws {
        reply = try TalkResponse(from: decoder)
        transcript = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(String.self, forKey: .transcript) ?? ""
    }
}

public struct DigestItem: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var senderName: String
    public var senderEmail: String
    public var subject: String
    public var snippet: String
    public var urgency: Urgency
    public var urgencyReason: String
    public var suggestedReply: String?
    public var receivedAt: String
    public var source: MessageSource
    /// M5: spec 4.9's high/medium/low (25.4's `urgency` already holds the status). Missing -> low.
    public var priority: Priority
    /// Spec 16.6: paperclip badge. The Bridge never downloads the attachment.
    public var hasAttachment: Bool
    /// Spec 16.6: Outlook calendar invite badge. Never auto-accepted.
    public var isInvite: Bool
    /// D-59: false when the user has never written to this sender. The Bridge then sends no suggested reply and
    /// leaves the subject out of the line she speaks. Missing (an older Bridge, the mock digest) -> true.
    public var senderKnown: Bool

    enum CodingKeys: String, CodingKey {
        case id, senderName = "sender_name", senderEmail = "sender_email", subject, snippet, urgency
        case urgencyReason = "urgency_reason", suggestedReply = "suggested_reply", receivedAt = "received_at", source
        case priority, hasAttachment = "has_attachment", isInvite = "is_invite", senderKnown = "sender_known"
    }

    public init(id: String, senderName: String, senderEmail: String, subject: String, snippet: String, urgency: Urgency,
                urgencyReason: String, suggestedReply: String? = nil, receivedAt: String, source: MessageSource,
                priority: Priority = .low, hasAttachment: Bool = false, isInvite: Bool = false, senderKnown: Bool = true) {
        self.id = id
        self.senderName = senderName
        self.senderEmail = senderEmail
        self.subject = subject
        self.snippet = snippet
        self.urgency = urgency
        self.urgencyReason = urgencyReason
        self.suggestedReply = suggestedReply
        self.receivedAt = receivedAt
        self.source = source
        self.priority = priority
        self.hasAttachment = hasAttachment
        self.isInvite = isInvite
        self.senderKnown = senderKnown
    }

    /// An older Bridge (before M5) sends no priority / badges: they read as low / false.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        senderName = try c.decode(String.self, forKey: .senderName)
        senderEmail = try c.decode(String.self, forKey: .senderEmail)
        subject = try c.decode(String.self, forKey: .subject)
        snippet = try c.decode(String.self, forKey: .snippet)
        urgency = try c.decode(Urgency.self, forKey: .urgency)
        urgencyReason = try c.decode(String.self, forKey: .urgencyReason)
        suggestedReply = try c.decodeIfPresent(String.self, forKey: .suggestedReply)
        receivedAt = try c.decode(String.self, forKey: .receivedAt)
        source = try c.decode(MessageSource.self, forKey: .source)
        priority = try c.decodeIfPresent(Priority.self, forKey: .priority) ?? .low
        hasAttachment = try c.decodeIfPresent(Bool.self, forKey: .hasAttachment) ?? false
        isInvite = try c.decodeIfPresent(Bool.self, forKey: .isInvite) ?? false
        senderKnown = try c.decodeIfPresent(Bool.self, forKey: .senderKnown) ?? true
    }

    /// `received_at` as a Date (ISO 8601 with offset, as the Bridge sends it).
    public var receivedDate: Date? { ISO8601.parse(receivedAt) }
}

public struct DigestResponse: Codable, Sendable, Equatable {
    public var digestId: String
    public var timestamp: String
    public var needsReplyCount: Int
    public var waitingCount: Int
    public var items: [DigestItem]
    public var summary: String
    public var moreCount: Int
    /// M5: per source "connected", "disconnected", "not_connected", "throttled", "error" or "syncing".
    /// Empty from a mock Bridge. See `badges` for what to show.
    public var sourceStatus: [String: String]
    /// bridge-ops (spec 18.4, 24.1): the items grouped in order (needs_reply, waiting, done; calendar later).
    /// Empty from an older Bridge. See `groupedSections` for the items themselves.
    public var sections: [DigestSection]
    /// D-59: NEEDS REPLY messages from senders the user has written to. The alert haptic follows this, so a
    /// stranger's mail alone never taps the wrist. nil from an older Bridge: use `alertingCount`.
    /// Wrist part 5: the next 21:00 summary for the devices to book (Wrist.swift). nil: off, or an older Bridge.
    public var evening: EveningSummary? = nil
    public var alertCount: Int?

    /// What the alert haptic counts: `alertCount`, or `needsReplyCount` when the Bridge sent none.
    public var alertingCount: Int { alertCount ?? needsReplyCount }

    enum CodingKeys: String, CodingKey {
        case digestId = "digest_id", timestamp, needsReplyCount = "needs_reply_count", waitingCount = "waiting_count"
        case items, summary, moreCount = "more_count", sourceStatus = "source_status", sections, alertCount = "alert_count"
        case evening
    }

    public init(digestId: String, timestamp: String, needsReplyCount: Int, waitingCount: Int, items: [DigestItem],
                summary: String, moreCount: Int = 0, sourceStatus: [String: String] = [:], sections: [DigestSection] = [],
                alertCount: Int? = nil) {
        self.alertCount = alertCount
        self.digestId = digestId
        self.timestamp = timestamp
        self.needsReplyCount = needsReplyCount
        self.waitingCount = waitingCount
        self.items = items
        self.summary = summary
        self.moreCount = moreCount
        self.sourceStatus = sourceStatus
        self.sections = sections
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        digestId = try c.decode(String.self, forKey: .digestId)
        timestamp = try c.decode(String.self, forKey: .timestamp)
        needsReplyCount = try c.decode(Int.self, forKey: .needsReplyCount)
        waitingCount = try c.decode(Int.self, forKey: .waitingCount)
        items = try c.decode([DigestItem].self, forKey: .items)
        summary = try c.decode(String.self, forKey: .summary)
        moreCount = try c.decodeIfPresent(Int.self, forKey: .moreCount) ?? 0
        sourceStatus = try c.decodeIfPresent([String: String].self, forKey: .sourceStatus) ?? [:]
        sections = try c.decodeIfPresent([DigestSection].self, forKey: .sections) ?? []
        alertCount = try c.decodeIfPresent(Int.self, forKey: .alertCount)
        evening = (try? c.decodeIfPresent(EveningSummary.self, forKey: .evening)) ?? nil
    }
}

public enum LookSource: String, Codable, Sendable {
    case watchButton = "watch_button", phoneButton = "phone_button", autoLook = "auto_look"
}

public struct LookRequest: Codable, Sendable, Equatable {
    public var userId: String
    public var photoBase64: String?
    public var source: LookSource
    /// Spec 24.1: v1 sends `.single`; `.continuous` (Desk Mode, v2) is refused with 400 "not_in_v1".
    public var mode: LookMode

    enum CodingKeys: String, CodingKey {
        case userId = "user_id", photoBase64 = "photo_base64", source, mode
    }

    public init(userId: String = "main", photoBase64: String?, source: LookSource, mode: LookMode = .single) {
        self.userId = userId
        self.photoBase64 = photoBase64
        self.source = source
        self.mode = mode
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        userId = try c.decodeIfPresent(String.self, forKey: .userId) ?? "main"
        photoBase64 = try c.decodeIfPresent(String.self, forKey: .photoBase64)
        source = try c.decode(LookSource.self, forKey: .source)
        mode = try c.decodeIfPresent(LookMode.self, forKey: .mode) ?? .single
    }
}

public struct LookResponse: Codable, Sendable, Equatable {
    public var description: String
    public var timestamp: String
    public var photoTaken: Bool
    public var photoDeleted: Bool
    public var error: String

    enum CodingKeys: String, CodingKey {
        case description, timestamp, photoTaken = "photo_taken", photoDeleted = "photo_deleted", error
    }

    public init(description: String, timestamp: String, photoTaken: Bool = true, photoDeleted: Bool = true, error: String = "") {
        self.description = description
        self.timestamp = timestamp
        self.photoTaken = photoTaken
        self.photoDeleted = photoDeleted
        self.error = error
    }
}

public struct ReplyRequest: Codable, Sendable, Equatable {
    public var threadId: String
    public var source: MessageSource
    public var text: String
    /// The user's Yes on the Watch (spec 18.3). The Bridge refuses a reply without it.
    public var confirmed: Bool
    /// The token the Bridge gave for exactly this reply (`BridgeClient.reply` fills it in); absent until then.
    public var confirm: String?

    enum CodingKeys: String, CodingKey {
        case threadId = "thread_id", source, text, confirmed, confirm
    }

    public init(threadId: String, source: MessageSource, text: String, confirmed: Bool) {
        self.threadId = threadId
        self.source = source
        self.text = text
        self.confirmed = confirmed
    }
}

public struct ReplyResponse: Codable, Sendable, Equatable {
    public var success: Bool
    public var error: String

    public init(success: Bool, error: String = "") {
        self.success = success
        self.error = error
    }
}

public struct HealthResponse: Codable, Sendable, Equatable {
    public var status: String
    public var openamika: String
    public var gmail: String
    public var outlook: String
    public var serverTime: String
    public var version: String
    /// bridge-ops (spec 17.3, 24.3), nil from an older Bridge or when not known: since when OpenAmika has not
    /// answered, the OpenAmika commit on the PC (short) and whether it is the one the Bridge was built against.
    public var openamikaDownSince: String?
    public var openamikaVersion: String?
    public var openamikaPinned: Bool?

    enum CodingKeys: String, CodingKey {
        case status, openamika, gmail, outlook, serverTime = "server_time", version
        case openamikaDownSince = "openamika_down_since", openamikaVersion = "openamika_version"
        case openamikaPinned = "openamika_pinned"
    }
}

/// Who said a line in the Chat view. Lines from a newer Bridge with another role read as hers.
public enum ChatRole: String, Codable, Sendable {
    case user, amika

    public init(from decoder: Decoder) throws {
        self = ChatRole(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .amika
    }
}

/// One line of the Phone's Chat view (`GET /chat/history`, spec 18.2, 25.3).
public struct ChatTurn: Codable, Sendable, Equatable, Identifiable {
    public var id: Int
    public var sessionId: String
    public var role: ChatRole
    public var text: String
    public var at: String

    enum CodingKeys: String, CodingKey {
        case id, sessionId = "session_id", role, text, at
    }

    public init(id: Int, sessionId: String, role: ChatRole, text: String, at: String) {
        self.id = id
        self.sessionId = sessionId
        self.role = role
        self.text = text
        self.at = at
    }

    public var date: Date? { ISO8601.parse(at) }
}

/// The newest lines, oldest first (the Bridge keeps at most 500).
public struct ChatHistory: Codable, Sendable, Equatable {
    public var turns: [ChatTurn]

    public init(turns: [ChatTurn]) {
        self.turns = turns
    }
}

/// ISO 8601 with a UTC offset and optional fractional seconds, as Python's `isoformat()` writes it.
public enum ISO8601 {
    public static func parse(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: text) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text)
    }

    public static func string(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }
}
