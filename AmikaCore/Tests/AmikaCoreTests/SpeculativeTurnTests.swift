import Foundation
import Testing
@testable import AmikaCore

@Suite("Listen-ahead: a provisional end starts her ears and mind; she speaks only at the confirmed end")
struct SpeculativeTurnTests {
    private func pcm(seconds: Double, peak: Int16, rate: Int = AudioFormat.uploadSampleRate) -> Data {
        let frames = Int(seconds * Double(rate))
        var samples = [Int16](repeating: 0, count: frames)
        for i in stride(from: 0, to: frames, by: 2) { samples[i] = peak.littleEndian }
        return samples.withUnsafeBytes { Data($0) }
    }

    private var speech: Data { pcm(seconds: 0.2, peak: 8_000) }
    private var quiet: Data { pcm(seconds: 0.2, peak: 50) }

    /// Feeds chunks in order, the last one final; returns every action with the index of the chunk that caused it.
    private func run(_ chunks: [Data], guessAfter: TimeInterval = VoiceActivity.pauseToGuess)
        -> [(Int, SpeculativeTurn.Action)] {
        var turn = SpeculativeTurn(guessAfter: guessAfter)
        var out: [(Int, SpeculativeTurn.Action)] = []
        for (i, data) in chunks.enumerated() {
            for action in turn.add(index: i, data: data, isFinal: i == chunks.count - 1) { out.append((i, action)) }
        }
        return out
    }

    @Test func thePauseToGuessIsHalfASecondAndTheConfirmedEndIsUnchanged() {
        #expect(VoiceActivity.pauseToGuess == 0.5)
        #expect(VoiceActivity.silenceToEnd == 1.5)
        #expect(MicStop.tail == 0.3)
    }

    @Test func voiceActivityGuessesOncePerPauseAndStillEndsAtOneAndAHalfSeconds() {
        var vad = VoiceActivity(startedAt: 0)
        #expect(!vad.feed(peak: 100, at: 1).pauseGuessed)  // no speech yet
        #expect(vad.feed(peak: 5_000, at: 2.0).voiced)
        #expect(!vad.feed(peak: 100, at: 2.4).pauseGuessed)
        do { let r = vad.feed(peak: 100, at: 2.5); #expect(r.pauseGuessed && !r.speechEnded) }
        #expect(!vad.feed(peak: 100, at: 2.8).pauseGuessed)  // once per pause
        #expect(vad.feed(peak: 5_000, at: 3.0).voiced)  // he went on
        do { let r = vad.feed(peak: 100, at: 3.5); #expect(r.pauseGuessed) }  // the next pause guesses again
        do { let r = vad.feed(peak: 100, at: 4.5); #expect(r.speechEnded && !r.pauseGuessed) }
    }

    @Test func aFinishedTalkStartsAtTheGuessAndIsConfirmedByTheFinalChunk() {
        // 0.6 s of speech, then quiet until the Watch's confirmed end (1.5 s) and its 0.3 s tail
        let actions = run([speech, speech, speech] + Array(repeating: quiet, count: 9))
        #expect(actions.count == 2)
        #expect(actions[0].0 == 5 && actions[0].1 == .start(attempt: 1, chunks: 6))  // 0.6 s of quiet in chunk 5
        #expect(actions[1].0 == 11 && actions[1].1 == .confirm(attempt: 1))
    }

    @Test func heWentOnDropsTheTurnAndTheNextGuessCarriesTheWholeClip() {
        let chunks = [speech, speech] + Array(repeating: quiet, count: 4) + [speech, speech]
            + Array(repeating: quiet, count: 9)
        let actions = run(chunks).map(\.1)
        #expect(actions == [.start(attempt: 1, chunks: 5), .drop(attempt: 1), .start(attempt: 2, chunks: 11),
                            .confirm(attempt: 2)])
    }

    @Test func voiceInTheStopTailDropsTheTurnAndTheWholeClipGoesAsBefore() {
        let actions = run([speech, speech] + Array(repeating: quiet, count: 4) + [speech]).map(\.1)
        #expect(actions == [.start(attempt: 1, chunks: 5), .drop(attempt: 1), .sendWhole])
    }

    @Test func aStopWithNoPauseSendsTheWholeClipAsBefore() {
        // finger up while still speaking: no guess ever stood
        #expect(run([speech, speech, speech]).map(\.1) == [.sendWhole])
    }

    @Test func chunksOutOfOrderAreJudgedInOrder() {
        var turn = SpeculativeTurn()
        #expect(turn.add(index: 0, data: speech, isFinal: false).isEmpty)
        #expect(turn.add(index: 2, data: quiet, isFinal: false).isEmpty)
        #expect(turn.add(index: 3, data: quiet, isFinal: true).isEmpty)  // chunk 1 missing
        // the gap fills: 0.5 s of quiet is reached in chunk 3, the final one
        #expect(turn.add(index: 1, data: quiet, isFinal: false) == [.start(attempt: 1, chunks: 4), .confirm(attempt: 1)])
        #expect(turn.add(index: 4, data: speech, isFinal: false).isEmpty)  // after the end: nothing
    }

    @Test func aFailedProvisionalTurnFallsBackToTheWholeClip() {
        var turn = SpeculativeTurn()
        _ = turn.add(index: 0, data: speech, isFinal: false)
        #expect(turn.add(index: 1, data: quiet, isFinal: false).isEmpty)
        #expect(turn.add(index: 2, data: quiet, isFinal: false).isEmpty)  // 0.4 s of quiet
        #expect(turn.add(index: 3, data: quiet, isFinal: false) == [.start(attempt: 1, chunks: 4)])
        #expect(turn.failed(attempt: 2).isEmpty)  // not the standing one
        #expect(turn.failed(attempt: 1).isEmpty)
        #expect(turn.standing == nil)
        #expect(turn.add(index: 4, data: quiet, isFinal: true) == [.sendWhole])
    }

    @Test func theGuessCanBeSetByMeasurement() {
        let actions = run([speech] + Array(repeating: quiet, count: 4), guessAfter: 0.4)
        #expect(actions.first?.1 == .start(attempt: 1, chunks: 3))
    }

    @Test func theConfirmCallPostsTheSession() async throws {
        struct Canned: HTTPTransport {
            let sent = Box()
            final class Box: @unchecked Sendable { var requests: [HTTPRequest] = [] }
            func send(_ request: HTTPRequest) async throws -> HTTPResponse {
                sent.requests.append(request)
                return HTTPResponse(status: 200, body: Data(#"{"confirmed":true}"#.utf8))
            }
        }
        let transport = Canned()
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.20:8000")!, apiKey: "KEY", transport: transport)
        #expect(try await client.confirmTalk(sessionId: "s1"))
        let sent = try #require(transport.sent.requests.first)
        #expect(sent.url.path == "/talk/confirm" && sent.method == "POST")
        let body = try JSONSerialization.jsonObject(with: try #require(sent.body)) as? [String: String]
        #expect(body == ["session_id": "s1"])
    }

    @Test func aHeldTalkBuffersUntilReadAndCancelClosesItsSource() async throws {
        final class Flag: @unchecked Sendable { var closed = false }
        let flag = Flag()
        let (source, feed) = AsyncThrowingStream<StreamEvent, Error>.makeStream()
        feed.onTermination = { _ in flag.closed = true }
        let held = HeldTalk(attempt: 1, source: source)
        feed.yield(.transcript("and, um, then"))
        feed.finish()
        var got: [StreamEvent] = []
        for try await event in held.events { got.append(event) }
        #expect(got == [.transcript("and, um, then")])

        let (watched, watchedFeed) = AsyncThrowingStream<StreamEvent, Error>.makeStream()
        watchedFeed.onTermination = { _ in flag.closed = true }
        flag.closed = false
        let dropped = HeldTalk(attempt: 2, source: watched)
        dropped.cancel()
        for _ in 0..<60_000 where !flag.closed { try await Task.sleep(for: .milliseconds(10)) }
        #expect(flag.closed)  // the request under it is closed: the Bridge drops the turn
        #expect(dropped.attempt == 2)
    }
}
