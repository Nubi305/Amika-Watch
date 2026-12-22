// fable-review-core round 13: 13-1, Delete All called a stop() StreamingRelay did not have; 13-2, four senders of
// reply text or audio to the Watch were not fenced on the iPhone. Now one gate (PhoneConnectivityManager's send, its
// WatchReplyFence) takes every reply, and the senders are listed here, so a new one cannot go around it. Every id and
// line is made up.
import Foundation
import Testing
@testable import AmikaCore

@Suite struct WatchReplyFenceTests {
    static func reply(_ id: String) -> WCMessage {
        .talkReply(TalkReplyChunk(id: id, sessionId: "s", textChunk: "made-up words", textIsFinal: false, audioChunk: nil,
                                  audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: false, avatarState: "talking",
                                  fallback: false, error: "", timestamp: 1))
    }
    static func look(_ id: String) -> WCMessage {
        .lookReply(LookAnswer(id: id, description: "a made-up view", timestamp: 1, photoTaken: true, error: ""))
    }

    @Test func aTurnFromBeforeDeleteAllSendsNothingAfterIt() {
        var fence = WatchReplyFence()
        fence.heard(.lookRequest(LookAsk(id: "look-1", timestamp: 1, source: .watchButton)))
        fence.began("phone-1")
        let firstSeen = fence.allows(Self.reply("watch-1"))
        #expect(firstSeen, "first seen at its reply: it began after the last Delete All")
        fence.wipe()
        let watch1 = fence.allows(Self.reply("watch-1")), phone1 = fence.allows(Self.reply("phone-1"))
        let look1 = fence.allows(Self.look("look-1"))
        #expect(!watch1 && !phone1 && !look1)
        #expect(!fence.current("phone-1"))
        fence.began("phone-1")  // begun again with the same id: still the turn from before
        let again = fence.allows(Self.reply("phone-1"))
        #expect(!again)
        let after = fence.allows(Self.reply("watch-2"))
        #expect(after && fence.current("watch-2"), "a turn after Delete All goes out")
        let timeout = fence.allows(.talkTimeout(id: "watch-1", timestamp: 2))
        #expect(timeout, "only replies are fenced")
    }

    static func root() -> URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    static func swiftFiles(_ folder: String) throws -> [(String, String)] {
        let base = root().appendingPathComponent(folder)
        let paths = FileManager.default.enumerator(atPath: base.path)?.compactMap { $0 as? String }.filter { $0.hasSuffix(".swift") } ?? []
        return try paths.sorted().map { ("\(folder)/\($0)", try String(contentsOf: base.appendingPathComponent($0), encoding: .utf8)) }
    }

    /// Every line of the iPhone app that makes a talk_reply or look_reply to send goes through the manager's send.
    static let senders = [
        "AmikaPhone/Models/PhoneModel.swift": 17,  // message E: words taken back x2,
                                                   // resend x2, Look answer, relay(), Bridge stream, her mind/Lite,
                                                   // Look note, Look stream x2, Look answer, a stop phrase's end
                                                   // (endTalkQuietly, talk-flow), Delete All's fixed line to a Look
                                                   // (46-1); to a Talk/Text it goes by sendFixedLine (51-3)
                                                   // crisis-late (D-67001): a late flag's card (flaggedLate)
                                                   // idea-care: a flagged Quick Idea's card (ideaHeldForCare)
                                                   // care-after M5: the card alone, before her first word (raise)
        "AmikaPhone/Services/Notifications.swift": 2,
        // watch-real (ReplyParts.swift): the manager numbers a reply (send), resends kept parts (reply_resume) and
        // sends the whole text by transferUserInfo; each passes `replies.allows` first (checked below).
        "AmikaPhone/Services/PhoneServices.swift": 7,  // + sendFixedLine (49-3: only refuseDuringWipe calls it; 51-3:
                                                       // it takes a DeleteAll.FixedLine, never a chunk); + the fixed
                                                       // line again on the Watch's request (53-C)
    ]

    /// The manager's own reply lines (watch-real), each behind the gate.
    static let managerLines = [
        "deliver(.talkReply(keeper.ledger.stamp(chunk).chunk))",
        // 53-C: Delete All's fixed line again on the Watch's request (ReplyKeeper.fixedLineAgain: that line only).
        "for part in again { deliver(.talkReply(part)) }",
        "for part in parts where replies.allows(.talkReply(part)) {",
        "deliver(.talkReply(part))",
        "replies.allows(.talkReply(whole)) || keeper.isFixedLine(whole) else { return }  // 53-C",
        "WCSession.default.transferUserInfo(WCMessage.talkReply(whole).dictionary())",
    ]

    /// Reviewer 51-3: what goes past the fence is held by the type, not by its one caller: sendFixedLine takes which
    /// fixed line (a case with no text of its own, only the refused turn's care) and the turn's ids, and builds the
    /// chunks itself, so no other text can be handed to it.
    @Test func fixedLinesAloneGoPastTheFence() throws {
        let manager = try String(contentsOf: Self.root().appendingPathComponent("AmikaPhone/Services/PhoneServices.swift"), encoding: .utf8)
        #expect(manager.contains("func sendFixedLine(_ line: DeleteAll.FixedLine, id: String, sessionId: String) {"))
        let fixed = try PhoneHandsTurnBeginsWiringTests.body(of: "sendFixedLine", in: manager)
        #expect(fixed.contains("for part in keeper.stampFixedLine(line, id: id, sessionId: sessionId) {"))
        #expect(!fixed.contains("replies."), "it does not reopen the fence")
        let core = try String(contentsOf: Self.root().appendingPathComponent("AmikaCore/Sources/AmikaCore/DeleteAll.swift"), encoding: .utf8)
        let cases = core.components(separatedBy: "\n").filter { $0.trimmingCharacters(in: .whitespaces).hasPrefix("case ") }
        let fixedCases = cases.filter { $0.contains("(care: CareNotice?)") }
        #expect(fixedCases.map { $0.trimmingCharacters(in: .whitespaces) } == ["case busy(care: CareNotice?)", "case late(care: CareNotice?)"])
        // Each case's text is one of the two fixed lines, whatever care it carries.
        let card = CareNotice(categories: [.distress])
        for line in [DeleteAll.FixedLine.busy(care: nil), .late(care: nil), .busy(care: card), .late(care: card)] {
            let messages = line.messages(id: "t1", sessionId: "watch-s1", timestamp: 0)
            #expect(messages.count == 1 && messages[0].audioChunk == nil, "text only")
            #expect([DeleteAll.Busy.line, DeleteAll.Busy.lateLine].contains(messages[0].textChunk))
            #expect(messages[0].care == line.care)
        }
    }

    @Test func everyReplyToTheWatchPassesTheOneGate() throws {
        var found: [String: Int] = [:]
        for (path, text) in try Self.swiftFiles("AmikaPhone") {
            for line in text.components(separatedBy: "\n") where line.contains(".talkReply(") || line.contains(".lookReply(") {
                let code = line.trimmingCharacters(in: .whitespaces)
                if code.hasPrefix("//") || code.hasPrefix("case ") || code.hasPrefix("guard case") || code.hasPrefix("if case") { continue }
                let managerLine = path == "AmikaPhone/Services/PhoneServices.swift" && Self.managerLines.contains(code)
                #expect(code.contains("connectivity.send(.") || code.contains("PhoneConnectivityManager.shared.send(.") || managerLine,
                        "\(path): a reply sent around the gate: \(code)")
                found[path, default: 0] += 1
            }
            // WatchConnectivity is called directly only by the manager (and the art, presence and pocket channels,
            // which carry no reply of hers).
            if path != "AmikaPhone/Services/PhoneServices.swift" {
                #expect(!text.contains(".sendMessage("), "\(path) sends to the Watch around the gate")
            }
        }
        #expect(found == Self.senders, "a sender was added or removed: list it here once it goes through the gate")
        let manager = try String(contentsOf: Self.root().appendingPathComponent("AmikaPhone/Services/PhoneServices.swift"), encoding: .utf8)
        #expect(manager.contains("    func send(_ message: WCMessage) {\n        guard replies.allows(message) else {"))
        // watch-real: the numbered send is behind send's gate; the whole text and the resends check it themselves.
        #expect(manager.contains("        guard case .talkReply(let chunk) = message else { return deliver(message) }\n        deliver(.talkReply(keeper.ledger.stamp(chunk).chunk))"))
        #expect(manager.contains("case .parts(let parts):\n                for part in parts where replies.allows(.talkReply(part)) {\n                    deliver(.talkReply(part))"))
        #expect(manager.contains("    func sendOrQueue(_ message: WCMessage) {\n        guard replies.allows(message) else { return }"))
        #expect(manager.contains("        replies.heard(message)  // a Talk, Text or Look from the Watch begins its turn\n        onMessage?(message)"))
    }

    @Test func deleteAllEndsTheRunningStreamAndFencesFirst() throws {
        let model = try String(contentsOf: Self.root().appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let start = try #require(model.range(of: "private func wipeThisPhone() async -> String? {"))
        let body = model[start.upperBound...]
        let firstAwait = try #require(body.range(of: "await "))
        let fenced = try #require(body.range(of: "connectivity.wipeReplies()"))
        let stopped = try #require(body.range(of: "streaming.stopForDeleteAll()"))
        #expect(fenced.upperBound < firstAwait.lowerBound && stopped.upperBound < firstAwait.lowerBound, "before any await")
        #expect(model.contains("guard !gone(id) else { return }\n        if turnsAtWork.current == id { streaming.working(false) }"), "relay(): Chat, reminder, voice")
        #expect(model.contains("guard connectivity.isCurrent(relay.id) else { return }"), "finishStreamedTurn: Chat")
        #expect(model.contains("connectivity.began(id)  // the turn begins before its first await"))  // phoneTurn (round 36-1)
        let relay = try String(contentsOf: Self.root().appendingPathComponent("AmikaPhone/Services/StreamingRelay.swift"), encoding: .utf8)
        let stop = try #require(relay.range(of: "func stopForDeleteAll() {"))
        let stopBody = relay[stop.upperBound...].prefix(400)
        for step in ["stopped = true", "endStream?()", "voice.stop()", "relayed = nil", "watchTurn = nil", "clearQueue()"] {
            #expect(stopBody.contains(step), "stopForDeleteAll: \(step)")
        }
        #expect(relay.contains("defer { relayed = wipedSerial == serial ? nil : relay }"))
        #expect(relay.contains("if !diverted, wipedSerial != serial {"))
    }
}
