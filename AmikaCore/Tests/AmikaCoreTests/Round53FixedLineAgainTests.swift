import Foundation
import Testing
@testable import AmikaCore

/// Reviewer 53-C: for a turn fenced by Delete All, the fixed line was one-shot. A resend request went through the
/// fence (nothing delivered, and no "gone" either), and so did the whole text, so a failed send left the Watch with
/// silence. Now the turn that got the fixed line gets that line again, by type (ReplyKeeper.fixedLineAgain and
/// isFixedLine: its own text, no voice, memory-only), and nothing else of the old turn passes. Driven through the
/// manager's replay (Round52KeptReplyTests.Link). Every text is made up.
@Suite struct Round53FixedLineAgainTests {
    typealias Link = Round52KeptReplyTests.Link

    static func link(_ folder: URL) throws -> Link {
        Link(folder: folder, defaults: try Round52KeptReplyTests.defaults())
    }

    /// A Watch turn whose first part went, then Delete All: the turn is fenced.
    static func fencedTurn(_ link: inout Link) {
        link.began("turn-old")
        link.send(Round52KeptReplyTests.chunk("turn-old", "A made-up first part", last: false))
        link.wipeReplies()
    }

    @Test func aFailedFixedLineComesAgainWhenTheWatchAsks() throws {
        let folder = Round52KeptReplyTests.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var link = try Self.link(folder)
        Self.fencedTurn(&link)
        let before = link.delivered.count

        // The fixed line's one send fails while the Watch is reachable (one dropped part): nothing reaches the Watch.
        link.failing = 1
        link.reachable = true
        link.began("turn-old")
        link.sendFixedLine(.late(care: nil), id: "turn-old", sessionId: "watch-s1")
        #expect(link.delivered.count == before, "its sendMessage failed")

        // The Watch asks again: it gets the fixed line, once.
        link.resume("turn-old", after: -1)
        #expect(link.delivered[before...].map(\.textChunk) == [DeleteAll.Busy.lateLine])

        // A second ask gets it again.
        link.resume("turn-old", after: -1)
        #expect(link.delivered[before...].map(\.textChunk) == [DeleteAll.Busy.lateLine, DeleteAll.Busy.lateLine])
        let all = Array(link.delivered[before...]) + link.transferred

        // Nothing else of the old turn is ever delivered after the wipe; nothing is on disk.
        #expect(all.allSatisfy { $0.textChunk == DeleteAll.Busy.lateLine && $0.audioChunk == nil })
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent(PrivateFiles.replyKept).path))
        #expect(!Round52KeptReplyTests.everything(in: folder).contains("turn-old"))
    }

    @Test func aFailedLastPartWithTheWatchAwayGoesWholeByType() throws {
        let folder = Round52KeptReplyTests.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var link = try Self.link(folder)
        Self.fencedTurn(&link)
        link.failing = 1
        link.reachable = false
        link.began("turn-old")
        let card = CareNotice(categories: [.distress])
        link.sendFixedLine(.busy(care: card), id: "turn-old", sessionId: "watch-s1")
        // The whole text goes by transferUserInfo past the fence: it is the fixed line and its card, nothing else.
        #expect(link.transferred.count == 1)
        #expect(link.transferred.first?.textChunk == DeleteAll.Busy.line)
        #expect(link.transferred.first?.wholeText == true && link.transferred.first?.care == card)
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent(PrivateFiles.replyKept).path))
    }

    @Test func theOldTurnsOwnPartsNeverPass() throws {
        let folder = Round52KeptReplyTests.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var link = try Self.link(folder)
        Self.fencedTurn(&link)
        let before = link.delivered.count
        // Before any fixed line: a resend of the old turn passes nothing (the wipe let its parts go).
        link.resume("turn-old", after: -1)
        #expect(link.delivered.count == before)
        // Her reply's rest after the wipe is fenced; then the fixed line; then the rest again is still fenced.
        link.send(Round52KeptReplyTests.chunk("turn-old", " a made-up rest", last: false))
        link.began("turn-old")
        link.sendFixedLine(.late(care: nil), id: "turn-old", sessionId: "watch-s1")
        link.send(Round52KeptReplyTests.chunk("turn-old", " a made-up end", last: true))
        link.resume("turn-old", after: -1)
        let after = link.delivered[before...]
        #expect(after.allSatisfy { $0.textChunk == DeleteAll.Busy.lateLine }, "only the fixed line, every time")
        #expect(after.count == 2)
    }

    @Test func isFixedLineTakesOnlyTheLinesOwnText() {
        var keeper = ReplyKeeper(file: PrivateFile(folder: Round52KeptReplyTests.folder(), name: PrivateFiles.replyKept),
                                 files: Round52KeptReplyTests.PlainFolders(),
                                 migrating: UserDefaults(suiteName: "round53-\(UUID().uuidString)")!, key: "k")
        let parts = keeper.stampFixedLine(.late(care: nil), id: "t1", sessionId: "watch-s1", at: 0)
        #expect(parts.allSatisfy(keeper.isFixedLine))
        var other = Round52KeptReplyTests.chunk("t1", "Some made-up words", last: true)
        #expect(!keeper.isFixedLine(other), "another text of the same turn")
        other = Round52KeptReplyTests.chunk("t2", DeleteAll.Busy.lateLine, last: true)
        #expect(!keeper.isFixedLine(other), "the same text for another turn")
        var voiced = parts[0]
        voiced.audioChunk = Data([1, 2])
        #expect(!keeper.isFixedLine(voiced), "no voice")
        #expect(keeper.fixedLineAgain(id: "t2", after: -1, at: 0) == nil, "another turn goes the usual way")
        keeper.wipe()
        #expect(keeper.fixedLineAgain(id: "t1", after: -1, at: 0) == nil, "Delete All lets it go")
        #expect(!keeper.isFixedLine(parts[0]))
    }

    /// Reviewer 54-1: once the Watch has confirmed the fixed line, a later ask for that turn got silence
    /// (fixedLineAgain answered [] where the ledger said gone, and the manager stopped before reply_gone).
    @Test func aResendAfterTheConfirmGetsGoneNotSilence() throws {
        let folder = Round52KeptReplyTests.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var link = try Self.link(folder)
        Self.fencedTurn(&link)
        link.began("turn-old")
        link.sendFixedLine(.late(care: nil), id: "turn-old", sessionId: "watch-s1")
        let last = try #require(link.delivered.last)
        #expect(last.textChunk == DeleteAll.Busy.lateLine)
        link.confirm("turn-old", through: last.part ?? 0)
        let before = link.delivered.count
        link.resume("turn-old", after: -1)
        #expect(link.gone == ["turn-old"], "an answer, not silence")
        #expect(link.delivered.count == before, "and nothing of the turn")
        var keeper = link.keeper
        #expect(keeper.fixedLineAgain(id: "turn-old", after: -1, at: 0) == nil, "the usual way answers gone")
    }
}
