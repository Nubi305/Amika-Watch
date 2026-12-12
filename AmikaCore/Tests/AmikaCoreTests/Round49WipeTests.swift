import Foundation
import Testing
@testable import AmikaCore

/// Round 49 (reviewer's 49-3): the dropped-talk set is bounded, and a Watch Talk whose last chunk came before the
/// wipe began (it still waited for a gap) gets the late line once instead of nothing. Every line of text is made up.
@Suite struct Round49WipeTests {
    static func model() throws -> String { try PhoneHandsTurnBeginsWiringTests.phoneModel() }
    static func body(_ function: String) throws -> String {
        try PhoneHandsTurnBeginsWiringTests.body(of: function, in: model())
    }

    /// What the wipe reads to tell the two apart: the last chunk's arrival makes the count known.
    @Test func anAssemblerKnowsWhenItsLastChunkHasCome() {
        var waiting = ChunkAssembler.iPhone(startedAt: 0)
        waiting.add(index: 0, data: Data([1]), isFinal: false, total: -1, at: 0)
        #expect(waiting.expectedCount == nil, "half arrived: later chunks may come")
        var ended = ChunkAssembler.iPhone(startedAt: 0)
        ended.add(index: 0, data: Data([1]), isFinal: false, total: -1, at: 0)
        ended.add(index: 2, data: Data([3]), isFinal: true, total: -1, at: 0.1)  // chunk 1 missing: it waits for the gap
        #expect(ended.expectedCount == 3, "its last chunk came: nothing more will")
    }

    @Test func theLateLineIsSaidForATalkThatEndedBeforeTheWipe() {
        let reply = DeleteAll.Busy.reply(typed: nil, cardEnabled: true, wiping: false)
        #expect(reply.text == DeleteAll.Busy.lateLine && reply.care == nil)
    }

    @Test func theWipeAnswersATalkWhoseLastChunkHadComeAndDropsTheRest() throws {
        let wipe = try Self.body("wipeThisPhone")
        let loop = try #require(wipe.range(of: "for (id, entry) in assemblers {")).upperBound
        let rest = wipe[loop...].prefix(500)
        #expect(rest.contains("if entry.assembler.expectedCount != nil {"))
        #expect(rest.contains("finishedTalks.insert(id)"), "answered once: a late chunk does not answer it again")
        #expect(rest.contains("refuseDuringWipe(id: id, sessionId: entry.sessionId, typed: nil, late: true)"))
        #expect(rest.contains("droppedTalks.insert(id)"))
        let cleared = try #require(wipe.range(of: "assemblers = [:]")).lowerBound
        #expect(loop < cleared)
        let refuse = try Self.body("refuseDuringWipe")
        #expect(refuse.contains("let wiping = refusesTurns && !late"))
    }

    @Test func aFencedTurnGetsOnlyItsFixedLinePastTheFence() throws {
        let refuse = try Self.body("refuseDuringWipe")
        #expect(refuse.contains("let fenced = !connectivity.isCurrent(id)"))
        #expect(refuse.contains("if fenced { connectivity.sendFixedLine(message) } else { connectivity.send(.talkReply(message)) }"))
        let model = try Self.model()
        #expect(model.components(separatedBy: "sendFixedLine(").count == 2, "only refuseDuringWipe goes past the fence")
        let manager = try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaPhone/Services/PhoneServices.swift"), encoding: .utf8)
        let fixed = try PhoneHandsTurnBeginsWiringTests.body(of: "sendFixedLine", in: manager)
        #expect(!fixed.contains("replies."), "it does not reopen the fence")
    }

    @Test func theDroppedTalkSetIsBounded() throws {
        let wipe = try Self.body("deleteAllMyData")
        let last = try #require(wipe.range(of: "if wipeRuns.end() {")).upperBound
        #expect(wipe[last...].prefix(400).contains("droppedTalks = []"), "emptied when the last run returns")
        let model = try Self.model()
        let stop = try #require(model.range(of: "case .talkInterrupted(let id")).upperBound
        #expect(model[stop...].prefix(1400).contains("droppedTalks.remove(id)"), "and when its talk is stopped")
        let talk = try #require(model.range(of: "case .talkRequest(let chunk):")).upperBound
        let final = model[talk...].prefix(1200)
        #expect(final.contains("droppedTalks.remove(chunk.id)"), "and when its last chunk comes")
    }
}
