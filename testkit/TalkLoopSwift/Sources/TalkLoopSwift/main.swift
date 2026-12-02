// Drives a running Bridge with AmikaCore's own BridgeClient and URLSessionTransport: GET /health, POST /talk,
// POST /audio (a spoken line from a 24 kHz mono 16-bit WAV file). Every response is decoded by the app's models,
// so a field the live Bridge sends differently from the fixtures fails here. Prints one JSON line per step and a
// summary; exits 1 when any step fails.
//
//   BRIDGE_URL=http://127.0.0.1:8000 BRIDGE_API_KEY=... LINE_WAV=line.wav swift run TalkLoopSwift
import AmikaCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct Failure: Error, CustomStringConvertible { let description: String }

/// The PCM samples of a plain 16-bit PCM WAV file (the `data` chunk).
func pcmOfWAV(_ data: Data) throws -> Data {
    let bytes = [UInt8](data)
    guard bytes.count > 12, String(decoding: bytes[0..<4], as: UTF8.self) == "RIFF" else { throw Failure(description: "not a WAV file") }
    var offset = 12
    while offset + 8 <= bytes.count {
        let id = String(decoding: bytes[offset..<offset + 4], as: UTF8.self)
        let size = Int(bytes[offset + 4]) | Int(bytes[offset + 5]) << 8 | Int(bytes[offset + 6]) << 16 | Int(bytes[offset + 7]) << 24
        if id == "data" { return Data(bytes[(offset + 8)..<min(bytes.count, offset + 8 + size)]) }
        offset += 8 + size + (size % 2)
    }
    throw Failure(description: "WAV file has no data chunk")
}

func line(_ fields: [String: Any]) {
    if let json = try? JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys]) {
        print(String(decoding: json, as: UTF8.self))
    }
}

let env = ProcessInfo.processInfo.environment
guard let urlText = env["BRIDGE_URL"], let url = URL(string: urlText), let key = env["BRIDGE_API_KEY"] else {
    FileHandle.standardError.write(Data("set BRIDGE_URL and BRIDGE_API_KEY (and LINE_WAV for /audio)\n".utf8))
    exit(2)
}
let timeout = Double(env["TALK_TIMEOUT_S"] ?? "") ?? 60
let client = try BridgeClient(baseURL: url, apiKey: key, transport: URLSessionTransport(), timeout: timeout + 5)
let context = TalkContext(time: ISO8601DateFormatter().string(from: Date()), device: "watch")
var failures: [String] = []

@MainActor func step(_ name: String, _ body: () async throws -> [String: Any]) async {
    let started = Date()
    do {
        var fields = try await body()
        fields["step"] = name
        fields["ok"] = true
        fields["ms"] = Int(Date().timeIntervalSince(started) * 1000)
        line(fields)
    } catch {
        failures.append(name)
        line(["step": name, "ok": false, "error": String(describing: error)])
    }
}

await step("health") {
    let health = try await client.health()
    guard health.openamika == "up" else { throw Failure(description: "openamika is \(health.openamika)") }
    return ["openamika": health.openamika, "version": health.version]
}

await step("talk") {
    let reply = try await client.talk(TalkRequest(sessionId: "talkloop-swift", text: "Hi Amika, say hello in one short sentence.",
                                                  context: context))
    guard !reply.fallback, !reply.text.isEmpty else { throw Failure(description: "fallback reply: \(reply.error)") }
    let audioBytes = reply.audioBase64.flatMap { Data(base64Encoded: $0) }?.count ?? 0
    guard audioBytes > 0, audioBytes % 2 == 0 else { throw Failure(description: "no PCM16 audio in the reply") }
    return ["reply_chars": reply.text.count, "audio_bytes": audioBytes, "audio_format": reply.audioFormat,
            "avatar_state": reply.avatarState, "emotion": reply.emotion]
}

if let path = env["LINE_WAV"] {
    await step("audio") {
        let pcm = try pcmOfWAV(try Data(contentsOf: URL(fileURLWithPath: path)))
        let (reply, timing) = try await client.audioTimed(AudioRequest(sessionId: "talkloop-swift", pcm: pcm, context: context))
        guard !reply.reply.fallback, !reply.transcript.isEmpty else { throw Failure(description: "fallback reply: \(reply.reply.error)") }
        guard Set(timing.keys).isSuperset(of: ["stt", "brain"]) else { throw Failure(description: "Server-Timing missing stages: \(timing)") }
        return ["transcript": reply.transcript, "reply_chars": reply.reply.text.count,
                "audio_bytes": reply.reply.audioBase64.flatMap { Data(base64Encoded: $0) }?.count ?? 0,
                "timing": timing]
    }
}

line(["summary": true, "failures": failures])
exit(failures.isEmpty ? 0 : 1)
