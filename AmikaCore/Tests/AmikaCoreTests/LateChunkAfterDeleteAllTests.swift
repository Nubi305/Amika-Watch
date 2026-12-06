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
        let matched = try #require(watch.range(of: "case .talkReply(let r) where TalkReplyMatch.matches"))
        let next = try #require(watch.range(of: "case .chunkMissing", range: matched.upperBound..<watch.endIndex))
        let handled = watch[matched.upperBound..<next.lowerBound]
        for effect in ["Keys.lastText", "amika.lastReplyMode", "transcript.append", "replay.finish", "notifyReplyIfInBackground",
                       "player.speak"] {
            #expect(handled.contains(effect), "\(effect) is outside the matched turn")
        }
    }
}
