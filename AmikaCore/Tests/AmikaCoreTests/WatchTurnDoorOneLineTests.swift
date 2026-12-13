import Foundation
import Testing
@testable import AmikaCore

/// Reviewer round 59-1: one fixed line per Watch turn id, whatever the order. An id could be on find 1's 5 s clock
/// (`refusing`) and in `assemblers` at once: its last chunk had come and it waited for a missing one, Delete All began,
/// and the Watch's resend (stamped with its own send time, so not "said before" the wipe) or a talk_start came before
/// wipeThisPhone reached wipeAssemblers. wipeAssemblers answered it (49-3, the late line), and refusedDue answered it
/// again 5 s later. Every test text is made up.
@Suite struct WatchTurnDoorOneLineTests {
    typealias Marker = WatchTurnDoorMoveTests.Marker

    static func chunk(_ id: String, _ index: Int, final: Bool = false, at time: TimeInterval) -> TalkChunk {
        WatchTurnDoorMoveTests.chunk(id, index, final: final, at: time)
    }

    /// A Talk of three chunks whose last has come and whose middle one is missing, then Delete All begins.
    static func waitingAtTheWipe() -> WatchTurnDoor {
        let marker = Marker()
        var door = WatchTurnDoor(marker: { marker.pending })
        for (index, final) in [(0, false), (2, true)] {
            let piece = chunk("t1", index, final: final, at: 1_000)
            #expect(door.chunk(piece, at: 1_000) == .take)
            door.add(piece, at: 1_000)
        }
        door.wipeBegins(at: Date(timeIntervalSince1970: 1_001))
        return door
    }

    @Test func aResendAfterTheWipeBeganGetsOneLine() {
        var door = Self.waitingAtTheWipe()
        // The resend carries the Watch's send time, after the wipe began: the refused path, on the clock.
        #expect(door.chunk(Self.chunk("t1", 1, at: 1_002), at: 1_002) == .refused(refuse: false))
        let late = door.wipeAssemblers(at: 1_003)
        #expect(late.map(\.id) == ["t1"], "49-3: its last chunk had come, so the late line")
        #expect(door.refusedDue(at: 1_002 + ChunkAssembler.startTimeout + 1).isEmpty, "no second line 5 s later")
        #expect(door.refusing.isEmpty)
    }

    @Test func aTalkStartAfterTheWipeBeganGetsOneLine() {
        var door = Self.waitingAtTheWipe()
        // A talk_start stamped after the wipe began (a Watch clock ahead of the iPhone's, or one sent late).
        door.talkStart(id: "t1", sessionId: "watch-s1", startedAt: 1_002, at: 1_002)
        #expect(door.wipeAssemblers(at: 1_003).map(\.id) == ["t1"])
        #expect(door.refusedDue(at: 1_002 + ChunkAssembler.startTimeout + 1).isEmpty)
    }

    @Test func theClockFirstThenWipeAssemblersAlsoGivesOneLine() {
        var door = Self.waitingAtTheWipe()
        #expect(door.chunk(Self.chunk("t1", 1, at: 1_002), at: 1_002) == .refused(refuse: false))
        let due = door.refusedDue(at: 1_002 + ChunkAssembler.startTimeout)
        // The clock ran out first: its line went and the id is finished, so wipeAssemblers must not answer it again.
        let late = door.wipeAssemblers(at: 1_008)
        #expect(due.count + late.count == 1)
    }

    /// A property over the door alone: random calls in random order, with clocks on the Watch's side that run ahead
    /// of or behind the iPhone's; every id the door hands out to be answered (a final chunk refused or dropped,
    /// wipeAssemblers' late list, refusedDue) is handed out at most once. 63-1: and no id the wipe dropped is taken, or
    /// its audio handed out, within droppedFor after the last run ends.
    @Test func noIdIsHandedOutForALineTwice() {
        for seed in UInt64(0x59_0000) ..< 0x59_0000 + 3_000 {
            var rng = WatchTurnInterleavingTests.SplitMix(state: seed)
            let marker = Marker()
            var door = WatchTurnDoor(marker: { marker.pending })
            var now: TimeInterval = 1_000
            var lines: [String: Int] = [:]
            var log: [String] = []
            var droppedAtEnd: [String: TimeInterval] = [:]
            func droppedLately(_ id: String) -> Bool { droppedAtEnd[id].map { now - $0 < WatchTurnDoor.droppedFor } ?? false }
            func line(_ id: String, _ why: String) {
                lines[id, default: 0] += 1
                log.append("line \(id) \(why)")
            }
            for _ in 0..<80 {
                now += Double(Int.random(in: 0...12, using: &rng)) * 0.5
                let id = "t\(Int.random(in: 0..<4, using: &rng))"
                let skew = Double(Int.random(in: -4...4, using: &rng))  // the Watch's stamp against the iPhone's clock
                switch Int.random(in: 0..<9, using: &rng) {
                case 0, 1, 2:
                    let index = Int.random(in: 0..<3, using: &rng)
                    let piece = Self.chunk(id, index, final: index == 2, at: now + skew)
                    log.append("chunk \(id) \(index) at \(now) stamped \(now + skew)")
                    switch door.chunk(piece, at: now) {
                    case .take:
                        if droppedLately(id) { Issue.record("seed \(String(seed, radix: 16)): \(id), dropped by the wipe, taken\n\(log.joined(separator: "\n"))"); return }
                        door.add(piece, at: now)
                    case .dropped(refuse: true): line(id, "dropped final")
                    case .refused(refuse: true): line(id, "refused final")
                    case .dropped(refuse: false), .refused(refuse: false), .finishedAlready: break
                    }
                case 3:
                    log.append("talkStart \(id) at \(now)")
                    door.talkStart(id: id, sessionId: "watch-s1", startedAt: now + skew, at: now)
                case 4:
                    log.append("poll at \(now)")
                    for due in door.poll(at: now) {
                        switch due.next {
                        case .complete, .proceedWithGaps:
                            if droppedLately(due.id) { Issue.record("seed \(String(seed, radix: 16)): \(due.id)'s audio handed out\n\(log.joined(separator: "\n"))"); return }
                        default: break
                        }
                    }
                    for talk in door.refusedDue(at: now) { line(talk.id, "clock") }
                case 5:
                    log.append("wipeBegins at \(now)")
                    marker.pending = true
                    door.wipeBegins(at: Date(timeIntervalSince1970: now))
                case 6:
                    log.append("wipeAssemblers at \(now)")
                    for talk in door.wipeAssemblers(at: now) { line(talk.id, "late") }
                case 7:
                    log.append("wipeEnds at \(now)")
                    let still = door.dropped
                    if door.wipeEnds() {
                        marker.pending = false
                        for id in still { droppedAtEnd[id] = now }
                    }
                default:
                    log.append("stopped \(id)")
                    door.stopped(id)
                }
                if let twice = lines.first(where: { $0.value > 1 }) {
                    Issue.record("seed \(String(seed, radix: 16)): \(twice.key) handed out \(twice.value) times\n\(log.joined(separator: "\n"))")
                    return
                }
            }
        }
    }
}
