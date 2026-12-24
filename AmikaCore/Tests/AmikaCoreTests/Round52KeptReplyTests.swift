import Foundation
import Testing
@testable import AmikaCore

/// Lead after round 51: "every path" no longer rests on source pins alone. The kept-reply file's one reader and one
/// writer are AmikaCore's ReplyKeeper now (moved out of PhoneConnectivityManager, no change of behaviour), so a whole
/// Delete All runs here against a folder of its own: a turn in flight, a fenced turn's late line, a resend after, and
/// a refusal while the Mac part runs. At the end the folder holds no kept-reply file and no turn id. `Link` below
/// replays the manager's steps line for line (pinned to PhoneServices.swift at the bottom). Every text is made up.
@Suite struct Round52KeptReplyTests {
    final class PlainFolders: ProtectedFolders, @unchecked Sendable {
        func make(_ folder: URL, protection: DataProtection) throws {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        func reprotect(_ folder: URL, protection: DataProtection) throws {}
        func opening(_ file: URL) throws {}
    }

    /// PhoneConnectivityManager's reply paths, as the manager runs them (send, sendFixedLine, replyLink, wipeReplies),
    /// with WatchConnectivity's delivery replaced by a list.
    struct Link {
        var keeper: ReplyKeeper
        var replies = WatchReplyFence()
        /// What WatchConnectivity took (sendMessage), and what went by transferUserInfo (the whole text).
        var delivered: [TalkReplyChunk] = []
        var transferred: [TalkReplyChunk] = []
        /// The turns the iPhone answered `reply_gone` for (54-1: never silence).
        var gone: [String] = []
        /// The next this many deliveries fail (the Watch away); `reachable` is what the iPhone saw then.
        var failing = 0
        var reachable = true

        init(folder: URL, defaults: UserDefaults) {
            keeper = ReplyKeeper(file: PrivateFile(folder: folder, name: PrivateFiles.replyKept), files: PlainFolders(),
                                 migrating: defaults, key: "amika.replyKept.test")
        }

        mutating func began(_ id: String) { replies.began(id) }

        /// deliver: a failed send of a reply part may send her whole text instead (sendWholeTextIfDue).
        mutating func deliver(_ chunk: TalkReplyChunk) {
            guard failing > 0 else { delivered.append(chunk); return }
            failing -= 1
            guard let whole = keeper.ledger.dropped(id: chunk.id, lastPart: chunk.lastPart, reachable: reachable),
                  replies.allows(.talkReply(whole)) || keeper.isFixedLine(whole) else { return }
            transferred.append(whole)
            keeper.keep()
        }

        mutating func send(_ chunk: TalkReplyChunk) {
            guard replies.allows(.talkReply(chunk)) else { return }
            deliver(keeper.ledger.stamp(chunk, at: 0).chunk)
            keeper.keep()
        }

        mutating func sendFixedLine(_ line: DeleteAll.FixedLine, id: String, sessionId: String) {
            for part in keeper.stampFixedLine(line, id: id, sessionId: sessionId, at: 0) {
                deliver(part)
            }
            keeper.keep()
        }

        mutating func resume(_ id: String, after: Int) {
            if let again = keeper.fixedLineAgain(id: id, after: after, at: 0) {
                for part in again { deliver(part) }
            } else {
                switch keeper.ledger.resend(id: id, after: after, at: 0) {
                case .parts(let parts):
                    for part in parts where replies.allows(.talkReply(part)) { deliver(part) }
                case .gone:
                    gone.append(id)  // reply_gone: the Watch ends the turn with what it has
                }
            }
            keeper.keep()
        }

        mutating func confirm(_ id: String, through: Int) {
            keeper.ledger.confirm(id: id, through: through)
            keeper.keep()
        }

        mutating func wipeReplies() {
            replies.wipe()
            keeper.wipe()
        }
    }

    static func chunk(_ id: String, _ text: String, last: Bool) -> TalkReplyChunk {
        TalkReplyChunk(id: id, sessionId: "watch-s1", textChunk: text, textIsFinal: last, audioChunk: nil, audioChunkIndex: 0,
                       audioTotalChunks: 0, audioIsFinal: last, avatarState: "idle", fallback: false, error: "", timestamp: 0)
    }

    static func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("kept-reply-\(UUID().uuidString)", isDirectory: true)
    }

    static func defaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "round52-\(UUID().uuidString)"))
    }

    /// Every byte left in the folder, as text ("" when the folder is gone).
    static func everything(in folder: URL) -> String {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.map { name in
            name + ":" + ((try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)) ?? "")
        }.joined(separator: "\n")
    }

    @Test func aWholeDeleteAllLeavesNoKeptReplyAndNoTurnId() throws {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var link = Link(folder: folder, defaults: try Self.defaults())
        let kept = folder.appendingPathComponent(PrivateFiles.replyKept)

        // A Watch turn in flight: its first part went, and is kept for a relaunch.
        link.began("turn-old")
        link.send(Self.chunk("turn-old", "A made-up first part", last: false))
        #expect(FileManager.default.fileExists(atPath: kept.path))
        #expect(Self.everything(in: folder).contains("turn-old"))

        // Delete All, in wipeThisPhone's order: the replies first, then the private folder.
        link.wipeReplies()
        #expect(!FileManager.default.fileExists(atPath: kept.path), "the keeper's wipe removes it")
        try? FileManager.default.removeItem(at: folder)  // PhonePrivateFiles.deleteAll()

        // The old turn's own reply goes on after the wipe: fenced, not sent, nothing written.
        link.send(Self.chunk("turn-old", " and a made-up rest", last: true))
        #expect(link.delivered.count == 1)

        // 49-3: the late line to the fenced turn goes past the fence, memory-only.
        link.began("turn-old")  // refuseDuringWipe's began: a no-op for a known id, the fence stays
        link.sendFixedLine(.late(care: nil), id: "turn-old", sessionId: "watch-s1")
        #expect(link.delivered.last?.textChunk == DeleteAll.Busy.lateLine)

        // The Watch asks for it again (53-C): the fixed line again, and nothing else of the old turn.
        link.resume("turn-old", after: -1)
        #expect(link.delivered.filter { $0.id == "turn-old" }.map(\.textChunk)
                == ["A made-up first part", DeleteAll.Busy.lateLine, DeleteAll.Busy.lateLine])

        // While the Mac part runs: a new Watch turn is refused with the fixed line and a card, and asked for again.
        link.began("turn-during")
        let card = CareNotice(categories: [.distress])
        link.sendFixedLine(.busy(care: card), id: "turn-during", sessionId: "watch-s1")
        link.resume("turn-during", after: -1)
        let during = link.delivered.filter { $0.id == "turn-during" }
        #expect(during.count == 2 && during.allSatisfy { $0.textChunk == DeleteAll.Busy.line && $0.care == card },
                "a turn begun during the wipe gets its line again from memory")

        // The end of every path: no kept-reply file, no turn id, nothing of the old reply.
        #expect(!FileManager.default.fileExists(atPath: kept.path))
        let left = Self.everything(in: folder)
        for gone in ["turn-old", "turn-during", "made-up", DeleteAll.Busy.line, DeleteAll.Busy.lateLine] {
            #expect(!left.contains(gone), "left on disk: \(gone)")
        }

        // The Watch confirms; and a turn after the wipe is kept as before (the writer still works here).
        link.confirm("turn-during", through: 0)
        #expect(!FileManager.default.fileExists(atPath: kept.path))
        link.began("turn-after")
        link.send(Self.chunk("turn-after", "A made-up reply after the wipe", last: false))
        #expect(Self.everything(in: folder).contains("turn-after"))
        #expect(!Self.everything(in: folder).contains("turn-old"))
    }

    @Test func aRelaunchAfterDeleteAllRestoresNothing() throws {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let defaults = try Self.defaults()
        var link = Link(folder: folder, defaults: defaults)
        link.began("turn-old")
        link.send(Self.chunk("turn-old", "A made-up first part", last: false))
        #expect(Link(folder: folder, defaults: defaults).keeper.ledger.turnId == "turn-old", "kept across a relaunch")
        link.wipeReplies()
        link.began("turn-old")
        link.sendFixedLine(.late(care: nil), id: "turn-old", sessionId: "watch-s1")
        let relaunched = Link(folder: folder, defaults: defaults)
        #expect(relaunched.keeper.ledger.turnId == nil, "nothing is resent to the Watch after a relaunch")
    }

    /// `Link` is the manager's code: each line it replays is pinned here.
    @Test func linkReplaysTheManager() throws {
        let manager = try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaPhone/Services/PhoneServices.swift"),
                                 encoding: .utf8)
        let send = try PhoneHandsTurnBeginsWiringTests.body(of: "send", in: manager)
        #expect(send.contains("guard replies.allows(message) else {"))
        #expect(send.contains("deliver(.talkReply(keeper.ledger.stamp(chunk).chunk))\n        keepLedger()"))
        let fixed = try PhoneHandsTurnBeginsWiringTests.body(of: "sendFixedLine", in: manager)
        #expect(fixed.contains("for part in keeper.stampFixedLine(line, id: id, sessionId: sessionId) {\n            deliver(.talkReply(part))\n        }\n        keepLedger()"))
        let whole = try PhoneHandsTurnBeginsWiringTests.body(of: "sendWholeTextIfDue", in: manager)
        #expect(whole.contains("let whole = keeper.ledger.dropped(id: chunk.id, lastPart: chunk.lastPart, reachable: WCSession.default.isReachable),"))
        #expect(whole.contains("replies.allows(.talkReply(whole)) || keeper.isFixedLine(whole) else { return }"))
        let link = try PhoneHandsTurnBeginsWiringTests.body(of: "replyLink", in: manager)
        #expect(link.contains("if let again = keeper.fixedLineAgain(id: id, after: after) {\n                for part in again { deliver(.talkReply(part)) }\n                break\n            }"))
        #expect(link.contains("switch keeper.ledger.resend(id: id, after: after, voiceAfter: voiceAfter, underWay: PhonePocket.shared.isOpen(id)) {"))
        #expect(link.contains("for part in parts where replies.allows(.talkReply(part)) {"))
        #expect(link.contains("case .gone:\n") && link.contains("deliver(.replyLink(.gone(id: id, timestamp: Date().timeIntervalSince1970)))"))
        #expect(link.contains("keeper.ledger.confirm(id: id, through: through)"))
        #expect(link.hasSuffix("        keepLedger()\n    }\n") || link.contains("        }\n        keepLedger()"))
        let wipe = try PhoneHandsTurnBeginsWiringTests.body(of: "wipeReplies", in: manager)
        #expect(wipe.contains("replies.wipe()\n        keeper.wipe()"))
        #expect(manager.contains("private func keepLedger() { keeper.keep() }"))
        // wipeThisPhone: the replies are wiped before the private folder goes, and before any refusal.
        let phone = try PhoneHandsTurnBeginsWiringTests.body(of: "wipeThisPhone", in: PhoneHandsTurnBeginsWiringTests.phoneModel())
        let replies = try #require(phone.range(of: "connectivity.wipeReplies()")).lowerBound
        let files = try #require(phone.range(of: "PhonePrivateFiles.deleteAll()")).lowerBound
        #expect(replies < files)
    }
}
