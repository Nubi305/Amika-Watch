import Foundation
import Testing
@testable import AmikaCore

/// Hands the body over in pieces, like a real connection; records what was asked and whether it was cancelled.
final class ChunkedTransport: HTTPStreamTransport, @unchecked Sendable {
    private let lock = NSLock()
    private let status: Int
    private let chunks: [Data]
    private let hangAfterChunks: Bool
    private(set) var sent: [HTTPRequest] = []
    private(set) var cancelled = false

    init(status: Int = 200, chunks: [Data], hangAfterChunks: Bool = false) {
        self.status = status
        self.chunks = chunks
        self.hangAfterChunks = hangAfterChunks
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        lock.withLock { sent.append(request) }
        return HTTPResponse(status: 200, body: Data(#"{"stopped":true,"state":"in_flight"}"#.utf8))
    }

    func stream(_ request: HTTPRequest) async throws -> HTTPStreamResponse {
        lock.withLock { sent.append(request) }
        let chunks = self.chunks, hang = hangAfterChunks
        let body = AsyncThrowingStream<Data, Error> { continuation in
            for chunk in chunks { continuation.yield(chunk) }
            if !hang { continuation.finish() }
            continuation.onTermination = { [weak self] _ in self?.lock.withLock { self?.cancelled = true } }
        }
        return HTTPStreamResponse(status: status, body: body)
    }

    var wasCancelled: Bool { lock.withLock { cancelled } }
}

@Suite("Streamed talk: events from the Bridge (shared fixtures)")
struct StreamEventsTests {
    let base = URL(string: "http://192.168.1.10:8000")!
    let request = TalkRequest(sessionId: "s", text: "Hi Amika", context: TalkContext(time: "2026-12-01T15:00:00-05:00"))

    func collect(_ stream: AsyncThrowingStream<StreamEvent, Error>) async throws -> [StreamEvent] {
        var events: [StreamEvent] = []
        for try await event in stream { events.append(event) }
        return events
    }

    @Test func theMockBridgeStream() throws {
        var parser = StreamEventParser()
        let events = parser.feed(try fixture("talk_stream_mock.sse"))
        #expect(events.count == 5 && parser.malformed == 0)
        #expect(events[0] == .status(StreamStatus(phase: "thinking")))
        #expect(events[1] == .text("Hi, it's Amika (mock Bridge). I heard: Hi Amika"))
        guard case .sentence(let sentence) = events[3], case .done(let done) = events[4] else {
            Issue.record("expected sentence then done")
            return
        }
        #expect(sentence.index == 0 && sentence.audio?.count == 48 && sentence.avatarState == "talking")
        #expect(done.text == sentence.text && !done.fallback && !done.interrupted && done.timing.firstAudioMs == 5.0)
        #expect(parser.finish().isEmpty)
    }

    @Test func everyEventOfALiveStreamAndTheKeepAliveIsSkipped() throws {
        var parser = StreamEventParser()
        let events = parser.feed(try fixture("talk_stream_live.sse"))
        #expect(parser.malformed == 0)
        #expect(events.count == 11)
        #expect(events[0] == .transcript("What time is it?"))
        #expect(events[2] == .tool(StreamTool(jobId: "j-new", server: "hermes", state: "running", line: "Reading reviews")))
        #expect(events[3] == .status(StreamStatus(phase: "tool", detail: "Reading reviews")))
        guard case .approval(let approval) = events[4], case .sentence(let first) = events[7],
              case .sentence(let second) = events[9], case .done(let done) = events[10] else {
            Issue.record("unexpected order: \(events)")
            return
        }
        #expect(approval.id == "call-p9" && approval.source == .openamikaCall && approval.risk == .high)
        #expect(first.audio?.count == 48 && first.emotion == "casual_smile")
        #expect(second.index == 1 && second.audio == nil)  // her voice failed for it: the Watch reads it
        #expect(done.transcript == "What time is it?" && done.text == "Hi! It is three o'clock.")
        #expect(done.timing == StreamTiming(sttMs: 412.5, brainMs: 1830.2, ttsMs: 950.0, firstAudioMs: 1502.3))
        #expect(events.last?.isLast == true && !events[9].isLast)
    }

    @Test func errorAndInterruptedStreams() throws {
        var parser = StreamEventParser()
        let failed = parser.feed(try fixture("talk_stream_error.sse"))
        #expect(failed.last == .error(StreamFailure(error: "openamika_down", fallbackText: "Amika is sleeping, Bridge is up but brain is down")))
        #expect(failed.last?.isLast == true)
        guard case .done(let done) = parser.feed(try fixture("talk_stream_interrupted.sse")).first else {
            Issue.record("expected done")
            return
        }
        #expect(done.interrupted && done.text == "Hi! It is" && done.timing.brainMs == 1830.2 && done.timing.firstAudioMs == nil)
    }

    @Test func bytesMayArriveSplitAnywhere() throws {
        let whole = try fixture("talk_stream_live.sse") + Data("event: text\ndata: {\"delta\":\"caf\u{e9} \u{1F60A}\"}\n\n".utf8)
        var reference = StreamEventParser()
        let expected = reference.feed(whole)
        #expect(expected.last == .text("caf\u{e9} \u{1F60A}"))
        for size in [1, 2, 3, 7, 64, 1000] {
            var parser = StreamEventParser()
            var events: [StreamEvent] = []
            var offset = 0
            while offset < whole.count {
                let end = min(offset + size, whole.count)
                events += parser.feed(whole.subdata(in: offset..<end))
                offset = end
            }
            #expect(events == expected, "chunks of \(size) bytes")
        }
    }

    @Test func carriageReturnsUnknownEventsBadDataAndAMissingLastBlankLine() {
        var parser = StreamEventParser()
        var events = parser.feed(Data("event: status\r\ndata: {\"phase\":\"thinking\",\"detail\":\"\"}\r\n\r\n".utf8))
        events += parser.feed(Data("event: hologram\ndata: {\"x\":1}\n\n".utf8))  // a newer Bridge
        events += parser.feed(Data("event: sentence\ndata: {not json}\n\n".utf8))
        events += parser.feed(Data("data: {\"delta\":\"no event name\"}\n\n: keepalive\n\n".utf8))
        events += parser.feed(Data("event:text\ndata:{\"delta\":\"tight\"}\n\n".utf8))
        events += parser.feed(Data("event: done\ndata: {\"text\":\"Bye\"}".utf8))
        #expect(events == [.status(StreamStatus(phase: "thinking")), .text("tight")])
        #expect(parser.malformed == 1)
        #expect(parser.finish() == [.done(StreamDone(text: "Bye"))])
        #expect(parser.finish().isEmpty)
    }

    @Test func clientStreamsEventsAsChunksArrive() async throws {
        let body = try fixture("talk_stream_live.sse")
        let cut = body.count / 2
        let transport = ChunkedTransport(chunks: [body.subdata(in: 0..<cut), body.subdata(in: cut..<body.count)])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let events = try await collect(client.talkStream(request))
        #expect(events.count == 11 && events.last?.isLast == true)
        let sent = try #require(transport.sent.first)
        #expect(sent.method == "POST" && sent.url.absoluteString == "http://192.168.1.10:8000/talk/stream")
        #expect(sent.headers["X-API-Key"] == "KEY" && sent.headers["Accept"] == "text/event-stream")
        #expect(sent.timeout == BridgeClient.streamIdleTimeout)
        #expect(try jsonObject(try #require(sent.body))["text"] as? String == "Hi Amika")
    }

    @Test func audioStreamPostsTheUtterance() async throws {
        let transport = ChunkedTransport(chunks: [try fixture("talk_stream_live.sse")])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let audio = try JSONDecoder().decode(AudioRequest.self, from: try fixture("audio_request.json"))
        let events = try await collect(client.audioStream(audio))
        #expect(events.first == .transcript("What time is it?"))
        #expect(transport.sent.first?.url.path == "/audio/stream")
    }

    @Test func nothingAfterDoneIsDeliveredAndTheConnectionIsLetGo() async throws {
        let extra = Data("event: text\ndata: {\"delta\":\"late\"}\n\n".utf8)
        let transport = ChunkedTransport(chunks: [try fixture("talk_stream_interrupted.sse") + extra], hangAfterChunks: true)
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let events = try await collect(client.talkStream(request))
        #expect(events.count == 1 && events[0].isLast)
    }

    @Test func aStreamThatBreaksOffBeforeDoneThrows() async throws {
        let whole = try fixture("talk_stream_live.sse")
        let transport = ChunkedTransport(chunks: [whole.subdata(in: 0..<200)])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        var seen = 0
        await #expect(throws: BridgeError.self) {
            for try await _ in client.talkStream(request) { seen += 1 }
        }
        #expect(seen >= 1)
    }

    @Test func refusalsThrowBeforeAnyEvent() async throws {
        for (status, expected) in [(401, BridgeError.unauthorized), (429, .rateLimited), (500, .badStatus(500))] {
            let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: ChunkedTransport(status: status, chunks: []))
            await #expect(throws: expected) { _ = try await collect(client.talkStream(request)) }
        }
    }

    @Test func droppingTheStreamCancelsTheRequest() async throws {
        let first = Data("event: status\ndata: {\"phase\":\"thinking\",\"detail\":\"\"}\n\n".utf8)
        let transport = ChunkedTransport(chunks: [first], hangAfterChunks: true)
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let reader = Task {
            for try await _ in client.talkStream(request) {}
        }
        for _ in 0..<120_000 where transport.sent.isEmpty { try await Task.sleep(nanoseconds: 5_000_000) }
        reader.cancel()
        _ = await reader.result
        for _ in 0..<120_000 where !transport.wasCancelled { try await Task.sleep(nanoseconds: 5_000_000) }
        #expect(transport.wasCancelled)  // the Bridge sees the stream close: that is its Stop
    }

    @Test func aTransportThatCannotStreamStillDeliversTheEvents() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("talk_stream_mock.sse"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        #expect(try await collect(client.talkStream(request)).count == 5)
    }

    @Test func stopRequestAndResponse() async throws {
        let stop = try JSONDecoder().decode(TalkStopRequest.self, from: try fixture("talk_stop_request.json"))
        #expect(stop.playedMs == 1200 && !stop.sessionId.isEmpty)
        let encoded = try jsonObject(try JSONEncoder().encode(TalkStopRequest(sessionId: "s")))
        #expect(encoded["session_id"] as? String == "s" && encoded["played_ms"] == nil)
        let answer = try JSONDecoder().decode(TalkStopResponse.self, from: try fixture("talk_stop_response.json"))
        #expect(answer == TalkStopResponse(stopped: false, state: "none"))
        let transport = ChunkedTransport(chunks: [])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        #expect(try await client.stopTalk(sessionId: "s", playedMs: 900) == TalkStopResponse(stopped: true, state: "in_flight"))
        let sent = try #require(transport.sent.first)
        #expect(sent.url.path == "/talk/stop")
        #expect(try jsonObject(try #require(sent.body))["played_ms"] as? Int == 900)
    }
}
