import Foundation
import Testing
@testable import AmikaCore

/// lowLately (the lead, from crisis-reach): a turn the crisis screen flagged in the last day keeps her from raising
/// a follow-up thread, as words of distress do; with no flagged turn nothing changes. Every line is made up.
@Suite("No follow-up after a flagged turn")
struct FlaggedLatelyTests {
    static let t0 = 1795000000.0

    final class Now: @unchecked Sendable { var t = 0.0 }

    /// A thread due the next morning, a turn `flaggedAgo` seconds before the greeting (flagged when given), and the
    /// greeting's follow-up line.
    static func followUp(flaggedAgo: Double?) throws -> String {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("flagged-lately-" + UUID().uuidString)
        let now = Now()
        let store = try MemoryStore(path: folder.appendingPathComponent("m.sqlite3"), clock: { now.t }, zone: TimeZone(identifier: "UTC")!)
        now.t = t0
        try store.addTurn(turnId: "a", userText: "My made-up aunt Brindle has been ill.", replyText: "Okay.", replyRaw: "Okay.", at: t0)
        _ = try store.learnFrom("My made-up aunt Brindle has been ill.", at: t0, turnId: "a")
        let greeting = t0 + 86400
        if let ago = flaggedAgo {
            // ordinary words: only the screen's flag says this turn was a hard one
            try store.addTurn(turnId: "f", userText: "Whatever, it doesn't matter anymore.", replyText: "I'm here.",
                              replyRaw: "I'm here.", at: greeting - ago)
            try store.markFlagged(turnId: "f")
        }
        now.t = greeting
        return try store.recall("Good morning!", skipRecent: 0).followUp
    }

    @Test("A flagged turn in the last day: no thread; none, or one older than a day: the thread as before")
    func flaggedTurnHoldsTheThread() throws {
        #expect(!(try Self.followUp(flaggedAgo: nil)).isEmpty, "no flag: the thread is raised, as today")
        #expect(try Self.followUp(flaggedAgo: 3600).isEmpty, "flagged an hour ago: no cheerful thread")
        #expect(!(try Self.followUp(flaggedAgo: 86400 + 3600)).isEmpty, "flagged more than a day ago: as before")
    }
}
