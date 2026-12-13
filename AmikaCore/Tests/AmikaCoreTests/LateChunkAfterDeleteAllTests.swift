// fable-review-app round 11 (the lead's item A): Delete All while her reply streams to the Watch. The logic that runs
// on Linux is tested here; the app and Watch wiring is checked as source (not run on a device or simulator).
import Foundation
import Testing
@testable import AmikaCore

@Suite("A reply chunk after Delete All (app review round 11)")
struct LateChunkAfterDeleteAllTests {
    static func root() -> URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    @Test("A chunk of a turn from before Delete All is not sent; a turn begun after it is")
    func theIPhoneSendsNothingOfADeletedTurn() {
        var fence = WipeFence()
        var sent: [String] = []
        fence.start("t1")
        #expect(fence.forward("t1", "first words") { sent.append($0) })
        fence.wipe()  // Delete All
        #expect(!fence.forward("t1", "words after Delete All") { sent.append($0) })
        fence.start("t2")
        #expect(fence.forward("t2", "a new turn") { sent.append($0) })
        #expect(sent == ["first words", "a new turn"])
    }

    @Test("At the Watch, after its wipe a late chunk matches no turn")
    func theWatchMatchesNothingAfterItsWipe() {
        #expect(TalkReplyMatch.matches("t1", talkId: "t1"))
        #expect(!TalkReplyMatch.matches("t1", talkId: ""), "after the wipe the Watch's turn id is empty")
        #expect(!TalkReplyMatch.matches("", talkId: ""), "an empty id matches nothing")
    }

    @Test("The iPhone forwards through the fence and Delete All stops her replies")
    func theIPhoneIsWired() throws {
        let model = try String(contentsOf: Self.root().appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("brain.forward(id, chunk) { chunk in"))
        #expect(!model.contains("            brain.heard(id, chunk)\n            if fromWatch { connectivity.send(.talkReply(chunk)) }\n        }"),
                "the chunk callback sends without the fence")
        #expect(model.contains("turnStops[id] = { producer.cancel() }"))
        #expect(model.contains("turnStops.values.forEach { $0() }"))
        #expect(model.contains("streaming.stopForDeleteAll()"))
    }

    @Test("The Watch's wipe clears its turn, so nothing after it is stored, shown, spoken or announced")
    func theWatchIsWired() throws {
        let watch = try String(contentsOf: Self.root().appendingPathComponent("AmikaWatch/ViewModels/WatchViewModel.swift"),
                               encoding: .utf8)
        #expect(watch.contains("case .talkReply(let r) where TalkReplyMatch.matches(r.id, talkId: talkId):"))
        let wipe = try #require(watch.range(of: "private func wipeThisWatch()"))
        let body = watch[wipe.upperBound...].prefix(2_000)
        #expect(body.contains("talkId = \"\""))
        #expect(body.contains("replyTextFinal = false"))
        // Everything a final chunk stores, shows, speaks or announces is inside the matched case: lastText,
        // lastReplyMode, the transcript, the replay, the notification and the system voice (player.speak).
        // watch-real: the matched case hands the chunk to the reply receiver, whose step goes to applyReply; a step of
        // another turn (or of none, after the wipe's fresh receiver) does nothing there. Everything a final chunk
        // stores, shows, speaks or announces is in applyReply and showWholeText, reached only that way: lastText,
        // lastReplyMode, the transcript, the replay, the notification and the system voice (player.speak).
        #expect(body.contains("receiver = ReplyReceiver()"))
        #expect(body.contains("UserDefaults.standard.removeObject(forKey: \"amika.replyOpenTurn\")"))
        #expect(watch.contains("case .talkReply(let r) where TalkReplyMatch.matches(r.id, talkId: talkId):\n"
            + "            // watch-real: the receiver numbers her parts"))
        #expect(watch.contains("            applyReply(receiver.receive(r, at: now), chunk: r)\n"))
        let apply = try #require(watch.range(of: "fileprivate func applyReply(_ step: ReplyReceiver.Step, chunk r: TalkReplyChunk?) {"))
        let applyEnd = try #require(watch.range(of: "fileprivate func keepOpenTurn()", range: apply.upperBound..<watch.endIndex))
        let handled = watch[apply.upperBound..<applyEnd.lowerBound]
        // Round 34: the card line before the guard also needs a step of this turn (a wipe's fresh receiver has none).
        #expect(handled.hasPrefix("\n        defer {\n"))
        #expect(handled.contains("            if !step.otherTurn, let care = receiver.care, !replyText.isEmpty, lastCare != care { lastCare = care }\n"
            + "            keepOpenTurn()\n        }\n        guard !step.otherTurn, !step.duplicate else { return }"))
        for effect in ["Keys.lastText", "amika.lastReplyMode", "transcript.append", "replay.finish", "notifyReplyIfInBackground",
                       "player.speak"] {
            #expect(handled.contains(effect), "\(effect) is outside the matched turn")
        }
        // Every caller of applyReply is a step of the receiver (which knows only the turn it began).
        let callers = watch.components(separatedBy: "applyReply(").dropFirst().map { String($0.prefix(30)) }
        #expect(callers.allSatisfy { $0.hasPrefix("receiver.") || $0.hasPrefix("_ step:") }, "\(callers)")
    }
}
