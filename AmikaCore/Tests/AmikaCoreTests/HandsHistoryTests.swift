import Foundation
import Testing
@testable import AmikaCore

/// Round 26, 6a: her history line for a turn the hands answered, by the turn's id (phone-turn files it).
@Suite("Hands history: the line for her history, by turn, read once")
struct HandsHistoryTests {
    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func aCalendarReadFilesQuotedTitlesAndSpeaksNone() {
        struct Source: CalendarEventSource {
            var all: [CalendarEvent]
            var access: CalendarAccess { .granted }
            func events(from start: Date, to end: Date) -> [CalendarEvent] { all }
        }
        let now = Date(timeIntervalSince1970: 1_796_140_800)
        let clock = HandsClock(now: now, timeZone: TimeZone(identifier: "UTC")!)
        let events = [CalendarEvent(title: "Dentist check-up", start: now.addingTimeInterval(5400)),
                      CalendarEvent(title: "Pick up the dry cleaning", start: now.addingTimeInterval(9000))]
        let reply = try! #require(Hands.reply(to: "what's on my calendar today", intent: .calendar, clock: clock,
                                              ledger: HandsLedger(), calendar: Source(all: events), id: "c"))
        var history = HandsHistory()
        history.answered("turn-1", reply)
        let filed = history.take("turn-1")
        #expect(filed?.contains("\"Dentist check-up\"") == true && filed?.contains("\"Pick up the dry cleaning\"") == true, "\(filed ?? "nil")")
        #expect(!reply.text.contains("\""), "\(reply.text)")
        #expect(filed?.replacingOccurrences(of: "\"", with: "") == reply.text)
    }

    @Test func readOnceKeptThreeAndOnlyTheTurnsOwn() {
        var history = HandsHistory()
        history.answered("a", HandsReply(text: "Okay. Timer set."))
        #expect(history.take("b") == nil)  // the hands did not answer that turn
        #expect(history.take("a") == "Okay. Timer set.")
        #expect(history.take("a") == nil)  // read once
        for id in ["1", "2", "3", "4"] { history.answered(id, HandsReply(text: "line \(id)")) }
        #expect(history.count == HandsHistory.kept)
        #expect(history.take("1") == nil && history.take("4") == "line 4")
        history.answered("2", HandsReply(text: "again"))  // the same turn answered twice keeps the last
        #expect(history.take("2") == "again" && history.count == 1)
    }

    @Test func phoneHandsKeepsItByTurnAndDeleteAllEmptiesIt() throws {
        let s = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(s.contains("screened: CareNotice?,\n              turnId: String? = nil) async -> String? {"))
        // the lead's review, SHOULD 2: an errand's answer is filed with its fetched words marked (HandsErrandResult)
        // real tasks round 3: a two-part ask's other line is filed before the errand's answer
        #expect(s.contains("var filed = acted.answered?.reply() ?? reply\n        if acted.answered != nil, let before = reply.before {\n            filed.text = before + \" \" + filed.text\n            filed.history = filed.history.map { before + \" \" + $0 }\n        }\n        filed.text = Self.ringsAs(filed.text, reply)\n        if let turnId { histories.answered(turnId, filed) }"))
        #expect(s.contains("undoableLine = acted.failed == nil && after.canUndo(now: Date()) ? said : nil\n        return said"))
        #expect(s.contains("func history(turnId: String) -> String? { histories.take(turnId) }"))
        #expect(s.contains("slot.forget()\n        after.wipe()\n        undoableLine = nil\n        histories = HandsHistory()"))
    }
}
