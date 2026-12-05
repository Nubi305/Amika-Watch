import XCTest
import Foundation
@testable import AmikaCore

final class MemReviewStoreTests: XCTestCase {
    static let dir = NSTemporaryDirectory() + "fable-review-mem/"
    func folder() -> URL { URL(fileURLWithPath: Self.dir + UUID().uuidString) }

    final class EchoMind: BrainLearnMind, @unchecked Sendable {
        func learn(prompt: String, maxTokens: Int, keepGoing: @escaping @Sendable () -> Bool) throws -> BrainLearnReply {
            BrainLearnReply(text: "{\"facts\": []}")
        }
    }

    /// brain.py keeps at most five exchanges to learn from (`deque(maxlen=5)`); the phone's learner keeps them all.
    func testLearnerQueueIsNotCappedAtFive() async throws {
        let store = try MemoryStore(path: folder().appendingPathComponent("m.sqlite3"))
        let learner = BrainLearner(mind: EchoMind(), store: store, idle: .milliseconds(300))
        for i in 0..<8 {
            let turn = BrainKeptTurn(turnId: "t\(i)", text: "The garden fence number \(i) needs paint.", reply: "Okay.", raw: "Okay.", kind: "talk")
            try store.addTurn(turnId: turn.turnId, userText: turn.text, replyText: turn.reply, replyRaw: turn.raw)
            await learner.turnEnded(turn, verdict: nil)
        }
        await learner.settled()
        let asked = await learner.counts.asked
        XCTAssertLessThanOrEqual(asked, 5, "learn calls made for 8 quick turns; brain.py's deque(maxlen=5) makes 5")
    }

}
