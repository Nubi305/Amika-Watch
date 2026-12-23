import Foundation
import Testing
@testable import AmikaCore

// crisis-late (D-67001; the Fable audit of step 1, items 1, 2 and 7): a late crisis flag reaches the Watch. Made-up
// turns. Each test drives AmikaCore's ReplyReceiver, the type the Watch app hands every talk_reply to.

@Suite("crisis-late: the Watch takes a late flag's line and card (audit items 1, 2, 7)")
struct CrisisLateWatchTests {
    static let care = CareNotice(categories: [.selfHarm], sources: ["model"])

    /// Her reply as the iPhone numbers it: one text part, her text complete, the turn's last part.
    static func reply(_ id: String, _ text: String) -> TalkReplyChunk {
        var chunk = TalkReplyChunk(id: id, sessionId: "s", textChunk: text, textIsFinal: true, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: "talking",
                                   fallback: false, error: "", timestamp: 1)
        chunk.part = 0
        chunk.lastPart = true
        return chunk
    }

    /// The late message as the iPhone sends it, through WatchConnectivity's dictionary and back.
    static func late(_ id: String, undone: Bool = true) throws -> TalkReplyChunk {
        let sent = WCMessage.talkReply(LateFlag.watchCare(id: id, sessionId: "s", care: care, timestamp: 9, undone: undone))
        guard case .talkReply(let got)? = WCMessage(dictionary: sent.dictionary()) else {
            Issue.record("the late message did not survive the dictionary")
            throw CancellationError()
        }
        return got
    }

    /// Item 1: after "Okay. Alarm set for tomorrow at 3am." is final, the late result's text was dropped (an
    /// unnumbered part after the text was done returned early). Now it takes her line's place, with the card.
    @Test func afterHerTextIsFinalTheLateLineReplacesItWithTheCard() throws {
        var receiver = ReplyReceiver()
        receiver.begin("w1", at: 0)
        let first = receiver.receive(Self.reply("w1", "Okay. Alarm set for tomorrow at 3am."), at: 1)
        #expect(first.textNowFinal && receiver.textDone)
        let late = try Self.late("w1")
        #expect(late.lateFlag && late.care?.showsCard == true)
        let step = receiver.receive(late, at: 3)
        let got = try #require(step.late)
        #expect(got.current && got.turnId == "w1" && got.line == LateFlag.line)
        #expect(got.care?.showsCard == true && receiver.care?.showsCard == true)
        #expect(receiver.shownText == LateFlag.line, "the alarm line is gone from what shows")
        #expect(step.ask == nil && step.confirm == nil, "never a part: nothing asked for or confirmed")
    }

    /// The same once the turn is settled (the iPhone let it go).
    @Test func aSettledTurnStillTakesIt() throws {
        var receiver = ReplyReceiver()
        receiver.begin("w1", at: 0)
        _ = receiver.receive(Self.reply("w1", "Okay. Alarm set for tomorrow at 3am."), at: 1)
        _ = receiver.phoneGone(id: "w1", at: 2)  // the iPhone kept nothing more of it: the turn is over
        #expect(receiver.settled)
        let step = receiver.receive(try Self.late("w1"), at: 30)
        #expect(step.late?.current == true && receiver.shownText == LateFlag.line)
    }

    /// Item 2: in Voice Chat the next turn (w2) has begun; the late result for w1 is another turn's. Its line and card
    /// still come (the Watch shows the card on the screen that is up), and w2's own reply is untouched.
    @Test func aRecentTurnsLateFlagReachesTheScreenOfTheNextTurn() throws {
        var receiver = ReplyReceiver()
        receiver.begin("w1", at: 0)
        _ = receiver.receive(Self.reply("w1", "Okay. Alarm set for tomorrow at 3am."), at: 1)
        receiver.begin("w2", at: 5)
        #expect(receiver.recentTurns == ["w1"])
        let step = receiver.receive(try Self.late("w1", undone: false), at: 6)
        #expect(step.otherTurn, "w2's parts are not touched")
        let got = try #require(step.late)
        #expect(!got.current && got.turnId == "w1" && got.line == LateFlag.lineNothingUndone && got.care?.showsCard == true)
        #expect(receiver.shownText.isEmpty && receiver.care == nil)
        let w2 = receiver.receive(Self.reply("w2", "Sure."), at: 7)
        #expect(w2.textNowFinal && receiver.shownText == "Sure.")
    }

    @Test func aTurnLongGoneOrNeverSeenGetsNothing() throws {
        var receiver = ReplyReceiver()
        receiver.begin("w0", at: 0)
        for n in 1...ReplyReceiver.recentKept + 1 { receiver.begin("w\(n)", at: TimeInterval(n)) }
        #expect(!receiver.recentTurns.contains("w0"))
        #expect(receiver.receive(try Self.late("w0"), at: 20).late == nil)
        #expect(receiver.receive(try Self.late("never"), at: 20).late == nil)
        var wiped = ReplyReceiver()  // Delete All: a fresh receiver knows no turn
        #expect(wiped.receive(try Self.late("w9"), at: 21).late == nil)
    }

    /// An older Watch reads none of it as a part: no number, so its text shows only if her text was not complete.
    @Test func theKeyIsOptionalBothWays() throws {
        let plain = Self.reply("w1", "Hi")
        guard case .talkReply(let back)? = WCMessage(dictionary: WCMessage.talkReply(plain).dictionary()) else {
            Issue.record("round trip")
            return
        }
        #expect(!back.lateFlag)
        #expect(try Self.late("w1").part == nil)
    }

    /// Item 6: every late flag gets her fixed line; the line says what was stopped only when something was.
    @Test func everyLateFlagGetsAFixedLine() {
        #expect(LateFlag.line(undone: true) == LateFlag.line && LateFlag.line(undone: false) == LateFlag.lineNothingUndone)
        #expect(LateFlag.lineNothingUndone.hasSuffix(CrisisCard.line) && !LateFlag.lineNothingUndone.contains("stopped"))
        #expect(LateFlag.isLate(first: false, undone: false) && LateFlag.isLate(first: true, undone: true))
        #expect(!LateFlag.isLate(first: true, undone: false), "an in-time flag's reply already was the crisis reply")
    }

    // MARK: the apps' wiring, read from source (they do not build on Linux)

    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func theWatchShowsTheLateLineAndCard() throws {
        let watch = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(watch.contains("case .talkReply(let r) where r.lateFlag:\n            if r.id == talkId, r.spokenOnPhone { replySpokenOnPhone = true }  // the iPhone says the line, not the Watch\n            applyLate(receiver.receive(r, at: now))"))
        let late = try #require(watch.range(of: "fileprivate func applyLate(_ step: ReplyReceiver.Step) {"))
        let body = String(watch[late.upperBound...].prefix(1500))
        #expect(body.contains("transcript[i] = late.line"))
        #expect(body.contains("lateCare = TurnVerdicts.stronger(lateCare, care)"))
        // review-64: every card on the Watch is the one WristCard keeps (WristCardTests); a late flag raises it
        #expect(watch.contains("if let lateCare { cardMoment(.flagged(lateCare)) }"))
        #expect(watch.contains("CrisisCard.forReply(WristCardStore.shared.care, settings: settings)"))
        #expect(watch.components(separatedBy: "transcriptTurns[talkId] = transcript.count - 1").count == 4)
    }

    @Test func theIPhoneSendsItAndGivesSiriTurnsASurface() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("guard !wiped(id), LateFlag.isLate(first: first && !doneOnWatch.contains(id), undone: undone) else { return }"))
        #expect(model.contains("chat.append(ChatLine(fromAmika: true, text: line, at: Date(), care: care, turnId: id))"))
        #expect(model.contains("if source == .intent, let card = CrisisCard.forReply(care, settings: settings) {"))
        #expect(model.contains("await AmikaNotifications.shared.postLateCard()"))
        let notes = try Self.source("AmikaPhone/Services/Notifications.swift")
        #expect(notes.contains("content.title = CrisisCard.title\n        content.body = LateFlag.lineNothingUndone"))
    }
}
