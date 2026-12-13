import Foundation
import Testing
@testable import AmikaCore

/// memory-see round 4d (the lead): spoken "Forget that" removes only what heading 1 holds, and her confirmation never
/// sounds as if everything went when the second heading would have offered rows: one closed line with the count.
/// Every name and place here is made up.
struct ForgetSpokenTests {
    @Test func theLineSaysTheCountOnlyWhenThereIsOne() {
        #expect(ForgetSpoken.line(offered: 0) == ForgetSpoken.forgotten)
        #expect(!ForgetSpoken.line(offered: 0).contains("Memory"))
        let one = ForgetSpoken.line(offered: 1), three = ForgetSpoken.line(offered: 3)
        #expect(one.contains("1 other thing you said may still mention it") && one.contains("Memory on this iPhone"), "\(one)")
        #expect(three.contains("3 other things you said may still mention it") && three.contains("Memory on this iPhone"), "\(three)")
        #expect(!one.contains("all") && !three.contains("everything"))
    }

    @Test func notAForgetOrNothingToTakeGivesNoLine() throws {
        let s = try ForgetThatTests.Said()
        #expect(try s.store.spokenForgetOffered("Forget that.") == nil)  // no thread yet
        try s.tell(FableRound11Tests.interview, day: 0)
        #expect(try s.store.spokenForgetOffered("The weather is grim today.") == nil)
    }

    @Test func nothingElseMaySayItMeansOnlyForgotten() throws {
        let s = try ForgetThatTests.Said()
        try s.tell(FableRound11Tests.interview, day: 0)
        let n = try #require(try s.store.spokenForgetOffered("Forget that."))
        #expect(n == 0)
        #expect(ForgetSpoken.line(offered: n) == ForgetSpoken.forgotten)
    }

    @Test func whatTheSecondHeadingWouldOfferIsCountedAndStays() throws {
        let s = try ForgetThatTests.Said()
        try s.tell(FableRound11Tests.interview, day: 0)
        try s.tell("Friday is the day of my interview, and I am nervous.", day: 1)
        let n = try #require(try s.store.spokenForgetOffered("Forget that."))
        // the thread "Forget that" takes (the latest, as forgetThread picks it) and what its plan offers
        var last = try #require(try s.store.threads().first)
        for t in try s.store.threads() where max(t.saidAt, t.askedAt ?? 0) > max(last.saidAt, last.askedAt ?? 0) { last = t }
        let offered = try #require(try s.store.forgetPlan(key: last.key)).maybe.map(\.id)
        print("spoken forget: offered \(n): \(offered)")
        #expect(n >= 1 && n == offered.count)
        #expect(ForgetSpoken.line(offered: n).contains("\(n) other thing"))
        try s.tell("Forget that.", day: 2)
        // voice never removes on a guess: every row the second heading offered is still there
        let turns = Set(try s.store.read("SELECT turn_id FROM turns").compactMap { $0[0].text.map { "turn:" + $0 } })
        let keys = Set(try s.store.facts().map { "fact:" + $0.key } + s.store.threads().map { "fact:" + $0.key })
        let history = Set(try s.store.read("SELECT id FROM fact_history").compactMap { $0[0].int.map { "history:\($0)" } })
        let left = turns.union(keys).union(history)
        #expect(offered.allSatisfy(left.contains), "gone: \(offered.filter { !left.contains($0) })")
    }

    @Test func theLineIsSaidAtOnceAndHerReplyIsDrainedNotSaid() async throws {
        let drained = DrainFlag()
        let her = AsyncThrowingStream<String, Error> { go in
            go.yield("All gone, I promise.")
            drained.set()
            go.finish()
        }
        var said: [String] = []
        for try await text in ForgetSpoken.instead(ForgetSpoken.line(offered: 2), of: her) { said.append(text) }
        #expect(said == [ForgetSpoken.line(offered: 2)])
        #expect(drained.value)
    }

    final class DrainFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var _value = false
        var value: Bool { lock.withLock { _value } }
        func set() { lock.withLock { _value = true } }
    }
}
