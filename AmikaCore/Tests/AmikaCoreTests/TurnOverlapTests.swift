import Foundation
import Testing
@testable import AmikaCore

/// The app review's finding B: a new turn while her last reply would not end was returned as done with nothing said,
/// after its hands line may already have been booked. Bar: the Watch always gets a reply or an honest error, and
/// nothing is booked for a turn that is dropped.
@Suite("A turn over a turn still going")
struct TurnOverlapTests {
    @Test("Free: the turn goes; still busy: the honest line; stopped by the Watch: nothing, as he asked")
    func outcomes() {
        #expect(TurnOverlap.outcome(stillBusy: false, stoppedByWatch: false) == .go)
        #expect(TurnOverlap.outcome(stillBusy: true, stoppedByWatch: false) == .busy)
        #expect(TurnOverlap.outcome(stillBusy: true, stoppedByWatch: true) == .stoppedByWatch)
        #expect(TurnOverlap.outcome(stillBusy: false, stoppedByWatch: true) == .stoppedByWatch)
        #expect(!TurnOverlap.busyLine.isEmpty && TurnOverlap.busyLine.hasSuffix("?"))
    }

    @Test("The busy line reaches the Watch as an error reply that closes the turn")
    func theWatchGetsIt() throws {
        var relay = StreamRelay(id: "t2", sessionId: "s")
        relay.userText = "what about tomorrow"
        let sent = relay.consume(.done(StreamDone(text: TurnOverlap.busyLine, error: "busy")), now: 1)
        let last = try #require(sent.last)
        #expect(last.textIsFinal && last.error == "busy")
        #expect(sent.map(\.textChunk).joined().contains("still finishing"))
    }

    @Test("The app waits before the verdict and the hands, and a busy turn is answered, not dropped")
    func theAppOrder() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let start = try #require(model.range(of: "func answerOnIPhone("))
        let body = String(model[start.lowerBound...])
        let overlap = try #require(body.range(of: "TurnOverlap.outcome(")).lowerBound
        let verdict = try #require(body.range(of: "await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait)")).lowerBound
        let hands = try #require(body.range(of: "PhoneHands.shared.line(")).lowerBound
        #expect(overlap < verdict && overlap < hands, "the overlap is settled before anything of the turn is booked")
        #expect(!model.contains("guard !streaming.isBusy, stoppedTurns.remove(id) == nil else { return true }"))
        #expect(body.contains("text: TurnOverlap.busyLine"))
    }
}

@Suite("A spoken turn not heard on the iPhone")
struct PhoneTurnNotHeardTests {
    @Test("Its clock is dropped, and the pocket day records it only once he was heard here (phone-hands' ask)")
    func notTimedNotRecorded() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let body = String(model[try #require(model.range(of: "func answerOnIPhone(")).lowerBound...])
        let started = try #require(body.range(of: "brain.started(id, brain: .iPhone)")).lowerBound
        let heard = try #require(body.range(of: "LiteListener.transcribe(pcm")).lowerBound
        let untimed = try #require(body.range(of: "brain.untimed(id)  // not heard here")).lowerBound
        let pocket = try #require(body.range(of: "PhonePocket.shared.answeredHere(id)")).lowerBound
        #expect(started < heard, "the speed clock includes hearing him")
        #expect(heard < untimed && untimed < pocket)
    }
}
