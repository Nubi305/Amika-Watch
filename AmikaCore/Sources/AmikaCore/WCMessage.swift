import Foundation

// Watch <-> iPhone messages over WatchConnectivity (spec 22.2). `[String: Any]` dictionaries with the exact keys
// of 22.2; every message has `type`, `id`, `timestamp` and `protocol_version`. Message kinds 22.2 leaves out
// (digest_request, reply_request, ...) follow the same style (docs/DECISIONS.md D-13).
// A newer protocol_version or an unknown type decodes to `.unknown` and is ignored, never a crash.

public let wcProtocolVersion = 1
public let wcMaxChunkBytes = 9_600  // spec 22.3: 9,600-byte chunks, under the 10 KB sendMessage limit

public enum WCMessage: Sendable, Equatable {
    case talkRequest(TalkChunk)
    case textRequest(TextRequest)
    case talkReply(TalkReplyChunk)
    case lookRequest(LookAsk)
    case lookReply(LookAnswer)
    case digestRequest(id: String, timestamp: TimeInterval)
    case digestPush(DigestPush)
    case settings(SettingsSync)
    case replyRequest(ReplyAsk)
    case replyResult(ReplyResult)
    case chunkMissing(id: String, missingIndex: Int, timestamp: TimeInterval)
    case talkTimeout(id: String, timestamp: TimeInterval)
    /// Stop for turn `id`. From the Watch, `heardWords`: how many of her words had begun to play there by then (the
    /// optional `heard_words` key, round 10; WatchHeardWords). Nil: an older Watch, or one that cannot tell (the iPhone
    /// then keeps only her first sentence). From the iPhone it is never sent.
    case talkInterrupted(id: String, timestamp: TimeInterval, heardWords: Int? = nil)
    /// The Watch opened a turn (sent as recording starts), so the iPhone's "no chunk within 5 s" clock runs even when
    /// every chunk is lost (spec 22.3; audit 22.3-u6). Additive: an older iPhone ignores it.
    case talkStart(id: String, sessionId: String, timestamp: TimeInterval)
    case healthUpdate(HealthUpdate)
    case bridgeStatus(BridgeStatus)
    /// Always Listening (D-007): wake_snippet, wake_result, listening_status (WakeWord.swift).
    case listening(ListeningMessage)
    case sendToPhone(PhoneHandoff)
    case quickIdea(QuickIdea)
    case quickIdeaAck(id: String, timestamp: TimeInterval)
    /// watch-alone (review-69): a crisis flag the Watch raised by itself, and the iPhone's "I have it".
    case careFlag(WatchCareFlag)
    case careFlagAck(id: String, timestamp: TimeInterval)
    /// iPhone -> Watch: Delete All My Amika Data (spec 20.2, RT-13): forget the cached digest, the last line and
    /// every other store the Watch keeps (DeleteAll.swift).
    case deleteAll(id: String, timestamp: TimeInterval)
    /// iPhone -> Watch: speech has ended in this Talk turn's audio (VoiceCapture.swift PhoneSpeechEnd).
    case speechEnded(id: String, timestamp: TimeInterval)
    /// voice-turns (review-53 MUST 1): the iPhone judges this turn's end by meaning (Smart Turn ready), so the Watch's
    /// own end for it waits TurnEnd.silenceCap; without this message the Watch keeps VoiceActivity.silenceToEnd.
    case turnJudged(id: String, timestamp: TimeInterval)
    /// review-53 option (c) (ThoughtEnd): the words heard at this pause stop mid-thought, so the Watch holds the pause
    /// now under way to 2.0 s; voice since, or no such message, leaves its 1.5 s.
    case pauseHeld(id: String, timestamp: TimeInterval)
    // v1.5 approvals and helper jobs (Approvals.swift)
    case approvalsRequest(id: String, timestamp: TimeInterval)
    case approvalsPush(ApprovalsPush)
    case approvalDecision(ApprovalDecisionAsk)
    case jobStop(JobStopAsk)
    case actionResult(ActionResultPush)
    case momentRequest(MomentAsk)  // heart & rituals (Moments.swift)
    case momentPush(MomentPush)
    case threadAction(ThreadActionAsk)  // watch-screens: Mark Done, Open on iPhone (WatchScreens.swift)
    case threadActionResult(ThreadActionResult)
    /// docs/CONTEXT.md: the next events for the Watch's next-event complication (iPhone -> Watch).
    case calendarPush(CalendarPush)
    /// Wrist part 4: iPhone -> Watch, a reminder to book as a local notification (Wrist.swift).
    case reminderSet(ReminderPush)
    /// ways-in: an errand recorded on the Watch, answered by the iPhone (WristErrand.swift).
    case errandResult(ErrandResultPush)
    /// watch-real: a reply's numbered parts, asked for again or confirmed (ReplyParts.swift).
    case replyLink(ReplyLinkMessage)
    /// needs-you (NeedsYouLink.swift): additive; an older build reads these as `.unknown` and ignores them.
    case needsYou(NeedsYouMessage)
    /// her-messages step 4: the "She sent" log on the Watch, and its one-tap pause (HerMessagesSentLog.swift).
    case herSent(HerSentMessage)
    /// Round 3, habits (HabitsLink.swift): additive; an older build reads these as `.unknown` and ignores them.
    case habits(HabitsMessage)
    /// reach (ReachLink.swift): additive; a call, a text or a route asked from the Watch, for the Watch to ask them.
    case reach(ReachLinkMessage)
    case unknown(type: String)

    public var type: String {
        switch self {
        case .talkRequest: "talk_request"
        case .textRequest: "text_request"
        case .talkReply: "talk_reply"
        case .lookRequest: "look_request"
        case .lookReply: "look_reply"
        case .digestRequest: "digest_request"
        case .digestPush: "digest_push"
        case .settings: "settings"
        case .replyRequest: "reply_request"
        case .replyResult: "reply_result"
        case .chunkMissing: "chunk_missing"
        case .talkTimeout: "talk_timeout"
        case .talkInterrupted: "talk_interrupted"
        case .talkStart: "talk_start"
        case .healthUpdate: "health_update"
        case .bridgeStatus: "bridge_status"
        case .listening(let m): m.type
        case .sendToPhone: "send_to_phone"
        case .quickIdea: "quick_idea"
        case .quickIdeaAck: "quick_idea_ack"
        case .careFlag: "care_flag"
        case .careFlagAck: "care_flag_ack"
        case .deleteAll: "delete_all"
        case .speechEnded: "speech_ended"
        case .turnJudged: "turn_judged"
        case .pauseHeld: "pause_held"
        case .approvalsRequest: "approvals_request"
        case .approvalsPush: "approvals_push"
        case .approvalDecision: "approval_decision"
        case .jobStop: "job_stop"
        case .actionResult: "action_result"
        case .momentRequest: "moment_request"
        case .momentPush: "moment_push"
        case .threadAction: "thread_action"
        case .threadActionResult: "thread_action_result"
        case .calendarPush: "calendar_push"
        case .reminderSet: ReminderPush.type
        case .errandResult: ErrandResultPush.type
        case .replyLink(let m): m.type
        case .needsYou(let m): m.type
        case .herSent(let m): m.type
        case .habits(let m): m.type
        case .reach(let m): m.type
        case .unknown(let type): type
        }
    }
}

// MARK: - payloads

public struct TalkChunk: Sendable, Equatable {
    public var id: String
    public var sessionId: String
    public var audioData: Data
    public var chunkIndex: Int
    public var totalChunks: Int  // -1 while streaming
    public var isFinal: Bool
    public var timestamp: TimeInterval
    public var context: WatchContext
    /// v1.5 streaming: the optional `streams` key, false when absent. True: this Watch plays a reply whose text and
    /// voice arrive in parts before `text_is_final` (docs/V15_DESIGN.md 1a); the iPhone then relays the stream.
    public var streams = false
    /// The mic's rate, sent as `audio_format` (D-47: 16 kHz). A chunk from an older Watch says 24 kHz or nothing (= 24 kHz).
    public var sampleRate: Int
    /// watch-real for talk-flow: the optional `wake_id`, only on chunk_index 0 of a turn the wake phrase started. Its
    /// value is the WakeResult id that started it (the Watch's snippet id for `.verified`, the iPhone's result id for
    /// `.remoteWake`). nil when absent, empty, or not a string.
    public var wakeId: String?

    public init(id: String, sessionId: String, audioData: Data, chunkIndex: Int, totalChunks: Int, isFinal: Bool,
                timestamp: TimeInterval, context: WatchContext, sampleRate: Int = AudioFormat.uploadSampleRate) {
        self.id = id
        self.sessionId = sessionId
        self.audioData = audioData
        self.chunkIndex = chunkIndex
        self.totalChunks = totalChunks
        self.isFinal = isFinal
        self.timestamp = timestamp
        self.context = context
        self.sampleRate = sampleRate
    }
}

/// Typed instead of spoken: the mic-denied fallback (spec 16.10, "text input fallback").
public struct TextRequest: Sendable, Equatable {
    public var id: String
    public var sessionId: String
    public var text: String
    public var timestamp: TimeInterval
    public var context: WatchContext
    /// v1.5 streaming: as `TalkChunk.streams`.
    public var streams = false
    /// watch-alone: the Watch did this turn by itself: the iPhone files it, screens it, and never runs or answers it. Key
    /// "done_on_watch", absent on every other turn.
    public var doneOnWatch: WatchDone?
    /// watch-alone (review-69): the Watch flagged these words: the iPhone takes the flag before the turn. Key "care_flag".
    public var flaggedOnWatch: WatchCareFlag?

    public init(id: String, sessionId: String, text: String, timestamp: TimeInterval, context: WatchContext) {
        self.id = id
        self.sessionId = sessionId
        self.text = text
        self.timestamp = timestamp
        self.context = context
    }
}

/// The Watch-side context of 22.2's talk_request.
public struct WatchContext: Sendable, Equatable {
    public var heartRate: Int?
    public var workoutActive: Bool
    public var workoutType: String?
    public var stepsToday: Int?
    public var locationCity: String?
    public var device: String
    /// The Watch is on its charger right now (off the wrist): the iPhone says the reply to this turn (D-57).
    /// Optional key "charging"; nil when absent (an older build): the Watch's last state report decides then.
    public var charging: Bool?

    public init(heartRate: Int? = nil, workoutActive: Bool = false, workoutType: String? = nil, stepsToday: Int? = nil,
                locationCity: String? = nil, device: String = "watch", charging: Bool? = nil) {
        self.charging = charging
        self.heartRate = heartRate
        self.workoutActive = workoutActive
        self.workoutType = workoutType
        self.stepsToday = stepsToday
        self.locationCity = locationCity
        self.device = device
    }
}

public struct TalkReplyChunk: Sendable, Equatable {
    public var id: String
    public var sessionId: String
    public var textChunk: String
    public var textIsFinal: Bool
    public var audioChunk: Data?
    public var audioChunkIndex: Int
    public var audioTotalChunks: Int
    public var audioIsFinal: Bool
    public var avatarState: String
    public var fallback: Bool
    public var error: String
    public var timestamp: TimeInterval
    /// Lite Amika (docs/LITE.md): the optional `mode` key, "full" when absent. Written only for lite replies.
    public var mode: ReplyMode = .full
    /// Crisis care (D-31, Crisis.swift): the optional `care_categories` key, on the chunk with `text_is_final`.
    /// The Watch shows the crisis card beside the reply when it is there. Older apps ignore the key.
    public var care: CareNotice? = nil
    /// Voice at :00 (docs/VOICE.md): the iPhone is saying this reply itself (the Watch is on its charger or gone quiet,
    /// spec 13.8), so the Watch shows the text and does not play it. Optional key "spoken_on_phone", false when absent.
    public var spokenOnPhone: Bool = false
    /// Lite Amika's lip-sync (LipSync.frames, one byte per 25 ms of the audio), on the first chunk only. Optional
    /// `mouth` key; absent: the mouth flaps as before.
    public var mouth: LipSync?
    /// Round 10: on the audio chunk that begins one of her sentences, that sentence's words (BrainHeard.words), so the
    /// Watch can tell the iPhone at a Stop how many words had begun to play (`heard_words`). Optional key
    /// "sentence_words"; absent (an older iPhone, a chunk inside a sentence): nil.
    public var sentenceWords: Int?
    /// talk-flow item 2 (StopEnding): on the stopped turn's one message, which stop phrase took it, "stop_voice" or
    /// "end_talk" (StopPhrase.Outcome). Optional key "stop_phrase"; absent (any other turn, an older iPhone): nil.
    public var stopPhrase: StopPhrase.Outcome?
    /// watch-real (ReplyParts.swift): this message's number among the turn's reply parts, text and voice alike, from 0.
    /// Optional key "part"; absent (an older iPhone): nil, and the Watch takes the part as before.
    public var part: Int?
    /// watch-real: this is the turn's last part (key "last_part"). The Watch confirms through it.
    public var lastPart = false
    /// watch-real: `textChunk` holds her whole reply's text, sent by transferUserInfo when the Watch was not reachable
    /// (key "whole_text"). The Watch shows it as her whole text; it ends the turn only when no part can still come
    /// (ReplyReceiver).
    public var wholeText = false
    /// watch-real: this part's voice was not resent (older than ReplyLedger.voiceMaxAge, already played before a
    /// relaunch, or not kept): `audioChunk` is empty and only holds its place (key "voice_dropped").
    public var voiceDropped = false
    /// crisis-late (D-67001): a crisis flag reached this turn after her reply went out (key "late_flag"). `textChunk`
    /// is her fixed line in place of what she said, `care` the card: the Watch takes it after the turn is over, and
    /// for a recent turn while another is on screen (ReplyReceiver.Step.late). Absent: false.
    public var lateFlag = false

    public init(id: String, sessionId: String, textChunk: String, textIsFinal: Bool, audioChunk: Data?, audioChunkIndex: Int,
                audioTotalChunks: Int, audioIsFinal: Bool, avatarState: String, fallback: Bool, error: String, timestamp: TimeInterval) {
        self.id = id
        self.sessionId = sessionId
        self.textChunk = textChunk
        self.textIsFinal = textIsFinal
        self.audioChunk = audioChunk
        self.audioChunkIndex = audioChunkIndex
        self.audioTotalChunks = audioTotalChunks
        self.audioIsFinal = audioIsFinal
        self.avatarState = avatarState
        self.fallback = fallback
        self.error = error
        self.timestamp = timestamp
    }
}

public enum CameraSide: String, Sendable, Equatable {
    case back, front
}

public struct LookAsk: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var source: LookSource
    /// Not in 22.2; from 5.1's LOOK_REQUEST. Front only when the user said "Look at me" (spec 16.5).
    public var camera: CameraSide

    public init(id: String, timestamp: TimeInterval, source: LookSource, camera: CameraSide = .back) {
        self.id = id
        self.timestamp = timestamp
        self.source = source
        self.camera = camera
    }
}

public struct LookAnswer: Sendable, Equatable {
    public var id: String
    public var description: String
    public var timestamp: TimeInterval
    public var photoTaken: Bool
    public var error: String

    public init(id: String, description: String, timestamp: TimeInterval, photoTaken: Bool, error: String) {
        self.id = id
        self.description = description
        self.timestamp = timestamp
        self.photoTaken = photoTaken
        self.error = error
    }
}

public struct DigestPush: Sendable, Equatable {
    public var id: String
    public var digestId: String
    public var timestamp: TimeInterval
    public var needsReplyCount: Int
    public var waitingCount: Int
    public var items: [DigestItem]
    public var summary: String
    public var moreCount: Int
    /// D-59: see `DigestResponse.alertCount`. nil from an older iPhone app or Bridge.
    public var alertCount: Int?
    /// Wrist part 5: the next summary to book (seconds since 1970) and its words. nil: none to ring.
    public var eveningAt: TimeInterval? = nil
    public var eveningText: String? = nil
    /// mail-truth: the Bridge's per-source status ("connected", "disconnected", "not_connected", ...), so an expired
    /// Gmail token shows "Gmail disconnected" on the Watch rather than "All caught up". Empty from an older iPhone.
    public var sourceStatus: [String: String]

    /// What the alert haptic counts: `alertCount`, or `needsReplyCount` when none was sent.
    public var alertingCount: Int { alertCount ?? needsReplyCount }

    public init(id: String, digestId: String, timestamp: TimeInterval, needsReplyCount: Int, waitingCount: Int,
                items: [DigestItem], summary: String, moreCount: Int, alertCount: Int? = nil,
                sourceStatus: [String: String] = [:]) {
        self.alertCount = alertCount
        self.sourceStatus = sourceStatus
        self.id = id
        self.digestId = digestId
        self.timestamp = timestamp
        self.needsReplyCount = needsReplyCount
        self.waitingCount = waitingCount
        self.items = items
        self.summary = summary
        self.moreCount = moreCount
    }

    /// The Watch's copy: at most 10 items, snippets only, each at most 120 characters (spec 2.7, 4.9, 16.6).
    public init(id: String, digest: DigestResponse, timestamp: TimeInterval) {
        let items = digest.items.prefix(10).map { item -> DigestItem in
            var cut = item
            cut.snippet = Self.watchSnippet(item.snippet)
            return cut
        }
        self.init(id: id, digestId: digest.digestId, timestamp: timestamp, needsReplyCount: digest.needsReplyCount,
                  waitingCount: digest.waitingCount, items: items, summary: digest.summary,
                  moreCount: digest.moreCount + max(0, digest.items.count - 10), alertCount: digest.alertCount,
                  sourceStatus: digest.sourceStatus)
        if let evening = digest.evening, let at = evening.fireDate {
            eveningAt = at.timeIntervalSince1970
            eveningText = evening.text
        }
    }

    /// Spec 16.6: "Do NOT include full body on Watch, only snippet 120 chars." The Bridge sends up to 200 (25.4).
    public static let watchSnippetMax = 120

    /// At most `watchSnippetMax` characters (grapheme clusters, so an emoji is never split), ending in "…" when cut.
    public static func watchSnippet(_ text: String) -> String {
        guard text.count > watchSnippetMax else { return text }
        return String(text.prefix(watchSnippetMax - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

public struct SettingsSync: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var settings: AmikaSettings
    public var bridgeURL: String
    public var bridgeConnected: Bool
    /// watch-alone: this iPhone files a turn the Watch marked as done and never runs it, and AGENT.md lets a timer run
    /// unasked. Key "files_watch_timers"; an older iPhone app never sends it: false, and the Watch starts nothing alone.
    public var filesWatchTimers = false

    public init(id: String, timestamp: TimeInterval, settings: AmikaSettings, bridgeURL: String, bridgeConnected: Bool) {
        self.id = id
        self.timestamp = timestamp
        self.settings = settings
        self.bridgeURL = bridgeURL
        self.bridgeConnected = bridgeConnected
    }
}

public struct ReplyAsk: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var threadId: String
    public var source: MessageSource
    public var text: String
    public var confirmed: Bool

    public init(id: String, timestamp: TimeInterval, threadId: String, source: MessageSource, text: String, confirmed: Bool) {
        self.id = id
        self.timestamp = timestamp
        self.threadId = threadId
        self.source = source
        self.text = text
        self.confirmed = confirmed
    }
}

public struct ReplyResult: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var threadId: String
    public var success: Bool
    public var error: String

    public init(id: String, timestamp: TimeInterval, threadId: String, success: Bool, error: String) {
        self.id = id
        self.timestamp = timestamp
        self.threadId = threadId
        self.success = success
        self.error = error
    }
}

public struct HealthUpdate: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var heartRate: Int?
    public var stepsToday: Int?
    public var workoutActive: Bool
    public var workoutType: String?

    public init(id: String, timestamp: TimeInterval, heartRate: Int?, stepsToday: Int?, workoutActive: Bool, workoutType: String?) {
        self.id = id
        self.timestamp = timestamp
        self.heartRate = heartRate
        self.stepsToday = stepsToday
        self.workoutActive = workoutActive
        self.workoutType = workoutType
    }
}

public struct BridgeStatus: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var bridgeConnected: Bool
    public var openAmikaConnected: Bool

    public init(id: String, timestamp: TimeInterval, bridgeConnected: Bool, openAmikaConnected: Bool) {
        self.id = id
        self.timestamp = timestamp
        self.bridgeConnected = bridgeConnected
        self.openAmikaConnected = openAmikaConnected
    }
}

// MARK: - dictionary encoding

extension WCMessage {
    /// The dictionary handed to `sendMessage` / `transferUserInfo` / `updateApplicationContext`.
    /// Only property-list types (String, numbers, Bool, Data, arrays, dictionaries), as WatchConnectivity requires.
    public func dictionary() -> [String: Any] {
        var d: [String: Any] = ["type": type, "protocol_version": wcProtocolVersion]
        switch self {
        case .talkRequest(let m):
            d += ["id": m.id, "session_id": m.sessionId, "audio_format": AudioFormat.pcmFormatName(sampleRate: m.sampleRate),
                  "audio_data": m.audioData,
                  "chunk_index": m.chunkIndex, "total_chunks": m.totalChunks, "is_final": m.isFinal, "timestamp": m.timestamp,
                  "context": m.context.dictionary()]
            if m.streams { d["streams"] = true }
            if let wake = m.wakeId, !wake.isEmpty, m.chunkIndex == 0 { d["wake_id"] = wake }
        case .textRequest(let m):
            d += ["id": m.id, "session_id": m.sessionId, "text": m.text, "timestamp": m.timestamp, "context": m.context.dictionary()]
            if m.streams { d["streams"] = true }
            if let done = m.doneOnWatch { d["done_on_watch"] = done.wire() }
            if let flag = m.flaggedOnWatch { d["care_flag"] = flag.wire() }
        case .talkReply(let m):
            d += ["id": m.id, "session_id": m.sessionId, "text_chunk": m.textChunk, "text_is_final": m.textIsFinal,
                  "audio_chunk_index": m.audioChunkIndex, "audio_total_chunks": m.audioTotalChunks,
                  "audio_is_final": m.audioIsFinal, "avatar_state": m.avatarState, "fallback": m.fallback, "error": m.error,
                  "timestamp": m.timestamp]
            if let chunk = m.audioChunk { d["audio_chunk"] = chunk }
            if m.mode != .full { d["mode"] = m.mode.rawValue }
            if let care = m.care {
                if care.showsCard { d["care_categories"] = care.wcCategories }
                if !care.notes.isEmpty { d["care_notes"] = care.notes }
            }
            if m.spokenOnPhone { d["spoken_on_phone"] = true }
            if let mouth = m.mouth, !mouth.frames.isEmpty { d["mouth"] = Data(mouth.frames) }
            if let words = m.sentenceWords, m.audioChunk != nil { d["sentence_words"] = max(0, words) }
            if let stop = m.stopPhrase { d["stop_phrase"] = stop.rawValue }
            if let part = m.part { d["part"] = max(0, part) }
            if m.lastPart { d["last_part"] = true }
            if m.wholeText { d["whole_text"] = true }
            if m.voiceDropped { d["voice_dropped"] = true }
            if m.lateFlag { d["late_flag"] = true }
        case .lookRequest(let m):
            d += ["id": m.id, "timestamp": m.timestamp, "source": m.source.rawValue, "camera": m.camera.rawValue]
        case .lookReply(let m):
            d += ["id": m.id, "description": m.description, "timestamp": m.timestamp, "photo_taken": m.photoTaken, "error": m.error]
        case .digestRequest(let id, let timestamp):
            d += ["id": id, "timestamp": timestamp]
        case .digestPush(let m):
            d += ["id": m.id, "digest_id": m.digestId, "timestamp": m.timestamp, "needs_reply_count": m.needsReplyCount,
                  "waiting_count": m.waitingCount, "items": m.items.map(\.wcDictionary), "summary": m.summary,
                  "more_count": m.moreCount]
            if let alerts = m.alertCount { d["alert_count"] = alerts }
            if let at = m.eveningAt, let text = m.eveningText {
                d["evening_at"] = at
                d["evening_text"] = text
            }
            if !m.sourceStatus.isEmpty { d["source_status"] = m.sourceStatus }
        case .settings(let m):
            d += m.settings.wcDictionary()
            d += ["id": m.id, "timestamp": m.timestamp, "bridge_url": m.bridgeURL, "bridge_connected": m.bridgeConnected,
                  "files_watch_timers": m.filesWatchTimers]
        case .replyRequest(let m):
            d += ["id": m.id, "timestamp": m.timestamp, "thread_id": m.threadId, "source": m.source.rawValue, "text": m.text,
                  "confirmed": m.confirmed]
        case .replyResult(let m):
            d += ["id": m.id, "timestamp": m.timestamp, "thread_id": m.threadId, "success": m.success, "error": m.error]
        case .chunkMissing(let id, let missingIndex, let timestamp):
            d += ["id": id, "missing_index": missingIndex, "timestamp": timestamp]
        case .talkTimeout(let id, let timestamp):
            d += ["id": id, "timestamp": timestamp]
        case .talkInterrupted(let id, let timestamp, let heard):
            d += ["id": id, "timestamp": timestamp]
            if let heard { d["heard_words"] = max(0, heard) }
        case .talkStart(let id, let sessionId, let timestamp):
            d += ["id": id, "session_id": sessionId, "timestamp": timestamp]
        case .healthUpdate(let m):
            d += ["id": m.id, "timestamp": m.timestamp, "workout_active": m.workoutActive]
            if let v = m.heartRate { d["heart_rate"] = v }
            if let v = m.stepsToday { d["steps_today"] = v }
            if let v = m.workoutType { d["workout_type"] = v }
        case .bridgeStatus(let m):
            d += ["id": m.id, "timestamp": m.timestamp, "bridge_connected": m.bridgeConnected,
                  "openamika_connected": m.openAmikaConnected]
        case .listening(let m):
            d += m.fields()
        case .sendToPhone(let m):
            d += ["id": m.id, "text": m.text, "timestamp": m.timestamp]
        case .quickIdea(let m):
            d += ["id": m.id, "text": m.text, "created_at": m.createdAt.timeIntervalSince1970,
                  "timestamp": m.createdAt.timeIntervalSince1970]
        case .careFlag(let flag):
            d += flag.wire()
            d["timestamp"] = flag.saidAt
        case .quickIdeaAck(let id, let timestamp), .careFlagAck(let id, let timestamp), .deleteAll(let id, let timestamp), .speechEnded(let id, let timestamp),
             .turnJudged(let id, let timestamp), .pauseHeld(let id, let timestamp):
            d += ["id": id, "timestamp": timestamp]
        case .approvalsRequest, .approvalsPush, .approvalDecision, .jobStop, .actionResult:
            d += approvalsDictionary() ?? [:]
        case .momentRequest, .momentPush:
            d += momentsDictionary() ?? [:]
        case .threadAction, .threadActionResult:
            d += threadActionDictionary() ?? [:]
        case .calendarPush(let m):
            d += m.fields
        case .reminderSet(let m):
            d += m.fields
        case .errandResult(let m):
            d += m.fields
        case .replyLink(let m):
            d += m.fields
        case .needsYou(let m):
            d += m.fields
        case .herSent(let m):
            d += m.fields
        case .habits(let m):
            d += m.fields
        case .reach(let m):
            d += m.fields
        case .unknown:
            break
        }
        return d
    }

    /// Decodes a received dictionary. Missing required keys give nil; an unknown type gives `.unknown`.
    public init?(dictionary d: [String: Any]) {
        guard let type = d["type"] as? String else { return nil }
        let r = Reader(d)
        let id = r.string("id") ?? ""
        let ts = r.double("timestamp") ?? 0
        switch type {
        case "talk_request":
            guard let session = r.string("session_id"), let audio = d["audio_data"] as? Data, let index = r.int("chunk_index"),
                  let total = r.int("total_chunks"), let final = r.bool("is_final") else { return nil }
            // No `audio_format`: a Watch from before D-47, which sent 24 kHz. A name this build does not know is refused
            // (not a talk_request): playing or transcribing it at a guessed rate would be noise (review r3).
            var rate = AudioFormat.replySampleRate
            if let name = d["audio_format"] {
                guard let known = (name as? String).flatMap(AudioFormat.sampleRate(ofFormatName:)) else { return nil }
                rate = known
            }
            self = .talkRequest(TalkChunk(id: id, sessionId: session, audioData: audio, chunkIndex: index, totalChunks: total,
                                          isFinal: final, timestamp: ts, context: WatchContext(d["context"] as? [String: Any] ?? [:]),
                                          sampleRate: rate))
            if case .talkRequest(var chunk) = self, r.bool("streams") == true {
                chunk.streams = true
                self = .talkRequest(chunk)
            }
            if case .talkRequest(var chunk) = self, index == 0, let wake = r.string("wake_id"), !wake.isEmpty {
                chunk.wakeId = wake
                self = .talkRequest(chunk)
            }
        case "text_request":
            guard let session = r.string("session_id"), let text = r.string("text") else { return nil }
            self = .textRequest(TextRequest(id: id, sessionId: session, text: text, timestamp: ts,
                                            context: WatchContext(d["context"] as? [String: Any] ?? [:])))
            if case .textRequest(var request) = self, r.bool("streams") == true {
                request.streams = true
                self = .textRequest(request)
            }
            if case .textRequest(var request) = self, let done = d["done_on_watch"] {
                request.doneOnWatch = WatchDone(wire: done as? [String: Any] ?? [:])  // unreadable, still never run again
                self = .textRequest(request)
            }
            if case .textRequest(var request) = self, let flag = d["care_flag"] as? [String: Any] {
                request.flaggedOnWatch = WatchCareFlag(wire: flag)
                self = .textRequest(request)
            }
        case "talk_reply":
            guard let session = r.string("session_id") else { return nil }
            self = .talkReply(TalkReplyChunk(
                id: id, sessionId: session, textChunk: r.string("text_chunk") ?? "", textIsFinal: r.bool("text_is_final") ?? false,
                audioChunk: d["audio_chunk"] as? Data, audioChunkIndex: r.int("audio_chunk_index") ?? 0,
                audioTotalChunks: r.int("audio_total_chunks") ?? -1, audioIsFinal: r.bool("audio_is_final") ?? false,
                avatarState: r.string("avatar_state") ?? "idle", fallback: r.bool("fallback") ?? false,
                error: r.string("error") ?? "", timestamp: ts))
            if case .talkReply(var reply) = self, let mode = r.string("mode").flatMap(ReplyMode.init(rawValue:)) {
                reply.mode = mode
                self = .talkReply(reply)
            }
            if case .talkReply(var reply) = self, let care = CareNotice(wcCategories: d["care_categories"] as? [String],
                                                                                 wcNotes: d["care_notes"] as? [String]) {
                reply.care = care
                self = .talkReply(reply)
            }
            if case .talkReply(var reply) = self, r.bool("spoken_on_phone") == true {
                reply.spokenOnPhone = true
                self = .talkReply(reply)
            }
            if case .talkReply(var reply) = self, let mouth = d["mouth"] as? Data, !mouth.isEmpty {
                reply.mouth = LipSync(frames: Array(mouth))
                self = .talkReply(reply)
            }
            if case .talkReply(var reply) = self, reply.audioChunk != nil, let words = r.int("sentence_words") {
                reply.sentenceWords = max(0, words)
                self = .talkReply(reply)
            }
            if case .talkReply(var reply) = self, let stop = r.string("stop_phrase").flatMap(StopPhrase.Outcome.init(rawValue:)) {
                reply.stopPhrase = stop
                self = .talkReply(reply)
            }
            if case .talkReply(var reply) = self, r.bool("late_flag") == true {
                reply.lateFlag = true
                self = .talkReply(reply)
            }
            if case .talkReply(var reply) = self, let part = r.int("part"), part >= 0 {
                reply.part = part
                reply.lastPart = r.bool("last_part") ?? false
                reply.wholeText = r.bool("whole_text") ?? false
                reply.voiceDropped = r.bool("voice_dropped") ?? false
                self = .talkReply(reply)
            }
        case "look_request":
            self = .lookRequest(LookAsk(id: id, timestamp: ts, source: LookSource(rawValue: r.string("source") ?? "") ?? .watchButton,
                                        camera: CameraSide(rawValue: r.string("camera") ?? "") ?? .back))
        case "look_reply":
            self = .lookReply(LookAnswer(id: id, description: r.string("description") ?? "", timestamp: ts,
                                         photoTaken: r.bool("photo_taken") ?? false, error: r.string("error") ?? ""))
        case "digest_request":
            self = .digestRequest(id: id, timestamp: ts)
        case "digest_push":
            guard let digestId = r.string("digest_id"), let items = d["items"] as? [[String: Any]] else { return nil }
            self = .digestPush(DigestPush(id: id, digestId: digestId, timestamp: ts, needsReplyCount: r.int("needs_reply_count") ?? 0,
                                          waitingCount: r.int("waiting_count") ?? 0, items: items.compactMap(DigestItem.init(wc:)),
                                          summary: r.string("summary") ?? "", moreCount: r.int("more_count") ?? 0,
                                          alertCount: r.int("alert_count"),
                                          sourceStatus: d["source_status"] as? [String: String] ?? [:]))
            if case .digestPush(var push) = self, let at = r.double("evening_at"), let text = r.string("evening_text") {
                push.eveningAt = at
                push.eveningText = text
                self = .digestPush(push)
            }
        case "settings":
            var sync = SettingsSync(id: id, timestamp: ts, settings: AmikaSettings(wc: d),
                                    bridgeURL: r.string("bridge_url") ?? "", bridgeConnected: r.bool("bridge_connected") ?? false)
            sync.filesWatchTimers = r.bool("files_watch_timers") ?? false
            self = .settings(sync)
        case "reply_request":
            guard let thread = r.string("thread_id"), let source = MessageSource(rawValue: r.string("source") ?? ""),
                  let text = r.string("text") else { return nil }
            self = .replyRequest(ReplyAsk(id: id, timestamp: ts, threadId: thread, source: source, text: text,
                                          confirmed: r.bool("confirmed") ?? false))
        case "reply_result":
            self = .replyResult(ReplyResult(id: id, timestamp: ts, threadId: r.string("thread_id") ?? "",
                                            success: r.bool("success") ?? false, error: r.string("error") ?? ""))
        case "chunk_missing":
            guard let missing = r.int("missing_index") else { return nil }
            self = .chunkMissing(id: id, missingIndex: missing, timestamp: ts)
        case "talk_timeout":
            self = .talkTimeout(id: id, timestamp: ts)
        case "talk_interrupted":
            self = .talkInterrupted(id: id, timestamp: ts, heardWords: r.int("heard_words").map { max(0, $0) })
        case "talk_start":
            self = .talkStart(id: id, sessionId: r.string("session_id") ?? "", timestamp: ts)
        case "health_update":
            self = .healthUpdate(HealthUpdate(id: id, timestamp: ts, heartRate: r.int("heart_rate"), stepsToday: r.int("steps_today"),
                                              workoutActive: r.bool("workout_active") ?? false, workoutType: r.string("workout_type")))
        case "bridge_status":
            self = .bridgeStatus(BridgeStatus(id: id, timestamp: ts, bridgeConnected: r.bool("bridge_connected") ?? false,
                                              openAmikaConnected: r.bool("openamika_connected") ?? false))
        case _ where ListeningMessage.types.contains(type):
            guard let m = ListeningMessage(type: type, dictionary: d) else { return nil }
            self = .listening(m)
        case "send_to_phone":
            guard !id.isEmpty, let text = r.string("text") else { return nil }
            self = .sendToPhone(PhoneHandoff(id: id, text: text, timestamp: ts))
        case "quick_idea":
            guard !id.isEmpty, let text = r.string("text"), let created = r.double("created_at") else { return nil }
            self = .quickIdea(QuickIdea(id: id, text: String(text.prefix(QuickIdea.maxLength)),
                                        createdAt: Date(timeIntervalSince1970: created)))
        case "quick_idea_ack":
            guard !id.isEmpty else { return nil }
            self = .quickIdeaAck(id: id, timestamp: ts)
        case "care_flag":
            guard let flag = WatchCareFlag(wire: d) else { return nil }
            self = .careFlag(flag)
        case "care_flag_ack":
            guard !id.isEmpty else { return nil }
            self = .careFlagAck(id: id, timestamp: ts)
        case "delete_all":
            self = .deleteAll(id: id, timestamp: ts)
        case "speech_ended":
            guard !id.isEmpty else { return nil }
            self = .speechEnded(id: id, timestamp: ts)
        case "turn_judged":
            guard !id.isEmpty else { return nil }
            self = .turnJudged(id: id, timestamp: ts)
        case "pause_held":
            guard !id.isEmpty else { return nil }
            self = .pauseHeld(id: id, timestamp: ts)
        case "calendar_push":
            guard let push = CalendarPush(d) else { return nil }
            self = .calendarPush(push)
        case ReminderPush.type:
            guard let push = ReminderPush(d) else { return nil }
            self = .reminderSet(push)
        case ErrandResultPush.type:
            guard let push = ErrandResultPush(d) else { return nil }
            self = .errandResult(push)
        case _ where ReplyLinkMessage.types.contains(type):
            guard let m = ReplyLinkMessage(type: type, dictionary: d) else { return nil }
            self = .replyLink(m)
        case _ where NeedsYouMessage.types.contains(type):
            guard let m = NeedsYouMessage(type: type, dictionary: d) else { return nil }
            self = .needsYou(m)
        case _ where HerSentMessage.types.contains(type):
            guard let m = HerSentMessage(type: type, dictionary: d) else { return nil }
            self = .herSent(m)
        case _ where HabitsMessage.types.contains(type):
            guard let m = HabitsMessage(type: type, dictionary: d) else { return nil }
            self = .habits(m)
        case _ where ReachLinkMessage.types.contains(type):
            guard let m = ReachLinkMessage(type: type, dictionary: d) else { return nil }
            self = .reach(m)
        default:
            if let decoded = WCMessage.momentsMessage(type: type, d) {
                guard let message = decoded else { return nil }
                self = message
                return
            }
            if let decoded = WCMessage.threadActionMessage(type: type, d) {
                guard let message = decoded else { return nil }
                self = message
                return
            }
            if let decoded = WCMessage.approvalsMessage(type: type, d) {
                guard let message = decoded else { return nil }
                self = message
                return
            }
            self = .unknown(type: type)
        }
    }

    /// The protocol version a received dictionary declares (1 if absent). A newer one is read, its new fields ignored.
    public static func protocolVersion(of d: [String: Any]) -> Int {
        Reader(d).int("protocol_version") ?? 1
    }

    /// Size check for `sendMessage` (spec 22.2: keep each message under 10 KB).
    public func fitsInSendMessage() -> Bool {
        let plist = try? PropertyListSerialization.data(fromPropertyList: dictionary(), format: .binary, options: 0)
        return (plist?.count ?? .max) < 10_240
    }
}

extension WatchContext {
    func dictionary() -> [String: Any] {
        var d: [String: Any] = ["workout_active": workoutActive, "device": device]
        if let v = heartRate { d["heart_rate"] = v }
        if let v = workoutType { d["workout_type"] = v }
        if let v = stepsToday { d["steps_today"] = v }
        if let v = locationCity { d["location_city"] = v }
        if let v = charging { d["charging"] = v }
        return d
    }

    init(_ d: [String: Any]) {
        let r = Reader(d)
        self.init(heartRate: r.int("heart_rate"), workoutActive: r.bool("workout_active") ?? false,
                  workoutType: r.string("workout_type"), stepsToday: r.int("steps_today"),
                  locationCity: r.string("location_city"), device: r.string("device") ?? "watch", charging: r.bool("charging"))
    }
}

extension DigestItem {
    var wcDictionary: [String: Any] {
        var d: [String: Any] = ["id": id, "sender_name": senderName, "sender_email": senderEmail, "subject": subject,
                                "snippet": snippet, "urgency": urgency.rawValue, "urgency_reason": urgencyReason,
                                "received_at": receivedAt, "source": source.rawValue]
        if let suggestedReply { d["suggested_reply"] = suggestedReply }
        if !senderKnown { d["sender_known"] = false }
        return d
    }

    init?(wc d: [String: Any]) {
        let r = Reader(d)
        guard let id = r.string("id"), let source = MessageSource(rawValue: r.string("source") ?? "") else { return nil }
        self.init(id: id, senderName: r.string("sender_name") ?? "", senderEmail: r.string("sender_email") ?? "",
                  subject: r.string("subject") ?? "", snippet: r.string("snippet") ?? "",
                  urgency: Urgency(wire: r.string("urgency")),
                  urgencyReason: r.string("urgency_reason") ?? "", suggestedReply: r.string("suggested_reply"),
                  receivedAt: r.string("received_at") ?? "", source: source, senderKnown: r.bool("sender_known") ?? true)
    }
}

/// Reads plist values whatever numeric type they arrived as (Int, Double, NSNumber).
struct Reader {
    let d: [String: Any]
    init(_ d: [String: Any]) { self.d = d }

    func string(_ key: String) -> String? { d[key] as? String }

    func int(_ key: String) -> Int? {
        switch d[key] {
        case let v as Int: v
        case let v as Double: Int(exactly: v.rounded(.towardZero))  // nil past Int, where Int(v) trapped (crash-audit 18)
        case let v as NSNumber: v.intValue
        default: nil
        }
    }

    func double(_ key: String) -> Double? {
        switch d[key] {
        case let v as Double: v
        case let v as Int: Double(v)
        case let v as NSNumber: v.doubleValue
        default: nil
        }
    }

    func bool(_ key: String) -> Bool? {
        switch d[key] {
        case let v as Bool: v
        case let v as NSNumber: v.boolValue
        default: nil
        }
    }
}

func += (lhs: inout [String: Any], rhs: [String: Any]) {
    lhs.merge(rhs) { _, new in new }
}

// MARK: - Amika Lab messages (docs/LAB.md)

// Kept out of `WCMessage` so the shared enum is not edited: WCMessage decodes these as `.unknown` and ignores them,
// and the connectivity managers hand them to the Lab first. Same envelope as every message (type, id, timestamp,
// protocol_version). Only numbers and ids travel: no audio, no text.
public enum LabWire: Sendable, Equatable {
    /// Watch -> iPhone. `sentAt` on the Watch clock.
    case ping(id: String, seq: Int, sentAt: TimeInterval)
    /// iPhone -> Watch, echoing the ping. `phoneAt` on the iPhone clock.
    case pong(id: String, seq: Int, sentAt: TimeInterval, phoneAt: TimeInterval)
    /// Watch -> iPhone: send (or stop sending) the iPhone's Talk timing marks after each turn.
    case armTalk(id: String, on: Bool)
    /// iPhone -> Watch: the iPhone's marks for one Talk turn (iPhone clock).
    case talkMarks(LabTalkPhoneMarks)
    /// Watch -> iPhone: a finished Watch check, for the report on the iPhone. JSON of `LabResult`.
    /// `watchOS` ("watchOS 26.1"): the Watch says what it runs, so the report is not "Watch: unknown".
    case result(id: String, json: Data, watchOS: String? = nil)

    public var type: String {
        switch self {
        case .ping: "lab_ping"
        case .pong: "lab_pong"
        case .armTalk: "lab_arm_talk"
        case .talkMarks: "lab_talk_marks"
        case .result: "lab_result"
        }
    }

    public func dictionary(now: TimeInterval = Date().timeIntervalSince1970) -> [String: Any] {
        var d: [String: Any] = ["type": type, "protocol_version": wcProtocolVersion, "timestamp": now]
        switch self {
        case .ping(let id, let seq, let sentAt):
            d += ["id": id, "seq": seq, "sent_at": sentAt]
        case .pong(let id, let seq, let sentAt, let phoneAt):
            d += ["id": id, "seq": seq, "sent_at": sentAt, "phone_at": phoneAt]
        case .armTalk(let id, let on):
            d += ["id": id, "on": on]
        case .talkMarks(let m):
            d += ["id": m.talkId, "received": m.received, "bridge_sent": m.bridgeSent, "bridge_replied": m.bridgeReplied,
                  "reply_sent": m.replySent]
            for (stage, ms) in m.serverTiming { d["server_\(stage)_ms"] = ms }
        case .result(let id, let json, let watchOS):
            d += ["id": id, "result": json]
            if let watchOS { d["watch_os"] = watchOS }
        }
        return d
    }

    /// nil for anything that is not a Lab message (or one missing a required key).
    public init?(dictionary d: [String: Any]) {
        let r = Reader(d)
        guard let type = r.string("type"), type.hasPrefix("lab_"), let id = r.string("id") else { return nil }
        switch type {
        case "lab_ping":
            guard let seq = r.int("seq"), let sent = r.double("sent_at") else { return nil }
            self = .ping(id: id, seq: seq, sentAt: sent)
        case "lab_pong":
            guard let seq = r.int("seq"), let sent = r.double("sent_at"), let phone = r.double("phone_at") else { return nil }
            self = .pong(id: id, seq: seq, sentAt: sent, phoneAt: phone)
        case "lab_arm_talk":
            self = .armTalk(id: id, on: r.bool("on") ?? false)
        case "lab_talk_marks":
            guard let received = r.double("received"), let sent = r.double("bridge_sent"), let replied = r.double("bridge_replied"),
                  let replySent = r.double("reply_sent") else { return nil }
            var timing: [String: Double] = [:]
            for stage in ServerTiming.stages { timing[stage] = r.double("server_\(stage)_ms") }
            self = .talkMarks(LabTalkPhoneMarks(talkId: id, received: received, bridgeSent: sent, bridgeReplied: replied, replySent: replySent,
                                                serverTiming: timing))
        case "lab_result":
            guard let json = d["result"] as? Data else { return nil }
            self = .result(id: id, json: json, watchOS: r.string("watch_os"))
        default:
            return nil
        }
    }
}

// MARK: - hourly (docs/HOURLY.md), appended by the hourly piece
// Not WCMessage cases, so the switches above stay as they are while other pieces add cases: these travel as
// `transferFile` metadata (hourly_clip) and as `sendMessage` / `transferUserInfo` dictionaries (watch_state), and the
// receiving delegate tries `HourlyClipMeta(dictionary:)` / `WatchStateReport(dictionary:)` when WCMessage says `.unknown`.

/// Metadata of an hourly voice clip sent iPhone -> Watch with `transferFile`.
public struct HourlyClipMeta: Sendable, Equatable {
    public static let type = "hourly_clip"
    public var id: String
    public var timestamp: TimeInterval
    /// The top of the hour the clip is for (seconds since 1970): an instant, so a zone change never mismatches it.
    public var hourStart: TimeInterval
    public var fileName: String
    /// The spoken line (the summary only, never message bodies). Also the notification body.
    public var text: String
    public var durationMs: Int
    public var voice: String  // "amika" (her own voice) | "stock" (Kokoro) | "tone" (HourlyVoiceLabel)
    public var digestId: String
    /// A stock clip whose line her own voice is still making on the Bridge: the iPhone asks again before the hour.
    public var ownVoicePending: Bool

    public init(id: String, timestamp: TimeInterval, hourStart: TimeInterval, fileName: String, text: String, durationMs: Int,
                voice: String, digestId: String, ownVoicePending: Bool = false) {
        self.id = id
        self.timestamp = timestamp
        self.hourStart = hourStart
        self.fileName = fileName
        self.text = text
        self.durationMs = durationMs
        self.voice = voice
        self.digestId = digestId
        self.ownVoicePending = ownVoicePending
    }

    public func dictionary() -> [String: Any] {
        ["type": Self.type, "protocol_version": wcProtocolVersion, "id": id, "timestamp": timestamp, "hour_start": hourStart,
         "file_name": fileName, "text": text, "duration_ms": durationMs, "voice": voice, "digest_id": digestId,
         "own_voice_pending": ownVoicePending]
    }

    public init?(dictionary d: [String: Any]) {
        let r = Reader(d)
        guard r.string("type") == Self.type, let hour = r.double("hour_start"), let name = r.string("file_name"),
              HourlyRuntime.hour(fromClipName: name) != nil, !name.contains("/") else { return nil }
        self.init(id: r.string("id") ?? "", timestamp: r.double("timestamp") ?? 0, hourStart: hour, fileName: name,
                  text: r.string("text") ?? "", durationMs: r.int("duration_ms") ?? 0, voice: r.string("voice") ?? "tone",
                  digestId: r.string("digest_id") ?? "", ownVoicePending: r.bool("own_voice_pending") ?? false)
    }
}

/// Watch -> iPhone: charging is the only public sign the Watch is off the wrist (docs/HOURLY.md 1d).
public struct WatchStateReport: Sendable, Equatable {
    public static let type = "watch_state"
    public var id: String
    public var timestamp: TimeInterval
    public var charging: Bool
    public var batteryLevel: Double?  // 0...1, nil when unknown

    /// The Watch's Snooze 1h / Mute Today (spec 16.3), so the iPhone's own hourly obeys it too (review B3).
    public var mute: HourlyMute?

    /// The last hour the Watch has its own hourly booked for (docs/briefs/wrist.md part 1): the iPhone books only
    /// hours after it, so exactly one device rings each hour even when this report is hours old. nil: none booked
    /// (charging: the Watch withdrew them), or an older Watch app.
    public var bookedThrough: TimeInterval?

    public init(id: String, timestamp: TimeInterval, charging: Bool, batteryLevel: Double?, mute: HourlyMute? = nil,
                bookedThrough: TimeInterval? = nil) {
        self.id = id
        self.timestamp = timestamp
        self.charging = charging
        self.batteryLevel = batteryLevel
        self.mute = mute
        self.bookedThrough = bookedThrough
    }

    public func dictionary() -> [String: Any] {
        var d: [String: Any] = ["type": Self.type, "protocol_version": wcProtocolVersion, "id": id, "timestamp": timestamp,
                                "charging": charging]
        if let batteryLevel { d["battery_level"] = batteryLevel }
        if let bookedThrough { d["booked_through"] = bookedThrough }
        if let mute {
            d["mute_updated_at"] = mute.updatedAt.timeIntervalSince1970
            if let until = mute.snoozedUntil { d["snoozed_until"] = until.timeIntervalSince1970 }
            if let day = mute.mutedDay { d["muted_day"] = day }
        }
        return d
    }

    public init?(dictionary d: [String: Any]) {
        let r = Reader(d)
        guard r.string("type") == Self.type, let charging = r.bool("charging") else { return nil }
        let mute = r.double("mute_updated_at").map {
            HourlyMute(snoozedUntil: r.double("snoozed_until").map(Date.init(timeIntervalSince1970:)), mutedDay: r.string("muted_day"),
                       updatedAt: Date(timeIntervalSince1970: $0))
        }
        self.init(id: r.string("id") ?? "", timestamp: r.double("timestamp") ?? 0, charging: charging,
                  batteryLevel: r.double("battery_level"), mute: mute, bookedThrough: r.double("booked_through"))
    }
}
