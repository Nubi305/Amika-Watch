import Foundation
import Testing
@testable import AmikaCore

/// memory-see round 4d (the lead): spoken "Forget that" removes only what heading 1 holds, and her confirmation never
/// sounds as if everything went when the second heading would have offered rows: one closed line with the count.
/// Every name and place here is made up.
struct ForgetSpokenTests {
    @Test("D-473: her line says what went by count, and the lines that seem to say the same that stayed, and where to choose")
    func theLineCountsWhatWentAndWhatStayed() {
        #expect(ForgetSpoken.line(SpokenForgetCount(went: 1, stayed: 0, others: 0)) == ForgetSpoken.forgotten)
        let went = ForgetSpoken.line(SpokenForgetCount(went: 3, stayed: 0, others: 0))
        #expect(went.contains("3 things in all") && !went.contains("Memory"), "\(went)")
        let stayed = ForgetSpoken.line(SpokenForgetCount(went: 2, stayed: 2, others: 4))
        #expect(stayed.contains("2 things in all") && stayed.contains("2 lines that seem to say the same thing stayed")
                && stayed.contains("Memory on your iPhone") && stayed.contains("Forget"), "\(stayed)")
        let one = ForgetSpoken.line(SpokenForgetCount(went: 1, stayed: 1, others: 0))
        #expect(one.contains("1 line that seems to say the same thing stayed"), "\(one)")
        let others = ForgetSpoken.line(SpokenForgetCount(went: 1, stayed: 0, others: 2))
        #expect(others.contains("2 other things you said may still mention it"), "\(others)")
    }

    @Test func theLineSaysTheCountOnlyWhenThereIsOne() {
        #expect(ForgetSpoken.line(offered: 0) == ForgetSpoken.forgotten)
        #expect(!ForgetSpoken.line(offered: 0).contains("Memory"))
        let one = ForgetSpoken.line(offered: 1), three = ForgetSpoken.line(offered: 3)
        #expect(one.contains("1 other thing you said may still mention it") && one.contains("Memory on your iPhone"), "\(one)")
        #expect(three.contains("3 other things you said may still mention it") && three.contains("Memory on your iPhone"), "\(three)")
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

    static let strict = ["Forget that.", "Forget it.", "Forget about it.", "Oh, forget that.", "Actually, forget what I said.",
                         "Amika, forget that.", "Please forget it.", "Wait, forget I said that.", "Okay, forget what I told you.",
                         "Forget about that, please."]
    static let lookAlikes = ["Friday cannot come soon enough.", "I can't wait for Friday, honestly.",
                             "I can't make it sound better than it is, forget it.", "I'm not going to forget that in a hurry.",
                             "I told him to forget about it.", "Don't forget that I'm out on Friday.",
                             "She said I should just forget it and move on.", "I can't forget what I said to her.",
                             "Never going to the cannery again, forget about it, it was awful.", "Forget that, the cannery was grim but I loved it."]

    @Test func onlyAWholeStrictForgetGetsTheLine() throws {
        for text in Self.strict {
            let s = try ForgetThatTests.Said()
            try s.tell(FableRound11Tests.interview, day: 0)
            #expect(ForgetSpoken.isStrict(text), "\(text)")
            #expect(try s.store.spokenForgetOffered(text) != nil, "a strict Forget gets the line: \(text)")
        }
        for text in Self.lookAlikes {
            let s = try ForgetThatTests.Said()
            try s.tell(FableRound11Tests.interview, day: 0)
            #expect(!ForgetSpoken.isStrict(text), "\(text)")
            #expect(try s.store.spokenForgetOffered(text) == nil, "a look-alike gets her own reply: \(text)")
        }
    }

    /// A model that answers a Forget by naming another made-up thing, and anything else plainly, and finishes.
    final class SayingModel: BrainModel, @unchecked Sendable {
        private let lock = NSLock()
        private var _prompts: [[BrainMessage]] = []
        var prompts: [[BrainMessage]] { lock.withLock { _prompts } }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            lock.withLock { _prompts.append(messages) }
            let forget = messages.last?.content.contains("Forget that") == true
            return AsyncThrowingStream { go in
                go.yield(forget ? #"[casual_smile]"Sure, and the ferry to Brackwater stays our secret.""#
                                : #"[casual_smile]"Good luck, that sounds like a big day.""#)
                go.finish()
            }
        }
    }

    @Test func whatIsKeptIsTheLineSheSaidNotTheReplySheDidNot() async throws {
        let store = try BrainMemoryStoreTests.store()
        let model = SayingModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        let turn = BrainPhoneTurn(session: session, screen: BrainPhraseScreen())
        let wired = UncheckedBox(turn)
        store.onForgot { wired.value.forget($0) }  // as the app wires it (PhoneForget.listen)
        let context = BrainTalkContext(time: "18:00")
        for try await _ in turn.snapshots(FableRound11Tests.interview, verdict: nil, context: context, turnId: "k1") {}
        await turn.settled()
        let n = try #require(try store.spokenForgetOffered("Forget that."))
        let line = ForgetSpoken.line(offered: n)
        var said: [String] = []
        var kept: BrainKeptTurn?
        let box = KeptBox()
        for try await text in turn.snapshots("Forget that.", verdict: nil, context: context, closed: line, turnId: "k2",
                                             finished: { box.set($0.turn.kept) }) { said.append(text) }
        await turn.settled()
        kept = box.value
        #expect(said == [line], "she says the line and nothing of her reply: \(said)")
        #expect(kept?.reply == line, "what goes on (Chat, the Watch, the outbox, the learn call) holds the line")
        let turns = try store.read("SELECT user_text, reply_text, reply_raw FROM turns").map { $0.compactMap(\.text).joined(separator: " ") }
        #expect(turns.allSatisfy { !$0.contains("Brackwater") && !$0.contains("cannery") }, "\(turns)")
        #expect(session.history.allSatisfy { !$0.reply.contains("Brackwater") && !$0.raw.contains("Brackwater") && !$0.text.contains("cannery") })
        if let k2 = session.kept("k2") { #expect(k2.reply == line) }
        for try await _ in turn.snapshots("How was your day?", verdict: nil, context: context, turnId: "k3") {}
        await turn.settled()
        let prompt = try #require(model.prompts.last)
        let hers = prompt.filter { $0.role == "assistant" }.map(\.content).joined(separator: "\n")
        #expect(!hers.contains("Brackwater") && !prompt.map(\.content).joined().contains("cannery"), "\(hers)")
    }

    final class KeptBox: @unchecked Sendable {
        private let lock = NSLock()
        private var _value: BrainKeptTurn?
        var value: BrainKeptTurn? { lock.withLock { _value } }
        func set(_ v: BrainKeptTurn?) { lock.withLock { _value = v } }
    }
}
