import Foundation
import Testing
@testable import AmikaCore

// Review fable-app item 13: MindError.tooLong is handled by asking again with less history. Made-up text only.
@Suite struct BrainFittingModelTests {
    /// Refuses any prompt with more than `fits` messages, as llama.cpp refuses one over its context; records each ask.
    final class Fake: BrainModel, @unchecked Sendable {
        let fits: Int
        var failAfterFirstToken = false
        var asked: [[BrainMessage]] = []
        init(fits: Int) { self.fits = fits }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            asked.append(messages)
            let (fits, failLate) = (self.fits, failAfterFirstToken)
            return AsyncThrowingStream { go in
                if messages.count > fits {
                    if failLate { go.yield("Hi") }
                    go.finish(throwing: MindError.tooLong(tokens: 5000, context: 4096))
                } else {
                    go.yield("Hi"); go.yield(" there."); go.finish()
                }
            }
        }
    }

    /// System, one example pair (prefix 3), `pairs` history pairs, then his message.
    func prompt(pairs: Int) -> [BrainMessage] {
        var out = [BrainMessage(role: "system", content: "made-up persona"),
                   BrainMessage(role: "user", content: "example"), BrainMessage(role: "assistant", content: "example reply")]
        for n in 0..<pairs {
            out += [BrainMessage(role: "user", content: "he said \(n)"), BrainMessage(role: "assistant", content: "she said \(n)")]
        }
        return out + [BrainMessage(role: "user", content: "the made-up question now")]
    }

    func collect(_ stream: AsyncThrowingStream<String, Error>) async -> (String, Error?) {
        var text = ""
        do { for try await t in stream { text += t } } catch { return (text, error) }
        return (text, nil)
    }

    @Test func aPromptThatDoesNotFitIsAskedAgainWithTheOldestHalfOfHistoryLeftOut() async {
        let fake = Fake(fits: 3 + 2 * 3 + 1)  // three pairs fit
        let model = BrainFittingModel(fake, prefixCount: 3)
        let (text, error) = await collect(model.stream(prompt(pairs: 12)))
        #expect(error == nil)
        #expect(text == "Hi there.")
        #expect(fake.asked.map(\.count) == [28, 16, 10])  // 12 pairs, then 6, then 3
        let last = fake.asked.last!
        #expect(Array(last.prefix(3)) == Array(prompt(pairs: 12).prefix(3)))  // her prefix untouched
        #expect(last.last?.content == "the made-up question now")  // his message untouched
        #expect(last[3].content == "he said 9")  // the newest pairs are the ones kept
    }

    @Test func withNoHistoryLeftTheErrorGoesOn() async {
        let fake = Fake(fits: 2)
        let (text, error) = await collect(BrainFittingModel(fake, prefixCount: 3).stream(prompt(pairs: 2)))
        #expect(text.isEmpty)
        #expect(error as? MindError == .tooLong(tokens: 5000, context: 4096))
        #expect(fake.asked.map(\.count) == [8, 6, 4])
    }

    @Test func aReplyAlreadyStartedIsNeverAskedAgain() async {
        let fake = Fake(fits: 4)
        fake.failAfterFirstToken = true
        let (text, error) = await collect(BrainFittingModel(fake, prefixCount: 3).stream(prompt(pairs: 2)))
        #expect(text == "Hi")
        #expect(error != nil)
        #expect(fake.asked.count == 1)
    }

    @Test func otherErrorsAreNotRetried() async {
        final class Broken: BrainModel, @unchecked Sendable {
            var asks = 0
            func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
                asks += 1
                return AsyncThrowingStream { $0.finish(throwing: MindError.decodeFailed(-1)) }
            }
        }
        let broken = Broken()
        let (_, error) = await collect(BrainFittingModel(broken, prefixCount: 3).stream(prompt(pairs: 4)))
        #expect(error as? MindError == .decodeFailed(-1))
        #expect(broken.asks == 1)
    }

    @Test func aPromptThatFitsIsSentAsItIs() async {
        let fake = Fake(fits: 100)
        let (text, _) = await collect(BrainFittingModel(fake, prefixCount: 3).stream(prompt(pairs: 12)))
        #expect(text == "Hi there.")
        #expect(fake.asked == [prompt(pairs: 12)])
    }

    @Test func shorterKeepsThePrefixAndHisMessage() {
        #expect(BrainFittingModel.shorter(prompt(pairs: 0), prefixCount: 3) == nil)
        #expect(BrainFittingModel.shorter(prompt(pairs: 1), prefixCount: 3) == prompt(pairs: 0))
        #expect(BrainFittingModel.shorter(prompt(pairs: 5), prefixCount: 3)?.count == 3 + 4 + 1)
    }
}
