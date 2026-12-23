import Foundation
import Testing
@testable import AmikaCore

/// The Watch turn door moved from PhoneModel into AmikaCore's WatchTurnDoor after round 53, with no change of
/// behaviour. Two halves: PhoneModel's calls, pinned line for line where its old code was, and the door's rules, run
/// here as the old code ran them. The interleaving test that drives it with many orders comes in the next sha.
/// Every text and id is made up.
@Suite struct WatchTurnDoorMoveTests {
    static func door() throws -> String {
        try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaCore/Sources/AmikaCore/WatchTurnDoor.swift"),
                   encoding: .utf8)
    }

    /// The marker of a Delete All the app was killed in, as a value the test sets.
    final class Marker: @unchecked Sendable { var pending = false }

    static func chunk(_ id: String, _ index: Int, final: Bool = false, at timestamp: TimeInterval = 1_000) -> TalkChunk {
        TalkChunk(id: id, sessionId: "watch-s1", audioData: Data(repeating: UInt8(index + 1), count: 320), chunkIndex: index,
                  totalChunks: -1, isFinal: final, timestamp: timestamp, context: WatchContext())
    }

    // MARK: - PhoneModel's calls, where its old code was

    @Test func phoneModelCallsTheDoorWhereItsCodeWas() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        #expect(model.contains("@ObservationIgnored private var watchDoor = WatchTurnDoor(marker: { DeleteAll.Unfinished.pending(.standard) }, wipeStartedAt: DeleteAll.LastStart.read(.standard))"))
        // Not `door`: that name is the iPhone turn door's (DoorTurn); a second `door` is a redeclaration (check_guards).
        #expect(model.contains("@ObservationIgnored private var door: DoorTurn?"))
        #expect(model.contains("private var refusesTurns: Bool { watchDoor.refusesTurns }"))
        #expect(model.contains("var isWipingAll: Bool { watchDoor.wiping }"))
        for gone in ["private var assemblers", "private var finishedTalks", "private var wipingAll", "private var wipeStartedAt",
                     "private var wipeRuns", "private var droppedTalks"] {
            #expect(!model.contains(gone), "moved into the door: \(gone)")
        }
        let talk = try AppReviewRound13WatchTests.handleCase("talkRequest")
        #expect(talk.contains("""
            switch watchDoor.chunk(chunk, at: Date().timeIntervalSince1970) {
                        case .finishedAlready, .dropped(refuse: false), .refused(refuse: false):
                            break
                        case .dropped(refuse: true), .refused(refuse: true):
                            refuseDuringWipe(id: chunk.id, sessionId: chunk.sessionId, typed: nil)
                        case .take:
                            PhoneTalkVoice.shared.noteTurn(id: chunk.id, charging: chunk.context.charging)
                            watchDoor.add(chunk, at: Date().timeIntervalSince1970)
            """))
        let text = try AppReviewRound13WatchTests.handleCase("textRequest")
        #expect(text.contains("guard !watchDoor.refusesText(saidAt: request.timestamp) else {\n                refuseDuringWipe(id: request.id, sessionId: request.sessionId, typed: request.text)\n                break\n            }"))
        let start = try AppReviewRound13WatchTests.handleCase("talkStart")
        #expect(start.contains("watchDoor.talkStart(id: id, sessionId: sessionId, startedAt: startedAt, at: Date().timeIntervalSince1970)"))
        let stop = try AppReviewRound13WatchTests.handleCase("talkInterrupted")
        #expect(stop.contains("watchDoor.stopped(id)"))
        let check = try PhoneHandsTurnBeginsWiringTests.body(of: "checkAssemblers", in: model)
        #expect(check.contains("for due in watchDoor.poll(at: now) {"))
        #expect(check.contains("Task { await answerAudio(id: id, sessionId: due.sessionId, pcm: pcm, sampleRate: rate) }"))
        let wipe = try PhoneHandsTurnBeginsWiringTests.body(of: "deleteAllMyData", in: model)
        #expect(wipe.contains("watchDoor.wipeBegins(at: Date())"))
        #expect(wipe.contains("if watchDoor.wipeEnds() {"))
        let here = try PhoneHandsTurnBeginsWiringTests.body(of: "wipeThisPhone", in: model)
        #expect(here.contains("for talk in watchDoor.wipeAssemblers(at: Date().timeIntervalSince1970) {\n            refuseDuringWipe(id: talk.id, sessionId: talk.sessionId, typed: nil, late: true)\n        }"))
        #expect(model.contains("DeleteAll.arrival(ofIdeaMadeAt: idea.createdAt, wipeStartedAt: watchDoor.wipeStartedAt, wiping: watchDoor.wiping)"))
        #expect(model.contains("let phoneSpeaks = !heardNothing && !watchDoor.finished.contains(id) &&"))  // voice-turns step 4: EmptyWords
    }

    // MARK: - the door's rules, run

    @Test func aTurnIsTakenAndAssembledOutsideAWipe() {
        var door = WatchTurnDoor(marker: { false })
        let first = Self.chunk("t1", 0)
        let s1 = door.chunk(first, at: 1_000); #expect(s1 == .take)
        door.add(first, at: 1_000)
        #expect(door.assemblers["t1"]?.sessionId == "watch-s1")
        let last = Self.chunk("t1", 1, final: true)
        let s2 = door.chunk(last, at: 1_000); #expect(s2 == .take)
        door.add(last, at: 1_000.1)
        let due = door.poll(at: 1_000.2)
        guard case .complete? = due.first?.next else { Issue.record("not complete: \(due.map(\.next))"); return }
        #expect(door.assemblers.isEmpty && door.finished.contains("t1"))
        let s3 = door.chunk(last, at: 1_000); #expect(s3 == .finishedAlready, "a late resend never makes a second turn (review B1)")
    }

    @Test func aChunkDuringTheWipeIsRefusedAtItsLastChunk() {
        var door = WatchTurnDoor(marker: { false })
        door.wipeBegins(at: Date(timeIntervalSince1970: 900))
        #expect(door.refusesTurns)
        let s4 = door.chunk(Self.chunk("t1", 0), at: 1_000); #expect(s4 == .refused(refuse: false))
        #expect(door.assemblers.isEmpty, "none of his voice is kept")
        let s5 = door.chunk(Self.chunk("t1", 1, final: true), at: 1_000); #expect(s5 == .refused(refuse: true))
        #expect(door.finished.contains("t1"))
    }

    @Test func aTalkFromBeforeTheWipeIsDroppedAndItsLastChunkAnswered() {
        var door = WatchTurnDoor(marker: { false })
        door.wipeBegins(at: Date(timeIntervalSince1970: 1_000))
        let s6 = door.wipeEnds(); #expect(s6)
        let s7 = door.chunk(Self.chunk("t1", 0, at: 999), at: 1_000); #expect(s7 == .dropped(refuse: false))
        #expect(door.dropped.contains("t1"))
        // Its later chunks, stamped after the wipe, stay dropped (the set, not their time).
        let s8 = door.chunk(Self.chunk("t1", 1, at: 1_001), at: 1_000); #expect(s8 == .dropped(refuse: false))
        let s9 = door.chunk(Self.chunk("t1", 2, final: true, at: 1_001), at: 1_000); #expect(s9 == .dropped(refuse: true))
        #expect(!door.dropped.contains("t1") && door.finished.contains("t1"))
    }

    @Test func talkStartBeforeTheWipeDropsAndDuringItStartsNoClock() {
        var door = WatchTurnDoor(marker: { false })
        door.wipeBegins(at: Date(timeIntervalSince1970: 1_000))
        door.talkStart(id: "before", sessionId: "watch-s1", startedAt: 999, at: 1_001)
        door.talkStart(id: "during", sessionId: "watch-s1", startedAt: 1_001, at: 1_001)
        #expect(door.dropped == ["before"] && door.assemblers.isEmpty)
        let s10 = door.wipeEnds(); #expect(s10)
        door.talkStart(id: "after", sessionId: "watch-s1", startedAt: 1_002, at: 1_002)
        #expect(door.assemblers["after"] != nil, "the 5 s clock starts")
    }

    @Test func aTextIsRefusedBeforeAndDuringAndTakenAfter() {
        var door = WatchTurnDoor(marker: { false })
        door.wipeBegins(at: Date(timeIntervalSince1970: 1_000))
        #expect(door.refusesText(saidAt: 1_001), "during")
        let s11 = door.wipeEnds(); #expect(s11)
        #expect(door.refusesText(saidAt: 999), "before")
        #expect(!door.refusesText(saidAt: 1_001), "after")
    }

    @Test func theMarkerRefusesWithNoWipeRunning() {
        let marker = Marker()
        var door = WatchTurnDoor(marker: { marker.pending })
        marker.pending = true
        #expect(door.refusesTurns && !door.wiping)
        let s12 = door.chunk(Self.chunk("t1", 0), at: 1_000); #expect(s12 == .refused(refuse: false))
        marker.pending = false
        let s13 = door.chunk(Self.chunk("t2", 0), at: 1_000); #expect(s13 == .take)
    }

    @Test func overlappingRunsEndWithTheLastAndOnlyTheFirstSetsTheStart() {
        var door = WatchTurnDoor(marker: { false })
        door.wipeBegins(at: Date(timeIntervalSince1970: 1_000))
        door.wipeBegins(at: Date(timeIntervalSince1970: 1_005))
        #expect(door.wipeStartedAt == Date(timeIntervalSince1970: 1_000))
        let s14 = door.wipeEnds(); #expect(!s14)
        #expect(door.wiping)
        let s15 = door.wipeEnds(); #expect(s15)
        #expect(!door.wiping)
    }

    @Test func theWipeAnswersATalkWhoseLastChunkHadComeAndDropsTheRest() {
        var door = WatchTurnDoor(marker: { false })
        let ended = [Self.chunk("ended", 0), Self.chunk("ended", 2, final: true)]  // chunk 1 missing: it waits
        for c in ended { let s16 = door.chunk(c, at: 1_000); #expect(s16 == .take); door.add(c, at: 1_000) }
        let half = Self.chunk("half", 0)
        let s17 = door.chunk(half, at: 1_000); #expect(s17 == .take)
        door.add(half, at: 1_000)
        door.wipeBegins(at: Date(timeIntervalSince1970: 1_001))
        let late = door.wipeAssemblers(at: 1_001)
        #expect(late.map(\.id) == ["ended"])
        #expect(door.finished.contains("ended") && door.dropped == ["half"] && door.assemblers.isEmpty)
        // The dropped one's last chunk is answered. 63-1: the rest stay dropped for droppedFor after the last run
        // ends (counted from the first door event after it), then go: bounded.
        let s18 = door.chunk(Self.chunk("half", 1, final: true, at: 1_002), at: 1_000); #expect(s18 == .dropped(refuse: true))
        door.talkStart(id: "x", sessionId: "watch-s1", startedAt: 999, at: 1_002)
        #expect(door.dropped == ["x"])
        let s19 = door.wipeEnds(); #expect(s19)
        _ = door.poll(at: 1_010)
        #expect(door.dropped == ["x"], "63-1: still dropped after the wipe ended")
        let resent = door.chunk(Self.chunk("x", 1, at: 1_011), at: 1_011)  // stamped after the wipe began
        #expect(resent == .dropped(refuse: false), "63-1: a resend of it is not taken")
        _ = door.poll(at: 1_011 + WatchTurnDoor.droppedFor)
        #expect(door.dropped.isEmpty, "49-3: bounded")
    }

    @Test func stopEndsATalkAndADroppedOne() {
        var door = WatchTurnDoor(marker: { false })
        door.wipeBegins(at: Date(timeIntervalSince1970: 1_000))
        _ = door.chunk(Self.chunk("t1", 0, at: 999), at: 1_000)
        door.stopped("t1")
        #expect(!door.dropped.contains("t1") && door.finished.contains("t1"))
    }
}
