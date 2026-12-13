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
        // After round 53: the door's wipeAssemblers keeps the rule; PhoneModel says the late line for each it returns.
        #expect(wipe.contains("for talk in watchDoor.wipeAssemblers(at: Date().timeIntervalSince1970) {\n            refuseDuringWipe(id: talk.id, sessionId: talk.sessionId, typed: nil, late: true)\n        }"))
        let loop = try PhoneHandsTurnBeginsWiringTests.body(of: "wipeAssemblers", in: WatchTurnDoorMoveTests.door())
        #expect(loop.contains("if entry.assembler.expectedCount != nil {\n                finished.insert(id)\n                late.append((id, entry.sessionId))\n            } else {\n                droppedAt[id] = now"))
        #expect(loop.contains("assemblers = [:]"))
        let refuse = try Self.body("refuseDuringWipe")
        #expect(refuse.contains("let wiping = refusesTurns && !late"))
    }

    @Test func aFencedTurnGetsOnlyItsFixedLinePastTheFence() throws {
        let refuse = try Self.body("refuseDuringWipe")
        #expect(refuse.contains("connectivity.sendFixedLine(line, id: id, sessionId: sessionId)"))  // 51-3: fenced or not
        let model = try Self.model()
        #expect(model.components(separatedBy: "sendFixedLine(").count == 2, "only refuseDuringWipe goes past the fence")
        let manager = try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaPhone/Services/PhoneServices.swift"), encoding: .utf8)
        let fixed = try PhoneHandsTurnBeginsWiringTests.body(of: "sendFixedLine", in: manager)
        #expect(!fixed.contains("replies."), "it does not reopen the fence")
    }

    @Test func theDroppedTalkSetIsBounded() throws {
        // After round 53 the set is the door's (WatchTurnDoor.dropped); behaviour in WatchTurnDoorMoveTests.
        let door = try WatchTurnDoorMoveTests.door()
        #expect(try PhoneHandsTurnBeginsWiringTests.body(of: "wipeEnds", in: door).contains("droppedAgeFromNextEvent = !droppedAt.isEmpty"), "63-1: kept for droppedFor after the last run returns")
        #expect(try PhoneHandsTurnBeginsWiringTests.body(of: "stopped", in: door).contains("droppedAt[id] = nil"), "and when its talk is stopped")
        #expect(try PhoneHandsTurnBeginsWiringTests.body(of: "chunk", in: door).contains("droppedAt[chunk.id] = nil"), "and when its last chunk comes")
        // Sha 2, find 2: and at the next door event once its last chunk is older than droppedFor (no timer).
        #expect(try PhoneHandsTurnBeginsWiringTests.body(of: "letGoOfDropped", in: door).contains("droppedAt = droppedAt.filter { now - $0.value < Self.droppedFor }"))
        #expect(door.contains("public static let droppedFor = TalkMachine.giveUpAfter + 20"))
        let model = try Self.model()
        let stop = try #require(model.range(of: "case .talkInterrupted(let id")).upperBound
        #expect(model[stop...].prefix(1400).contains("watchDoor.stopped(id)"))
        #expect(try Self.body("deleteAllMyData").contains("if watchDoor.wipeEnds() {"))
    }
}
