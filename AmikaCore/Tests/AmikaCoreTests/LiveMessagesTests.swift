import Foundation
import Testing
@testable import AmikaCore

@Suite("Live voice: the messages of the Bridge's /live (shared fixtures)")
struct LiveMessagesTests {
    private func lines(_ name: String) throws -> [String] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/bridge/\(name).jsonl", withExtension: nil))
        return try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
    }

    private func object(_ json: String) throws -> NSDictionary {
        try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? NSDictionary)
    }

    @Test("Every message the Bridge sends decodes, in the order it sent them")
    func decodesTheBridgeSession() throws {
        let events = try lines("live_session").map { try #require(LiveServerEvent.decode($0), "not decoded: \($0.prefix(60))") }
        #expect(events.count == 15)
        #expect(events[0] == .ready(LiveReady(sampleRate: 24_000, voice: true, smartTurn: true, idleSeconds: 30)))
        #expect(events[1] == .speechStart)
        #expect(events[2] == .partial("I was thinking about"))
        #expect(events[3] == .endOfTurn(probability: 0.91))
        #expect(events[4] == .transcript(text: "I was thinking about", turnId: "20261202-101500-1"))
        #expect(events[5] == .stillTalking)
        #expect(events[6] == .speechStart)
        #expect(events[7] == .cancel)
        #expect(events[8] == .status(phase: "thinking", turnId: "20261202-101500-1"))
        #expect(events[9] == .status(phase: "speaking", turnId: "20261202-101500-1"))
        guard case .sentence(let sentence) = events[10] else {
            Issue.record("no sentence")
            return
        }
        #expect(sentence.text == "The lake sounds lovely." && sentence.index == 0 && sentence.turnId == "20261202-101500-1-0")
        #expect(sentence.sampleRate == 24_000 && sentence.durationMs == 500 && sentence.pauseAfterMs == 300)
        #expect(sentence.audio?.count == 48)
        #expect(events[11] == .sentenceFailed(turnId: "20261202-101500-1-0", index: 1))
        #expect(events[12] == .stopAudio)
        #expect(events[13] == .done(turnId: "20261202-101500-1", interrupted: true))
        #expect(events[14] == .error(LiveFailure(error: "brain_error", message: "Amika could not answer. Try again.")))
    }

    @Test("The refusals say who holds her on the PC, and only a brain error keeps the session")
    func refusals() throws {
        let failures: [LiveFailure] = try lines("live_refusals").map {
            guard case .error(let failure) = LiveServerEvent.decode($0) else { throw CancellationError() }
            return failure
        }
        #expect(failures.map(\.error) == ["live_busy", "live_busy", "live_busy", "openamika_down"])
        #expect(failures.map(\.owner) == ["desktop", "browser", "phone", nil])
        #expect(failures.allSatisfy { $0.endsSession && !$0.userMessage.isEmpty })
        #expect(failures[0].isBusy && !failures[3].isBusy)
        #expect(!LiveFailure(error: "brain_error").endsSession)
        #expect(LiveFailure(error: "idle").userMessage == "The live conversation ended")
        #expect(LiveFailure(error: "something_new").userMessage == "The live conversation ended")
    }

    @Test("What the app sends is what the Bridge reads")
    func clientMessages() throws {
        let sent: [LiveClientMessage] = [.playing(turnId: "20261202-101500-1-0", index: 0),
                                         .finished(turnId: "20261202-101500-1-0", index: 0), .endTurn, .stop,
                                         .text("What's \"next\"? 日本語/ok"), .ping, .bye]
        let fixture = try lines("live_client_messages")
        #expect(fixture.count == sent.count)
        for (message, line) in zip(sent, fixture) {
            #expect(try object(message.json) == object(line))
        }
    }

    @Test("Unknown or broken messages are skipped")
    func unknown() {
        #expect(LiveServerEvent.decode(#"{"type":"ai_surface_done","reply":"x"}"#) == nil)
        #expect(LiveServerEvent.decode("not json") == nil)
        #expect(LiveServerEvent.decode(#"{"type":"sentence","text":"no index"}"#) == nil)
        #expect(LiveServerEvent.decode(#"{"type":"sentence_failed","turn_id":"t"}"#) == nil)
        #expect(LiveServerEvent.decode(#"{"type":"done"}"#) == .done(turnId: "", interrupted: false))
    }

    @Test("A sentence without voice has no audio")
    func noVoice() {
        let json = #"{"type":"sentence","turn_id":"t-0","index":2,"text":"Hi.","emotion":"calm_neutral","avatar_state":"talking","sample_rate":24000,"duration_ms":0,"pause_after_ms":0,"audio_base64":""}"#
        guard case .sentence(let sentence) = LiveServerEvent.decode(json) else {
            Issue.record("not a sentence")
            return
        }
        #expect(sentence.audio == nil)
    }
}
