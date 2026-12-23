import Foundation

// Streamed talk (docs/V15_DESIGN.md section 1; bridge/streaming.py): the Bridge answers POST /talk/stream and
// /audio/stream with server-sent events, her words and her voice sentence by sentence. This file is the event model
// and the parser; `BridgeClient.talkStream` / `audioStream` deliver them, the iPhone relays them to the Watch.

public struct StreamStatus: Codable, Sendable, Equatable {
    /// "thinking" | "tool" | "speaking" (a phase this build does not know is shown as thinking).
    public var phase: String
    /// A short safe line ("Reading reviews", "Amika is thinking..."), "" when there is none. Never her reasoning.
    public var detail: String

    public init(phase: String, detail: String = "") {
        self.phase = phase
        self.detail = detail
    }
}

/// One sentence of her reply, with her voice for it when there is one (24 kHz mono PCM16).
public struct StreamSentence: Codable, Sendable, Equatable {
    public var index: Int
    public var text: String
    public var emotion: String
    public var avatarState: String
    public var audioBase64: String?

    enum CodingKeys: String, CodingKey {
        case index, text, emotion, avatarState = "avatar_state", audioBase64 = "audio_base64"
    }

    public init(index: Int, text: String, emotion: String = "", avatarState: String = "talking", audioBase64: String? = nil) {
        self.index = index
        self.text = text
        self.emotion = emotion
        self.avatarState = avatarState
        self.audioBase64 = audioBase64
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        index = try c.decode(Int.self, forKey: .index)
        text = try c.decode(String.self, forKey: .text)
        emotion = try c.decodeIfPresent(String.self, forKey: .emotion) ?? ""
        avatarState = try c.decodeIfPresent(String.self, forKey: .avatarState) ?? "talking"
        audioBase64 = try c.decodeIfPresent(String.self, forKey: .audioBase64)
    }

    /// Her voice for this sentence, nil when the Bridge sent none (the Watch then reads it with the system voice).
    public var audio: Data? {
        guard let audioBase64, let data = Data(base64Encoded: audioBase64), !data.isEmpty else { return nil }
        return data
    }
}

/// A helper job that started or moved on during the turn.
public struct StreamTool: Codable, Sendable, Equatable {
    public var jobId: String
    public var server: String
    public var state: String
    public var line: String

    enum CodingKeys: String, CodingKey {
        case jobId = "job_id", server, state, line
    }

    public init(jobId: String, server: String, state: String, line: String) {
        self.jobId = jobId
        self.server = server
        self.state = state
        self.line = line
    }
}

/// Milliseconds, as the Bridge measured them. `firstAudioMs`: from the request reaching the Bridge to her first
/// sentence with voice going out.
public struct StreamTiming: Codable, Sendable, Equatable {
    public var sttMs: Double?
    public var brainMs: Double?
    public var ttsMs: Double?
    public var firstAudioMs: Double?

    enum CodingKeys: String, CodingKey {
        case sttMs = "stt_ms", brainMs = "brain_ms", ttsMs = "tts_ms", firstAudioMs = "first_audio_ms"
    }

    public init(sttMs: Double? = nil, brainMs: Double? = nil, ttsMs: Double? = nil, firstAudioMs: Double? = nil) {
        self.sttMs = sttMs
        self.brainMs = brainMs
        self.ttsMs = ttsMs
        self.firstAudioMs = firstAudioMs
    }
}

/// Crisis care on a streamed turn: the Bridge's `care` object (bridge/crisis.py through bridge/care_hook.py) as it
/// is on the wire, on the turn's last event. Present only when the Bridge screens turns and this one needs the crisis
/// card ("crisis") or the medical note ("medical"). The card itself is the crisis piece's; this only carries the object.
public struct StreamCare: Codable, Sendable, Equatable {
    public var kind: String
    public var categories: [String]
    public var sources: [String]
    public var version: Int
    public var notes: [String]
    /// CareNotice.pairOnly.
    public var pairOnly: Bool?
    enum CodingKeys: String, CodingKey { case kind, categories, sources, version, notes, pairOnly = "pair_only" }

    public init(kind: String = "crisis", categories: [String] = [], sources: [String] = [], version: Int = 1, notes: [String] = [],
                pairOnly: Bool? = nil) {
        self.kind = kind
        self.categories = categories
        self.sources = sources
        self.version = version
        self.notes = notes
        self.pairOnly = pairOnly
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "crisis"
        categories = try c.decodeIfPresent([String].self, forKey: .categories) ?? []
        sources = try c.decodeIfPresent([String].self, forKey: .sources) ?? []
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        notes = try c.decodeIfPresent([String].self, forKey: .notes) ?? []
        pairOnly = try? c.decodeIfPresent(Bool.self, forKey: .pairOnly)
    }
}

extension StreamCare {
    /// The same object as the crisis piece reads it (Crisis.swift): categories this app does not know are dropped, as
    /// CareNotice's own decoder does, and a "crisis" notice with none of them still shows the card.
    public var notice: CareNotice {
        CareNotice(categories: categories.compactMap(CrisisCategory.init(rawValue:)), sources: sources, kind: kind,
                   version: version, notes: notes, pairOnly: pairOnly)
    }
}

/// The last event of a turn: the whole reply's text (no audio: the sentences carried it).
public struct StreamDone: Codable, Sendable, Equatable {
    public var text: String
    public var avatarState: String
    public var fallback: Bool
    /// "" | "tts_failed" | "interrupted" | "empty_reply" | "stt_empty" | ...
    public var error: String
    public var emotion: String
    /// What speech to text heard (/audio/stream only).
    public var transcript: String?
    public var timing: StreamTiming
    /// Crisis care: nil on a Bridge that does not screen, and when nothing was flagged. Unreadable: dropped.
    public var care: StreamCare? = nil
    /// Wrist part 4: the reminder she just set (Wrist.swift). Unreadable: dropped.
    public var reminder: TalkReminder? = nil

    enum CodingKeys: String, CodingKey {
        case text, avatarState = "avatar_state", fallback, error, emotion, transcript, timing, care, reminder
    }

    public init(text: String, avatarState: String = "talking", fallback: Bool = false, error: String = "", emotion: String = "",
                transcript: String? = nil, timing: StreamTiming = StreamTiming()) {
        self.text = text
        self.avatarState = avatarState
        self.fallback = fallback
        self.error = error
        self.emotion = emotion
        self.transcript = transcript
        self.timing = timing
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decode(String.self, forKey: .text)
        avatarState = try c.decodeIfPresent(String.self, forKey: .avatarState) ?? "talking"
        fallback = try c.decodeIfPresent(Bool.self, forKey: .fallback) ?? false
        error = try c.decodeIfPresent(String.self, forKey: .error) ?? ""
        emotion = try c.decodeIfPresent(String.self, forKey: .emotion) ?? ""
        transcript = try c.decodeIfPresent(String.self, forKey: .transcript)
        timing = try c.decodeIfPresent(StreamTiming.self, forKey: .timing) ?? StreamTiming()
        care = (try? c.decodeIfPresent(StreamCare.self, forKey: .care)) ?? nil  // never costs him her reply
        reminder = (try? c.decodeIfPresent(TalkReminder.self, forKey: .reminder)) ?? nil
    }

    /// A Stop or a newer turn cut this one off; `text` is what he had heard of it.
    public var interrupted: Bool { error == "interrupted" }
}

/// `error`: nothing of hers could go out. `fallbackText` is what the Watch says instead (spec 4.6, never silent).
public struct StreamFailure: Codable, Sendable, Equatable {
    public var error: String
    public var fallbackText: String
    /// Crisis care: his words are screened also when her brain is down (as on /talk).
    public var care: StreamCare? = nil

    enum CodingKeys: String, CodingKey {
        case error, fallbackText = "fallback_text", care
    }

    public init(error: String, fallbackText: String) {
        self.error = error
        self.fallbackText = fallbackText
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        error = try c.decode(String.self, forKey: .error)
        fallbackText = try c.decode(String.self, forKey: .fallbackText)
        care = (try? c.decodeIfPresent(StreamCare.self, forKey: .care)) ?? nil
    }
}

public enum StreamEvent: Sendable, Equatable {
    case transcript(String)
    case status(StreamStatus)
    case text(String)
    case sentence(StreamSentence)
    case tool(StreamTool)
    case approval(Approval)
    case done(StreamDone)
    case error(StreamFailure)
    /// Crisis care for the turn without ending it: the iPhone's own turn sends it when her reply broke off after a
    /// sentence (PhoneBrainTurn.run), so the closing message still carries the card; the Bridge as soon as its
    /// screening flags the words, while she is still answering (care-after M5; an older build skips the event).
    case care(StreamCare)

    /// `done` and `error` end a stream.
    public var isLast: Bool {
        switch self {
        case .done, .error: true
        default: false
        }
    }
}

/// Server-sent events, fed as the bytes arrive (a chunk can end anywhere, even inside a character). Comment lines
/// (the Bridge's keep-alives) and events this build does not know are skipped; a known event whose data does not
/// decode is counted in `malformed` and skipped.
public struct StreamEventParser: Sendable {
    private var buffer = Data()
    public private(set) var malformed = 0

    public init() {}

    public mutating func feed(_ data: Data) -> [StreamEvent] {
        buffer.append(data)
        var events: [StreamEvent] = []
        while let end = Self.blockEnd(in: buffer) {
            let block = buffer.subdata(in: buffer.startIndex..<end.lowerBound)
            buffer.removeSubrange(buffer.startIndex..<end.upperBound)
            if let event = decode(block) { events.append(event) }
        }
        return events
    }

    /// Whatever is left when the stream closes (a last event without its blank line).
    public mutating func finish() -> [StreamEvent] {
        defer { buffer.removeAll() }
        return decode(buffer).map { [$0] } ?? []
    }

    /// The first blank line: "\n\n" or "\r\n\r\n".
    private static func blockEnd(in data: Data) -> Range<Data.Index>? {
        let lf = data.range(of: Data([0x0A, 0x0A]))
        let crlf = data.range(of: Data([0x0D, 0x0A, 0x0D, 0x0A]))
        switch (lf, crlf) {
        case let (a?, b?): return a.lowerBound < b.lowerBound ? a : b
        case let (a?, nil): return a
        case let (nil, b?): return b
        default: return nil
        }
    }

    private mutating func decode(_ block: Data) -> StreamEvent? {
        guard let text = String(data: block, encoding: .utf8) else {
            malformed += 1
            return nil
        }
        var name = ""
        var dataLines: [String] = []
        // "\r\n" is one Character in Swift, so it is made "\n" before the lines are split.
        for line in text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: true) {
            if line.hasPrefix(":") { continue }  // a comment: the keep-alive
            if let value = Self.field("event", in: line) { name = value } else if let value = Self.field("data", in: line) { dataLines.append(value) }
        }
        guard !name.isEmpty, let payload = dataLines.joined(separator: "\n").data(using: .utf8) else { return nil }
        let decoder = JSONDecoder()
        do {
            switch name {
            case "transcript": return .transcript(try decoder.decode(TextPayload.self, from: payload).text)
            case "status": return .status(try decoder.decode(StreamStatus.self, from: payload))
            case "text": return .text(try decoder.decode(DeltaPayload.self, from: payload).delta)
            case "sentence": return .sentence(try decoder.decode(StreamSentence.self, from: payload))
            case "tool": return .tool(try decoder.decode(StreamTool.self, from: payload))
            case "approval": return .approval(try decoder.decode(Approval.self, from: payload))
            case "care": return .care(try decoder.decode(StreamCare.self, from: payload))
            case "done": return .done(try decoder.decode(StreamDone.self, from: payload))
            case "error": return .error(try decoder.decode(StreamFailure.self, from: payload))
            default: return nil  // a newer Bridge's event
            }
        } catch {
            malformed += 1
            return nil
        }
    }

    private static func field(_ name: String, in line: Substring) -> String? {
        guard line.hasPrefix(name + ":") else { return nil }
        let value = line.dropFirst(name.count + 1)
        return String(value.hasPrefix(" ") ? value.dropFirst() : value)
    }

    private struct TextPayload: Decodable { var text: String }
    private struct DeltaPayload: Decodable { var delta: String }
}

/// POST /talk/stop: Stop from the Watch (spec 18.2).
public struct TalkStopRequest: Codable, Sendable, Equatable {
    public var sessionId: String
    /// How much of her voice the Watch had played, so the Bridge can tell her where she was cut off.
    public var playedMs: Int?

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id", playedMs = "played_ms"
    }

    public init(sessionId: String, playedMs: Int? = nil) {
        self.sessionId = sessionId
        self.playedMs = playedMs
    }
}

public struct TalkStopResponse: Codable, Sendable, Equatable {
    public var stopped: Bool
    /// "in_flight" (the turn was still being made), "playing" (her reply had gone out, the Watch was playing it), "none".
    public var state: String

    public init(stopped: Bool, state: String) {
        self.stopped = stopped
        self.state = state
    }
}

/// A response whose body arrives in pieces.
public struct HTTPStreamResponse: Sendable {
    public var status: Int
    public var headers: [String: String]
    public var body: AsyncThrowingStream<Data, Error>

    public init(status: Int, headers: [String: String] = [:], body: AsyncThrowingStream<Data, Error>) {
        self.status = status
        self.headers = headers
        self.body = body
    }
}

/// A transport that can hand the body over as it arrives. One that cannot (a test fake) still works with
/// `BridgeClient.talkStream`: the whole body is then parsed at once.
public protocol HTTPStreamTransport: HTTPTransport {
    func stream(_ request: HTTPRequest) async throws -> HTTPStreamResponse
}

public extension StreamEvent {
    /// This turn parked a tool call or a helper asks for a yes: the iPhone fetches the approvals now (GET /approvals),
    /// so the card is on the iPhone and the Watch while she waits, not when Approvals is next opened.
    var parksAnApproval: Bool {
        if case .approval = self { return true }
        return false
    }
}

/// Listen-ahead (docs/briefs/listen-ahead.md): his end is confirmed, the held provisional turn may speak.
public struct TalkConfirmRequest: Codable, Sendable, Equatable {
    public var sessionId: String

    enum CodingKeys: String, CodingKey { case sessionId = "session_id" }

    public init(sessionId: String) { self.sessionId = sessionId }
}

public struct TalkConfirmResponse: Codable, Sendable, Equatable {
    /// False: the Bridge held no turn for this session (dropped, timed out, or never provisional).
    public var confirmed: Bool

    public init(confirmed: Bool) { self.confirmed = confirmed }
}

/// Listen-ahead: a provisional turn's events (`BridgeClient.audioStream` with `provisional`), started at his pause and
/// read on into a buffer (the Bridge sends nothing until /talk/confirm). `events` is handed to the relay once his end is
/// confirmed; `cancel()` closes the stream unread, which the Bridge takes as "he went on" (nothing of it is kept).
public final class HeldTalk: @unchecked Sendable {
    public let attempt: Int
    public let events: AsyncThrowingStream<StreamEvent, Error>
    private let task: Task<Void, Never>

    public init(attempt: Int, source: AsyncThrowingStream<StreamEvent, Error>) {
        self.attempt = attempt
        let (stream, continuation) = AsyncThrowingStream<StreamEvent, Error>.makeStream()
        let task = Task {
            do {
                for try await event in source { continuation.yield(event) }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
        continuation.onTermination = { _ in task.cancel() }
        self.events = stream
        self.task = task
    }

    /// He went on, or the turn is answered another way: the provisional stream closes.
    public func cancel() { task.cancel() }
}

extension StreamEvent {
    /// The event's kind for the release probe's stage log (a word, never what was said).
    public var probeKind: String {
        switch self {
        case .transcript: "transcript"
        case .status: "status"
        case .text: "text"
        case .sentence: "sentence"
        case .tool: "tool"
        case .approval: "approval"
        case .done: "done"
        case .error: "error"
        case .care: "care"
        }
    }
}
