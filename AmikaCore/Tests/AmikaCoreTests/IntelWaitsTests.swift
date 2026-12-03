import Foundation
import Testing
@testable import AmikaCore

// intel-waits (docs/briefs/intel-waits.md): no wait in the apps is shorter than the Bridge's own wait for her reply.
// On an Intel Mac the Bridge waits TALK_TIMEOUT_S = 30 s (D-73); her whole reply took 15.6-17.9 s there.
@Suite("Intel waits")
struct IntelWaitsTests {
    let base = URL(string: "http://192.168.1.10:8000")!
    let context = TalkContext(time: "2026-12-01T15:00:00-05:00")
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    @Test func herTurnWaitsTheBridgesLongestTimeoutPlusFiveWhateverTheClientsTimeout() async throws {
        #expect(BridgeClient.turnTimeout >= BridgeClient.longestBridgeTalkTimeout + 5)
        let talkBody = try fixture("talk_response.json")
        let audioBody = try fixture("audio_response.json")
        let transport = FakeTransport([HTTPResponse(status: 200, body: talkBody), HTTPResponse(status: 200, body: audioBody),
                                       HTTPResponse(status: 200, body: audioBody)])
        // A client made with a short timeout (Lite's probe client) still gives her turn the whole wait.
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport).withTimeout(3)
        _ = try await client.talk(TalkRequest(sessionId: "s", text: "Hi", context: context))
        _ = try await client.audio(AudioRequest(sessionId: "s", pcm: Data([1, 0]), context: context))
        _ = try await client.audioTimed(AudioRequest(sessionId: "s", pcm: Data([1, 0]), context: context))
        #expect(transport.sent.map(\.timeout) == [BridgeClient.turnTimeout, BridgeClient.turnTimeout, BridgeClient.turnTimeout])
        // Other calls keep the client's own timeout.
        _ = try? await client.health()
        #expect(transport.sent.last?.timeout == 3)
    }

    @Test func aStreamReadInOneBodyGetsTheWholeTurnsWait() async throws {
        let body = Data("event: done\ndata: {\"text\":\"Hi.\"}\n\n".utf8)
        let transport = FakeTransport([HTTPResponse(status: 200, body: body)])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        var last: StreamEvent?
        for try await event in client.talkStream(TalkRequest(sessionId: "s", text: "Hi", context: context)) { last = event }
        #expect(last?.isLast == true)
        #expect(transport.sent.first?.timeout == BridgeClient.turnTimeout)
    }

    @Test func theWatchWaitsLongerThanTheIPhoneWaitsForTheBridge() {
        // The iPhone's wait plus 5 s for the relay: the Bridge's fallback line reaches the Watch before it gives up.
        #expect(TalkMachine.giveUpAfter >= BridgeClient.turnTimeout + 5)
        #expect(TalkMachine.slowAfter < TalkMachine.giveUpAfter)
    }

    @Test func noAppWaitsForHerTurnWithAShortTimeout() throws {
        // The Mac app streams its turns; nothing in the apps shortens a talk or audio request.
        let mac = try String(contentsOf: Self.repo.appendingPathComponent("AmikaMac/MacModel.swift"), encoding: .utf8)
        #expect(mac.contains("client.talkStream(") && mac.contains("client.audioStream("))
        #expect(!mac.contains("client.talk(") && !mac.contains("client.audio("))
        for folder in ["AmikaMac", "AmikaPhone", "AmikaWatch"] {
            let dir = Self.repo.appendingPathComponent(folder)
            let files = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
            for file in files where file.pathExtension == "swift" {
                let text = try String(contentsOf: file, encoding: .utf8)
                for line in text.split(separator: "\n") where line.contains("withTimeout(") {
                    #expect(!line.contains(".talk(") && !line.contains(".audio(") && !line.contains("Stream("),
                            "\(file.lastPathComponent): \(line)")
                }
            }
        }
    }

    @Test func theMacsStreamedTurnPlaysEachSentenceThenFinishesWithHerLine() {
        var turn = MacStreamTurn()
        #expect(turn.step(.transcript("Hello Amika")) == .heard("Hello Amika"))
        #expect(turn.step(.status(StreamStatus(phase: "thinking"))) == .nothing)
        #expect(turn.step(.text("Hi")) == .words("Hi"))
        #expect(turn.step(.text(" there.")) == .words("Hi there."))
        let pcm = Data([1, 0, 2, 0])
        #expect(turn.step(.sentence(StreamSentence(index: 0, text: "Hi there.", audioBase64: pcm.base64EncodedString()))) == .play(pcm))
        #expect(turn.step(.sentence(StreamSentence(index: 1, text: "No voice."))) == .nothing)
        guard case .finish(let reply) = turn.step(.done(StreamDone(text: "Hi there. No voice.", avatarState: "happy"))) else {
            Issue.record("no finish")
            return
        }
        #expect(reply.text == "Hi there. No voice." && reply.audioBase64 == nil && !reply.fallback)
        #expect(turn.finished && turn.step(.text("late")) == .nothing)
        // Her brain down: the Bridge's fallback line, marked as one.
        var failed = MacStreamTurn()
        guard case .finish(let fallback) = failed.step(.error(StreamFailure(error: "openamika_down", fallbackText: "Amika is sleeping."))) else {
            Issue.record("no finish")
            return
        }
        #expect(fallback.text == "Amika is sleeping." && fallback.fallback && fallback.error == "openamika_down")
    }
}
