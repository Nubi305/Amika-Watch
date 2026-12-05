import Foundation
import Testing
@testable import AmikaCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/bridge/\(name)", withExtension: nil))
    return try Data(contentsOf: url)
}

func jsonObject(_ data: Data) throws -> NSDictionary {
    try #require(try JSONSerialization.jsonObject(with: data) as? NSDictionary)
}

@Suite("Contract with the Bridge (shared fixtures)")
struct ContractTests {
    @Test func decodesHealth() throws {
        let health = try JSONDecoder().decode(HealthResponse.self, from: try fixture("health.json"))
        #expect(health.status == "ok" && health.openamika == "mock" && health.serverTime == "2026-12-01T15:00:00-05:00")
    }

    @Test func decodesTalkReplyWithAudio() throws {
        let reply = try JSONDecoder().decode(TalkResponse.self, from: try fixture("talk_response.json"))
        #expect(reply.text.contains("Hi Amika") && !reply.fallback && reply.audioFormat == "pcm16_24k_mono")
        #expect((reply.audio?.count ?? 0) > 0)
        #expect(reply.emotion == "casual_neutral")
    }

    @Test func decodesFallbackReply() throws {
        let reply = try JSONDecoder().decode(TalkResponse.self, from: try fixture("talk_response_fallback.json"))
        #expect(reply.fallback && reply.audio == nil && reply.text == "Amika is sleeping, Bridge is up but brain is down")
        #expect(AvatarState(bridge: reply.avatarState) == .sad)
        #expect(reply.emotion.isEmpty)
    }

    @Test func replyFromAnOlderBridgeHasNoEmotion() throws {
        let json = Data(#"{"text":"hi","avatar_state":"happy"}"#.utf8)
        let reply = try JSONDecoder().decode(TalkResponse.self, from: json)
        #expect(reply.emotion == "" && AvatarState(bridge: reply.avatarState) == .happy)
    }

    @Test func decodesChatHistory() throws {
        let history = try JSONDecoder().decode(ChatHistory.self, from: try fixture("chat_history.json"))
        #expect(history.turns.map(\.role) == [.user, .amika] && history.turns.map(\.id) == [1, 2])
        #expect(history.turns[0].text == "Hi Amika" && history.turns[1].text.contains("I heard: Hi Amika"))
        #expect(history.turns.allSatisfy { $0.sessionId == "6F1C2D3E-0000-4000-8000-000000000001" && $0.date != nil })
    }

    @Test func unknownChatRoleReadsAsHers() throws {
        let json = Data(#"{"id":7,"session_id":"s","role":"system","text":"x","at":"2026-12-01T15:00:00-05:00"}"#.utf8)
        #expect(try JSONDecoder().decode(ChatTurn.self, from: json).role == .amika)
    }

    @Test func decodesDigest() throws {
        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_watch.json"))
        #expect(digest.needsReplyCount == 2 && digest.waitingCount == 1 && digest.moreCount == 0)
        #expect(digest.items.map(\.urgency) == [.needsReply, .needsReply, .waiting, .done])
        #expect(digest.items[0].source == .gmail && digest.items[1].source == .outlook)
        #expect(digest.items.allSatisfy { $0.receivedDate != nil })
    }

    @Test func decodesLookAndReply() throws {
        let look = try JSONDecoder().decode(LookResponse.self, from: try fixture("look_response.json"))
        #expect(look.photoTaken && look.photoDeleted && look.error.isEmpty)
        let reply = try JSONDecoder().decode(ReplyResponse.self, from: try fixture("reply_response.json"))
        #expect(reply.success && reply.error.isEmpty)
    }

    @Test func decodesAudioReply() throws {
        let reply = try JSONDecoder().decode(AudioResponse.self, from: try fixture("audio_response.json"))
        #expect(reply.transcript == "(mock transcript of 1.0 s of audio)" && reply.reply.text.contains("mock transcript"))
        #expect(!reply.reply.fallback && (reply.reply.audio?.count ?? 0) > 0)
    }

    @Test func audioRequestMatchesTheBridge() throws {
        let data = try fixture("audio_request.json")
        let decoded = try JSONDecoder().decode(AudioRequest.self, from: data)
        let rebuilt = AudioRequest(sessionId: decoded.sessionId, pcm: Data(base64Encoded: decoded.audioBase64)!, context: decoded.context,
                                   sampleRate: decoded.sampleRate ?? AudioFormat.replySampleRate)
        let mine = try jsonObject(try JSONEncoder().encode(rebuilt)).mutableCopy() as! NSMutableDictionary
        let theirs = try jsonObject(data).mutableCopy() as! NSMutableDictionary
        // The Bridge's example spells out null context fields; Swift leaves nil fields out. Same meaning to pydantic.
        let theirContext = (theirs["context"] as! NSDictionary).mutableCopy() as! NSMutableDictionary
        for (key, value) in theirContext where value is NSNull { theirContext.removeObject(forKey: key) }
        theirs["context"] = theirContext
        #expect(mine == theirs)
    }

    /// D-47: what this build's iPhone sends, decoded from the Bridge's own example (audio_request_16k.json).
    @Test func uploadIs16kAndMatchesTheBridge() throws {
        let data = try fixture("audio_request_16k.json")
        let decoded = try JSONDecoder().decode(AudioRequest.self, from: data)
        #expect(decoded.audioFormat == "pcm16_16k_mono" && decoded.sampleRate == 16_000)
        let pcm = Data(base64Encoded: decoded.audioBase64)!
        #expect(AudioFormat.uploadSeconds(ofBytes: pcm.count) == 1.0)
        let rebuilt = AudioRequest(sessionId: decoded.sessionId, pcm: pcm, context: decoded.context)  // the default rate
        let mine = try jsonObject(try JSONEncoder().encode(rebuilt)).mutableCopy() as! NSMutableDictionary
        let theirs = try jsonObject(data).mutableCopy() as! NSMutableDictionary
        let theirContext = (theirs["context"] as! NSDictionary).mutableCopy() as! NSMutableDictionary
        for (key, value) in theirContext where value is NSNull { theirContext.removeObject(forKey: key) }
        theirs["context"] = theirContext
        #expect(mine == theirs)
        #expect(decoded.provisional == nil)  // an ordinary turn says nothing of it
        // listen-ahead: a provisional clip says so, exactly as the Bridge's example
        let held = try fixture("audio_request_provisional.json")
        let heldDecoded = try JSONDecoder().decode(AudioRequest.self, from: held)
        #expect(heldDecoded.provisional == true)
        let heldRebuilt = AudioRequest(sessionId: heldDecoded.sessionId, pcm: Data(base64Encoded: heldDecoded.audioBase64)!,
                                       context: heldDecoded.context, provisional: true)
        let heldMine = try jsonObject(try JSONEncoder().encode(heldRebuilt)).mutableCopy() as! NSMutableDictionary
        let heldTheirs = try jsonObject(held).mutableCopy() as! NSMutableDictionary
        let heldContext = (heldTheirs["context"] as! NSDictionary).mutableCopy() as! NSMutableDictionary
        for (key, value) in heldContext where value is NSNull { heldContext.removeObject(forKey: key) }
        heldTheirs["context"] = heldContext
        #expect(heldMine == heldTheirs)
        // The older fixture still reads as 24 kHz.
        #expect(try JSONDecoder().decode(AudioRequest.self, from: try fixture("audio_request.json")).sampleRate == 24_000)
    }

    @Test(arguments: ["talk_request.json", "reply_request.json", "look_request.json"])
    func requestsEncodeExactlyAsTheBridgeExpects(name: String) throws {
        let data = try fixture(name)
        let reencoded: Data
        switch name {
        case "talk_request.json": reencoded = try JSONEncoder().encode(try JSONDecoder().decode(TalkRequest.self, from: data))
        case "reply_request.json": reencoded = try JSONEncoder().encode(try JSONDecoder().decode(ReplyRequest.self, from: data))
        default: reencoded = try JSONEncoder().encode(try JSONDecoder().decode(LookRequest.self, from: data))
        }
        #expect(try jsonObject(reencoded) == jsonObject(data))
    }

    @Test func unknownUrgencyReadsAsWaitingNeverNeedsReply() throws {
        let json = Data(#"{"id":"x","sender_name":"A","sender_email":"a@b.c","subject":"s","snippet":"p","urgency":"URGENT","urgency_reason":"r","received_at":"2026-12-01T15:00:00-05:00","source":"gmail"}"#.utf8)
        #expect(try JSONDecoder().decode(DigestItem.self, from: json).urgency == .waiting)  // D-53
        #expect(Urgency(wire: nil) == .waiting && Urgency(wire: "SUSPICIOUS") == .suspicious && Urgency(wire: "DONE") == .done)
    }
}

final class FakeTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [HTTPResponse]
    private var error: Error?
    private(set) var sent: [HTTPRequest] = []

    init(_ responses: [HTTPResponse] = [], error: Error? = nil) {
        self.responses = responses
        self.error = error
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        try lock.withLock {
            sent.append(request)
            if let error { throw error }
            return responses.isEmpty ? HTTPResponse(status: 500) : responses.removeFirst()
        }
    }
}

@Suite("BridgeClient")
struct BridgeClientTests {
    let base = URL(string: "http://192.168.1.10:8000")!
    let context = TalkContext(time: "2026-12-01T15:00:00-05:00")

    @Test func sendsKeyAndJSONAndDecodesReply() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("talk_response.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let reply = try await client.talk(TalkRequest(sessionId: "s", text: "Hi Amika", context: context))
        #expect(reply.text.contains("Hi Amika"))
        let request = try #require(transport.sent.first)
        #expect(request.url.absoluteString == "http://192.168.1.10:8000/talk" && request.method == "POST")
        #expect(request.headers["X-API-Key"] == "KEY" && request.headers["Content-Type"] == "application/json")
        // Her turn waits the Bridge's longest TALK_TIMEOUT_S + 5 s (intel-waits), not the client's 10 s default.
        #expect(request.timeout == BridgeClient.turnTimeout && BridgeClient.turnTimeout >= BridgeClient.longestBridgeTalkTimeout + 5)
    }

    @Test func audioPostsTheUtteranceAndReadsTheTranscript() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("audio_response.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let reply = try await client.audio(AudioRequest(sessionId: "s", pcm: Data([1, 0, 1, 0]), context: context))
        #expect(reply.transcript.contains("mock transcript"))
        let sent = try JSONSerialization.jsonObject(with: try #require(transport.sent.first?.body)) as? [String: Any]
        #expect(sent?["audio_base64"] as? String == "AQABAA==" && sent?["audio_format"] as? String == "pcm16_16k_mono")  // D-47
        #expect(transport.sent.first?.url.path == "/audio")
    }

    @Test func chatHistoryAsksForTheNewestLinesWithTheKey() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("chat_history.json")),
                                       HTTPResponse(status: 200, body: try fixture("chat_history.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let history = try await client.chatHistory(limit: 20)
        #expect(history.turns.count == 2)
        let request = try #require(transport.sent.first)
        #expect(request.method == "GET" && request.headers["X-API-Key"] == "KEY")
        #expect(request.url.absoluteString == "http://192.168.1.10:8000/chat/history?limit=20")
        _ = try await client.chatHistory(limit: 9_999)  // the Bridge keeps 500 at most
        #expect(transport.sent.last?.url.query == "limit=500")
    }

    @Test func healthIsSentWithoutTheKey() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("health.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        _ = try await client.health()
        #expect(transport.sent.first?.headers["X-API-Key"] == nil)
    }

    @Test func a503StillGivesHerFallbackLine() async throws {
        let transport = FakeTransport([HTTPResponse(status: 503, body: try fixture("talk_response_fallback.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let reply = try await client.talk(TalkRequest(sessionId: "s", text: "hi", context: context))
        #expect(reply.fallback)
    }

    @Test func authAndRateLimitAreTypedErrors() async throws {
        for (status, expected) in [(401, BridgeError.unauthorized), (429, .rateLimited), (500, .badStatus(500))] {
            let client = try BridgeClient(baseURL: base, apiKey: "K", transport: FakeTransport([HTTPResponse(status: status)]))
            await #expect(throws: expected) { _ = try await client.digest(device: .watch) }
        }
    }

    @Test func networkFailureIsUnreachable() async throws {
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: FakeTransport(error: URLError(.cannotConnectToHost)))
        do {
            _ = try await client.digest(device: .watch)
            Issue.record("expected an error")
        } catch let error as BridgeError {
            guard case .unreachable = error else { Issue.record("got \(error)"); return }
            #expect(error.userMessage == "Bridge offline - Check Mac is on")
        }
    }

    @Test func digestUsesETagAndHandles304() async throws {
        let transport = FakeTransport([
            HTTPResponse(status: 200, headers: ["etag": "\"abc\""], body: try fixture("digest_watch.json")),
            HTTPResponse(status: 304),
        ])
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: transport)
        guard case .fresh(let digest, let etag) = try await client.digest(device: .watch) else { Issue.record("not fresh"); return }
        #expect(digest.needsReplyCount == 2 && etag == "\"abc\"")
        #expect(try await client.digest(device: .phone, etag: etag) == .notModified)
        #expect(transport.sent[1].headers["If-None-Match"] == "\"abc\"")
        #expect(transport.sent[1].url.absoluteString.hasSuffix("/hourly-digest?device=phone"))
    }

    @Test func forcedRefreshSkipsTheETag() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("digest_watch.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: transport)
        _ = try await client.digest(device: .watch, etag: "\"abc\"", forceRefresh: true)
        #expect(transport.sent[0].headers["If-None-Match"] == nil)
        #expect(transport.sent[0].url.absoluteString.hasSuffix("force_refresh=true"))
    }

    @Test func garbageBodyIsInvalidResponse() async throws {
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: FakeTransport([HTTPResponse(status: 200, body: Data("nope".utf8))]))
        await #expect(throws: BridgeError.invalidResponse) { _ = try await client.health() }
    }

    @Test func urlPolicyAllowsHTTPOnlyOnTheLAN() throws {
        #expect(BridgeURLPolicy.check(URL(string: "https://pc.tail1234.ts.net:8000")!) == .ok)
        for lan in ["http://192.168.1.10:8000", "http://10.0.0.5:8000", "http://172.20.1.1:8000", "http://my-pc.local:8000"] {
            #expect(BridgeURLPolicy.check(URL(string: lan)!) == .lanHTTP(warning: BridgeURLPolicy.lanWarning), "\(lan)")
        }
        for bad in ["http://203.0.113.7:8000", "http://pc.tail1234.ts.net:8000", "http://172.32.0.1:8000", "ftp://192.168.1.10"] {
            guard case .rejected = BridgeURLPolicy.check(URL(string: bad)!) else { Issue.record("allowed \(bad)"); continue }
        }
        #expect(throws: BridgeError.self) { try BridgeClient(baseURL: URL(string: "http://203.0.113.7:8000")!, apiKey: "K", transport: FakeTransport()) }
    }
}
