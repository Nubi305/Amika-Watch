import Foundation
import Testing
@testable import AmikaCore

// Seam (docs/SEAMS.md): approvals and streamed turns. The Bridge's stream sends `approval` when a turn parks a tool
// call (bridge/streaming.py, v1.5 streaming); the approval cards on the iPhone and the Watch came on another branch
// and are filled by GET /approvals when Approvals is opened. StreamRelay kept the event and nothing read it. Here the
// Bridge's own stream (the fixture its contract test writes) goes through the iPhone's parser and relay.

@Suite("Seam: an approval parked by a streamed turn")
struct SeamStreamApprovalTests {
    static func liveStream() throws -> Data {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/bridge/talk_stream_live", withExtension: "sse"))
        return try Data(contentsOf: url)
    }

    @Test func theBridgesApprovalEventAsksTheiPhoneForTheCardsAtOnce() throws {
        var parser = StreamEventParser()
        let events = parser.feed(try Self.liveStream()) + parser.finish()
        #expect(parser.malformed == 0)
        var relay = StreamRelay(id: "t1", sessionId: "s1")
        var asked = 0, textAfter = false
        for event in events {
            _ = relay.consume(event, now: 0)
            if event.parksAnApproval { asked += 1 } else if asked > 0, case .sentence = event { textAfter = true }
        }
        #expect(asked == 1 && relay.approvals.count == 1)
        #expect(relay.approvals.first?.id.isEmpty == false && relay.approvals.first?.source == .openamikaCall)
        #expect(textAfter, "the approval comes while she is still answering: waiting for the end of the turn is too late")
        // an Approval from the stream is the one GET /approvals lists and the Watch's card shows
        let push = ApprovalsPush(id: "p", timestamp: 0, approvals: relay.approvals, jobs: JobsSummary([]))
        guard case .approvalsPush(let onWatch)? = WCMessage(dictionary: WCMessage.approvalsPush(push).dictionary()) else {
            Issue.record("approvals_push did not survive the trip to the Watch")
            return
        }
        #expect(onWatch.approvals == relay.approvals)
    }

    @Test func otherEventsDoNot() {
        #expect(!StreamEvent.text("hi").parksAnApproval && !StreamEvent.transcript("hi").parksAnApproval)
    }

    @Test func theiPhonesStreamLoopActsOnIt() throws {
        let source = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhone/Services/StreamingRelay.swift"), encoding: .utf8)
        #expect(source.contains("if event.parksAnApproval { Task { @MainActor in await SparksModel.shared.refresh() } }"),
                "a streamed turn's approval is kept by StreamRelay and nothing shows it")
    }
}
