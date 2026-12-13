import Foundation
import Testing
@testable import AmikaCore

/// Reviewer round 51 (51-4): Delete All's fixed line writes no kept copy. The line said to a refused or late Watch
/// turn is stamped memory-only, so the kept-reply file (turn ids and parts, PrivateFiles.replyKept) is removed, never
/// written, on every wipe path: wipeThisPhone's late line after PhonePrivateFiles.deleteAll(), and every refusal later,
/// the ones while the Mac part runs included. Every line of text is made up.
@Suite struct Round51WipeTests {
    static func chunk(_ id: String, _ text: String, last: Bool = true) -> TalkReplyChunk {
        TalkReplyChunk(id: id, sessionId: "watch-s1", textChunk: text, textIsFinal: last, audioChunk: nil, audioChunkIndex: 0,
                       audioTotalChunks: 0, audioIsFinal: last, avatarState: "idle", fallback: false, error: "", timestamp: 0)
    }

    @Test func aFixedLineIsKeptInMemoryOnly() throws {
        var ledger = ReplyLedger()
        for message in DeleteAll.FixedLine.late(care: nil).messages(id: "t-old", sessionId: "watch-s1", timestamp: 0) {
            _ = ledger.stamp(message, at: 0, onDisk: false)
        }
        #expect(ledger.memoryOnly)
        #expect(ledger.kept == nil, "nothing for keepLedger to write: the file is removed")
        // The Watch can still ask for it again: the part is there in memory.
        let resent = ledger.resend(id: "t-old", after: -1, at: 0)
        guard case .parts(let parts) = resent else { Issue.record("the line is gone from memory too"); return }
        #expect(parts.map(\.textChunk) == [DeleteAll.Busy.lateLine])
    }

    @Test func aFixedLineReplacesAKeptTurn() throws {
        // A kept turn, then a fixed line to another: the old turn is forgotten (one is kept) and nothing is on disk.
        var ledger = ReplyLedger()
        _ = ledger.stamp(Self.chunk("t1", "A made-up reply.", last: false), at: 0)
        #expect(ledger.kept?.id == "t1")
        _ = ledger.stamp(Self.chunk("t2", DeleteAll.Busy.line), at: 1, onDisk: false)
        #expect(ledger.kept == nil)
    }

    @Test func theNextTurnIsKeptAgain() throws {
        var ledger = ReplyLedger()
        _ = ledger.stamp(Self.chunk("t1", DeleteAll.Busy.line), at: 0, onDisk: false)
        _ = ledger.stamp(Self.chunk("t2", "A made-up reply after the wipe.", last: false), at: 1)
        #expect(!ledger.memoryOnly)
        #expect(ledger.kept?.id == "t2", "only the fixed line's turn was memory-only")
    }

    @Test func aLaterPartOfTheSameTurnStaysOffDisk() throws {
        var ledger = ReplyLedger()
        _ = ledger.stamp(Self.chunk("t1", DeleteAll.Busy.line, last: false), at: 0, onDisk: false)
        _ = ledger.stamp(Self.chunk("t1", " more", last: true), at: 1)
        #expect(ledger.kept == nil)
    }

    static func manager() throws -> String {
        try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaPhone/Services/PhoneServices.swift"),
                   encoding: .utf8)
    }

    /// Every Watch line refuseDuringWipe sends goes by sendFixedLine (fenced or not), so no refusal on any wipe path,
    /// late or while the Mac part runs, reaches `send`, the path that keeps a copy on disk.
    @Test func everyRefusalGoesByTheMemoryOnlyPath() throws {
        let refuse = try PhoneHandsTurnBeginsWiringTests.body(of: "refuseDuringWipe", in: PhoneHandsTurnBeginsWiringTests.phoneModel())
        #expect(refuse.contains("connectivity.sendFixedLine(line, id: id, sessionId: sessionId)"))
        #expect(!refuse.contains("connectivity.send("), "no refused line goes by the path that keeps a copy")
        let fixed = try PhoneHandsTurnBeginsWiringTests.body(of: "sendFixedLine", in: Self.manager())
        #expect(fixed.contains("for part in keeper.stampFixedLine(line, id: id, sessionId: sessionId) {"))  // 53-C: memory-only inside
        #expect(fixed.contains("keepLedger()"), "the file is rewritten from the ledger: removed, since kept is nil")
    }

    /// The kept-reply file has one reader and one writer: the manager names it once, for its ReplyKeeper (round 52),
    /// and the keeper writes what the ledger keeps (nil removes the file, PrivateFile.write).
    @Test func theKeptReplyFileHasOneWriter() throws {
        let manager = try Self.manager()
        #expect(manager.components(separatedBy: "PrivateFiles.replyKept").count == 2, "named once, for the keeper")
        #expect(manager.contains("ReplyKeeper(file: PhonePrivateFiles.file(PrivateFiles.replyKept), files: PhoneProtectedFolders(),"))
        #expect(!manager.contains("PhonePrivateFiles.write("), "every write goes by the keeper")
        for (path, text) in try WatchReplyFenceTests.swiftFiles("AmikaPhone") where path != "AmikaPhone/Services/PhoneServices.swift" {
            #expect(!text.contains("replyKept"), "\(path) touches the kept-reply file")
        }
    }

    /// Not checked by the reviewer: what the Watch does with the late line. It goes before delete_all (wipeThisPhone
    /// sends delete_all last), so the Watch shows it for its open Talk, and then its own wipe takes it off the screen
    /// at once: talkId and the reply text are cleared. A copy that comes after the Watch's wipe matches no turn
    /// (TalkReplyMatch: an empty talkId matches nothing) and is not shown. So the Watch does not show the late line
    /// after its own wipe; it is fixed text either way, and nothing of it is kept on the Watch.
    @Test func theWatchClearsTheLateLineWithItsOwnWipe() throws {
        let watch = try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaWatch/ViewModels/WatchViewModel.swift"),
                               encoding: .utf8)
        let wipe = try PhoneHandsTurnBeginsWiringTests.body(of: "wipeThisWatch", in: watch)
        #expect(wipe.contains("talkId = \"\""))
        #expect(wipe.contains("replyText = \"\""))
        #expect(wipe.contains("talk = TalkMachine()"))
        #expect(watch.contains("case .talkReply(let r) where TalkReplyMatch.matches(r.id, talkId: talkId):"))
        #expect(!TalkReplyMatch.matches("t-old", talkId: ""), "a line after the Watch's wipe is not shown")
    }
}
