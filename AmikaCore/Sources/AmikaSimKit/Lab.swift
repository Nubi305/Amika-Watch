import AmikaCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Adds a home Wi-Fi hop around a real HTTP call: half the round trip plus the body at LAN speed, each way. Real sleeps.
public final class LANTransport: HTTPTransport, @unchecked Sendable {
    private let inner: HTTPTransport
    private let profile: LinkProfile
    private let lock = NSLock()
    private var _last: (up: Double, down: Double) = (0, 0)

    public init(inner: HTTPTransport, profile: LinkProfile) {
        self.inner = inner
        self.profile = profile
    }

    /// Simulated seconds added on the last call: upload, download.
    public var last: (up: Double, down: Double) { lock.withLock { _last } }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        let up = profile.lanRttMs / 2000 + Double(request.body?.count ?? 0) / profile.lanUpBytesPerSecond
        try await Task.sleep(nanoseconds: UInt64(up * 1e9))
        let response = try await inner.send(request)
        let down = profile.lanRttMs / 2000 + Double(response.body.count) / profile.lanDownBytesPerSecond
        try await Task.sleep(nanoseconds: UInt64(down * 1e9))
        lock.withLock { _last = (up, down) }
        return response
    }
}

public struct RunRecord: Codable, Sendable {
    public var utteranceS: Double
    public var run: Int
    /// Stop speaking -> the iPhone has the whole utterance.
    public var uplinkTailMs: Double?
    /// The Bridge hop as the iPhone sees it (real HTTP + simulated LAN), and its parts.
    public var bridgeMs: Double?
    public var lanUpMs: Double?
    public var lanDownMs: Double?
    public var sttMs: Double?
    public var brainMs: Double?
    public var ttsMs: Double?
    /// Bridge hop minus LAN and the fake's own delays: HTTP, JSON, base64, Bridge code. Measured on this machine.
    public var bridgeOtherMs: Double?
    /// iPhone starts relaying -> the Watch plays the first sample.
    public var downlinkMs: Double?
    /// Stop speaking -> first audio sample plays on the Watch. nil = it never played (a hang).
    public var totalMs: Double?
    public var upRetransmits: Int
    public var downRetransmits: Int
    public var stalls: Int
    public var error: String?
    /// Whether the Watch reached the end of her reply; false counts as a hang in the gate (review B2).
    public var replyFinished: Bool?
    /// How many times the iPhone called the Bridge for this utterance; above 1 fails the gate (review B1).
    public var bridgeCalls: Int?
    /// Chunks of her voice the Watch skipped as lost, and how many of those had come in time (re-review B1).
    public var voiceSkipped: Int?
    public var skippedInTime: Int?
}

public struct LabMeta: Codable, Sendable {
    public var profile: LinkProfile
    public var profileSummary: String
    public var policy: RelayPolicy
    public var endpoint: String
    public var assumedDelays: String
    public var seed: UInt64
    public var note: String
}

public struct LabResult: Codable, Sendable {
    public var meta: LabMeta
    public var runs: [RunRecord]
}

private struct SimLast: Decodable {
    var sttMs: Double
    var brainMs: Double
    var ttsMs: Double
    var assumed: String
    enum CodingKeys: String, CodingKey { case sttMs = "stt_ms", brainMs = "brain_ms", ttsMs = "tts_ms", assumed }
}

public struct Lab {
    public var baseURL: URL
    public var apiKey: String
    public var profile: LinkProfile
    public var policy: RelayPolicy
    public var seed: UInt64
    /// "/audio" (the product route) or "/sim/audio-stream" (the lab's sentence-first prototype).
    public var endpoint: String = "/audio"
    private let http: HTTPTransport

    public init(baseURL: URL, apiKey: String, profile: LinkProfile, policy: RelayPolicy, seed: UInt64,
                http: HTTPTransport = URLSessionTransport()) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.profile = profile
        self.policy = policy
        self.seed = seed
        self.http = http
    }

    private func simLast() async -> SimLast? {
        guard let url = URL(string: "sim/last", relativeTo: baseURL) else { return nil }
        guard let (data, _) = try? await URLSession.shared.data(from: url.absoluteURL) else { return nil }
        return try? JSONDecoder().decode(SimLast.self, from: data)
    }

    public func run(lengths: [Double], runs: Int, progress: (String) -> Void = { _ in }) async throws -> LabResult {
        let lan = LANTransport(inner: http, profile: profile)
        let client = try BridgeClient(baseURL: baseURL, apiKey: apiKey, transport: lan, timeout: 30)
        var rng = SeededRandom(seed: seed)
        var records: [RunRecord] = []
        _ = try? await client.health()  // warm the connection like an app that is already running
        for length in lengths {
            for index in 0..<runs {
                if endpoint == "/audio" {
                    records.append(await one(length: length, index: index, client: client, lan: lan, rng: &rng))
                } else {
                    records.append(await streamed(length: length, index: index, rng: &rng))
                }
            }
            let done = records.filter { $0.utteranceS == length }.compactMap(\.totalMs).sorted()
            progress(String(format: "%5.1f s utterance: %d runs, p50 %.0f ms", length, runs, done.isEmpty ? .nan : done[done.count / 2]))
        }
        let assumed = await simLast()?.assumed ?? "unknown (the Bridge has no /sim/last: not the lab's fake)"
        let meta = LabMeta(profile: profile, profileSummary: profile.summary, policy: policy, endpoint: endpoint, assumedDelays: assumed,
                           seed: seed, note: "simulated, not measured on devices")
        return LabResult(meta: meta, runs: records)
    }

    func one(length: Double, index: Int, client: BridgeClient, lan: LANTransport, rng: inout SeededRandom) async -> RunRecord {
        var record = RunRecord(utteranceS: length, run: index, upRetransmits: 0, downRetransmits: 0, stalls: 0)
        let up = simulateUplink(seconds: length, profile: profile, policy: policy, rng: &rng)
        record.upRetransmits = up.retransmits
        record.bridgeCalls = up.bridgeCalls
        guard let ready = up.phoneReadyAt else { record.error = "uplink_hang"; return record }
        record.uplinkTailMs = (ready - length) * 1000
        let context = TalkContext(time: "2026-12-02T12:00:00-05:00", timezone: "America/New_York", device: "watch")
        let clock = ContinuousClock()
        let started = clock.now
        let reply: TalkResponse
        do {
            reply = try await client.audio(AudioRequest(sessionId: "lab", pcm: up.pcm, context: context)).reply
        } catch {
            record.error = "bridge: \(error)"
            return record
        }
        let elapsed = clock.now - started
        let bridge = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        record.bridgeMs = bridge * 1000
        record.lanUpMs = lan.last.up * 1000
        record.lanDownMs = lan.last.down * 1000
        if let s = await simLast() {
            record.sttMs = s.sttMs
            record.brainMs = s.brainMs
            record.ttsMs = s.ttsMs
            record.bridgeOtherMs = bridge * 1000 - record.lanUpMs! - record.lanDownMs! - s.sttMs - s.brainMs - s.ttsMs
        }
        let down = simulateDownlink(reply: reply, start: ready + bridge, profile: profile, policy: policy, rng: &rng)
        record.downRetransmits = down.retransmits
        record.stalls = down.stalls
        record.replyFinished = down.finished
        record.voiceSkipped = down.voiceSkipped
        record.skippedInTime = down.skippedInTime
        guard let first = down.firstVoiceAt else { record.error = "downlink_hang"; return record }
        record.downlinkMs = (first - ready - bridge) * 1000
        record.totalMs = (first - length) * 1000
        return record
    }

    /// The same turn through the lab's streaming prototype: the iPhone relays each sentence's voice as it arrives.
    func streamed(length: Double, index: Int, rng: inout SeededRandom) async -> RunRecord {
        var record = RunRecord(utteranceS: length, run: index, upRetransmits: 0, downRetransmits: 0, stalls: 0)
        let up = simulateUplink(seconds: length, profile: profile, policy: policy, rng: &rng)
        record.upRetransmits = up.retransmits
        record.bridgeCalls = up.bridgeCalls
        guard let ready = up.phoneReadyAt else { record.error = "uplink_hang"; return record }
        record.uplinkTailMs = (ready - length) * 1000
        let context = TalkContext(time: "2026-12-02T12:00:00-05:00", timezone: "America/New_York", device: "watch")
        let body: Data
        do {
            let encoder = JSONEncoder()
            body = try encoder.encode(AudioRequest(sessionId: "lab", pcm: up.pcm, context: context))
        } catch {
            record.error = "encode"
            return record
        }
        var request = URLRequest(url: URL(string: "sim/audio-stream", relativeTo: baseURL)!.absoluteURL, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        let status: Int, events: [TimedEvent]
        do {
            (status, events) = try await SSEProbe().run(request)
        } catch {
            record.error = "bridge: \(error)"
            return record
        }
        guard status == 200 else { record.error = "status \(status)"; return record }
        // The LAN in virtual time: the upload delays the whole stream; each event then crosses at LAN speed.
        let lanUp = profile.lanRttMs / 2000 + Double(body.count) / profile.lanUpBytesPerSecond
        var downFree = 0.0
        var sentences: [(arrival: Double, text: String, pcm: Data)] = []
        struct Sentence: Decodable { var text: String; var audio_base64: String? }
        for e in events {
            downFree = max(downFree, ready + lanUp + e.at) + Double(e.bytes) / profile.lanDownBytesPerSecond
            guard e.name == "sentence", let s = try? JSONDecoder().decode(Sentence.self, from: e.data) else { continue }
            sentences.append((downFree + profile.lanRttMs / 2000, s.text, s.audio_base64.flatMap { Data(base64Encoded: $0) } ?? Data()))
        }
        guard let firstArrival = sentences.first?.arrival else { record.error = "no sentence"; return record }
        record.lanUpMs = lanUp * 1000
        record.bridgeMs = (firstArrival - ready) * 1000  // until her first sentence is on the iPhone
        if let s = await simLast() {
            record.sttMs = s.sttMs
            record.brainMs = s.brainMs
            record.ttsMs = s.ttsMs
            let firstEvent = events.first { $0.name == "sentence" }!
            record.lanDownMs = (firstArrival - ready - lanUp - firstEvent.at) * 1000
            record.bridgeOtherMs = firstEvent.at * 1000 - s.sttMs - s.brainMs - s.ttsMs
        }
        let down = simulateStreamDownlink(sentences: sentences, profile: profile, policy: policy, rng: &rng)
        record.downRetransmits = down.retransmits
        record.stalls = down.stalls
        record.replyFinished = down.finished
        record.voiceSkipped = down.voiceSkipped
        record.skippedInTime = down.skippedInTime
        guard let first = down.firstVoiceAt else { record.error = "downlink_hang"; return record }
        record.downlinkMs = (first - firstArrival) * 1000
        record.totalMs = (first - length) * 1000
        return record
    }
}
