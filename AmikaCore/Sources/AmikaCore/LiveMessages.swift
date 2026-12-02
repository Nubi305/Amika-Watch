import Foundation

// Live voice (docs/V15_DESIGN.md 1b): the messages of the Bridge's WS /live, both ways. Plain values and JSON; the
// socket itself lives in the apps. Shared fixtures with the Bridge: Fixtures/bridge/live_*.jsonl.

/// What the app sends on /live besides the microphone (binary frames of 24 kHz mono 16-bit PCM).
public enum LiveClientMessage: Sendable, Equatable {
    /// A sentence of hers started on the speaker.
    case playing(turnId: String, index: Int)
    /// A sentence of hers played to its end.
    case finished(turnId: String, index: Int)
    /// "I have finished": she answers what was heard so far.
    case endTurn
    /// Stop her: the rest of this turn's voice is dropped.
    case stop
    /// A typed line inside the live conversation.
    case text(String)
    /// Keeps the session open while nothing else is sent (the Bridge ends it after `LiveReady.idleSeconds`).
    case ping
    case bye

    public var json: String {
        let body: [String: Any]
        switch self {
        case .playing(let turnId, let index): body = ["type": "playing", "turn_id": turnId, "index": index]
        case .finished(let turnId, let index): body = ["type": "finished", "turn_id": turnId, "index": index]
        case .endTurn: body = ["type": "end_turn"]
        case .stop: body = ["type": "stop"]
        case .text(let text): body = ["type": "text", "text": text]
        case .ping: body = ["type": "ping"]
        case .bye: body = ["type": "bye"]
        }
        let data = (try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }
}

public struct LiveReady: Codable, Sendable, Equatable {
    /// The rate of the PCM both ways (24,000).
    public var sampleRate: Int
    /// False: her voice server is not connected; sentences come without audio.
    public var voice: Bool
    /// The Bridge ends his turn early when it hears he has finished (Smart Turn).
    public var smartTurn: Bool
    public var idleSeconds: Int

    enum CodingKeys: String, CodingKey {
        case sampleRate = "sample_rate", voice, smartTurn = "smart_turn", idleSeconds = "idle_s"
    }
}

/// One spoken sentence of hers.
public struct LiveSentence: Codable, Sendable, Equatable {
    public var turnId: String
    public var index: Int
    public var text: String
    public var emotion: String
    public var avatarState: String
    public var sampleRate: Int
    public var durationMs: Int
    /// The silence she leaves after this sentence.
    public var pauseAfterMs: Int
    public var audioBase64: String

    enum CodingKeys: String, CodingKey {
        case turnId = "turn_id", index, text, emotion, avatarState = "avatar_state", sampleRate = "sample_rate"
        case durationMs = "duration_ms", pauseAfterMs = "pause_after_ms", audioBase64 = "audio_base64"
    }

    /// 24 kHz mono 16-bit PCM; nil when this sentence has no voice (show the text, tell the Bridge it is finished).
    public var audio: Data? {
        audioBase64.isEmpty ? nil : Data(base64Encoded: audioBase64)
    }
}

public struct LiveFailure: Codable, Sendable, Equatable {
    /// "live_busy" | "openamika_down" | "idle" | "brain_error" | "live_failed"
    public var error: String
    public var message: String
    /// For "live_busy": "desktop" (her window on the PC), "browser", "phone" (another live client), "maintenance".
    public var owner: String?

    public init(error: String, message: String = "", owner: String? = nil) {
        self.error = error
        self.message = message
        self.owner = owner
    }

    /// False only for "brain_error": she could not answer this turn, the conversation goes on.
    public var endsSession: Bool { error != "brain_error" }
    /// Her seat on the PC is taken: trying again at once will not help.
    public var isBusy: Bool { error == "live_busy" }

    /// One line for the screen. The Bridge's own line when it sent one.
    public var userMessage: String {
        if !message.isEmpty { return message }
        switch error {
        case "live_busy": return "Amika is busy on the PC"
        case "openamika_down": return "Amika's PC is not answering"
        case "idle": return "The live conversation ended"
        case "brain_error": return "Amika could not answer. Try again."
        default: return "The live conversation ended"
        }
    }
}

/// What the Bridge sends on /live.
public enum LiveServerEvent: Sendable, Equatable {
    case ready(LiveReady)
    /// He started speaking (her voice should duck or stop: he is talking over her).
    case speechStart
    /// What speech to text has so far, at a short pause.
    case partial(String)
    /// The guess is void: he spoke on, or nothing was heard.
    case cancel
    /// His turn, final.
    case transcript(text: String, turnId: String)
    /// "thinking" | "speaking"
    case status(phase: String, turnId: String)
    case sentence(LiveSentence)
    case sentenceFailed(turnId: String, index: Int)
    /// Stop playing now and drop what is queued.
    case stopAudio
    case done(turnId: String, interrupted: Bool)
    /// The Bridge heard that he had finished and ended his turn early.
    case endOfTurn(probability: Double)
    /// That early end was wrong: he is still talking, the turn goes on.
    case stillTalking
    case error(LiveFailure)

    private struct Head: Decodable {
        var type: String
        var text: String?
        var turnId: String?
        var phase: String?
        var index: Int?
        var interrupted: Bool?
        var probability: Double?

        enum CodingKeys: String, CodingKey {
            case type, text, turnId = "turn_id", phase, index, interrupted, probability
        }
    }

    /// nil for a message this build does not know or cannot read (skipped, never an error).
    public static func decode(_ text: String) -> LiveServerEvent? {
        let data = Data(text.utf8)
        let decoder = JSONDecoder()
        guard let head = try? decoder.decode(Head.self, from: data) else { return nil }
        switch head.type {
        case "ready": return (try? decoder.decode(LiveReady.self, from: data)).map(LiveServerEvent.ready)
        case "speech_start": return .speechStart
        case "partial": return .partial(head.text ?? "")
        case "cancel": return .cancel
        case "transcript": return .transcript(text: head.text ?? "", turnId: head.turnId ?? "")
        case "status": return .status(phase: head.phase ?? "thinking", turnId: head.turnId ?? "")
        case "sentence": return (try? decoder.decode(LiveSentence.self, from: data)).map(LiveServerEvent.sentence)
        case "sentence_failed":
            guard let index = head.index else { return nil }
            return .sentenceFailed(turnId: head.turnId ?? "", index: index)
        case "stop_audio": return .stopAudio
        case "done": return .done(turnId: head.turnId ?? "", interrupted: head.interrupted ?? false)
        case "end_of_turn": return .endOfTurn(probability: head.probability ?? 0)
        case "still_talking": return .stillTalking
        case "error": return (try? decoder.decode(LiveFailure.self, from: data)).map(LiveServerEvent.error)
        default: return nil
        }
    }
}
