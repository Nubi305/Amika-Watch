import Foundation
import Testing
@testable import AmikaCore

// crash-hunt (F-crash-27800): build 28 crashed when the person texted her. PhoneHerMind.prepareIfReady (@MainActor)
// built her BrainMindModel with a plain closure literal for `makeRequest`, so the closure was main-actor isolated, and
// `stream` called it on her turn's thread. These pin the fix: the closure is @Sendable (a model made in @MainActor
// code reads it as one), and a model made on the main actor streams when it is called from a detached task.
@Suite("Her mind's request closure is never main-actor isolated")
struct BrainMindModelSendableTests {
    @MainActor
    private static func madeOnTheMainActor(_ mind: BrainFakeMind) -> BrainMindModel<BrainFakeMind> {
        BrainMindModel(mind, prefixCount: 1) { @Sendable messages, prefix in
            FakeMindRequest(messages: messages, prefixCount: prefix)
        }
    }

    @Test("makeRequest is @Sendable: a non-Sendable closure no longer compiles into it")
    @MainActor
    func theClosureIsSendable() {
        let model = Self.madeOnTheMainActor(BrainFakeMind(["hi"]))
        let make: @Sendable ([BrainMessage], Int) -> FakeMindRequest = model.makeRequest  // compiles only when @Sendable
        #expect(make([BrainMessage(role: "user", content: "hello")], 0).prefixCount == 0)
    }

    @Test("A model made on the main actor streams her reply from a detached task")
    func streamsFromADetachedTask() async throws {
        let mind = BrainFakeMind(["Hi", " there"])
        let model = await Self.madeOnTheMainActor(mind)
        let said = try await Task.detached {
            var text = ""
            for try await token in model.stream([BrainMessage(role: "system", content: "persona"),
                                                 BrainMessage(role: "user", content: "😀🎉")]) { text += token }
            return text
        }.value
        #expect(said == "Hi there")
        #expect(mind.requests.map(\.prefixCount) == [1])
    }
}
