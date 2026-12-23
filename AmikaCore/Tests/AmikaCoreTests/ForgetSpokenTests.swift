import Foundation
import Testing
@testable import AmikaCore

/// memory-see round 4d (the lead): spoken "Forget that" removes only what heading 1 holds, and her confirmation never
/// sounds as if everything went when the second heading would have offered rows: one closed line with the count.
/// Every name and place here is made up.
struct ForgetSpokenTests {
    @Test func theLineSaysTheCountOnlyWhenThereIsOne() {
        func line(_ left: Int) -> String { ForgetSaid(state: .gone, name: "your interview", left: left).line }
        #expect(line(0) == "Okay, I've forgotten what you said about your interview.")
        #expect(line(1).contains("1 other thing you said may still mention it") && line(1).contains("Memory on your iPhone"))
        #expect(line(3).contains("3 other things you said may still mention it"))
        #expect(!line(1).contains("all") && !line(3).contains("everything"))
    }

    @Test func onlyADeleteIsCalledForgotten() {
        for state in [ForgetSaid.State.ask, .none, .kept, .failed] {
            for choice in [false, true] {
                #expect(!ForgetSaid(state: state, name: "your interview", other: "your cat", choice: choice).line.contains("forgotten"))
            }
        }
        #expect(ForgetSaid(state: .gone, name: "your interview").keptLine == ForgetSaid(state: .gone).line)
    }

    @Test func notAForgetGivesNoLine() throws {
        let s = try ForgetThatTests.Said()
        #expect(try s.store.forgetSpoken("Forget that.")?.state == ForgetSaid.State.none)  // nothing told yet
        try s.tell(FableRound11Tests.interview, day: 0)
        #expect(try s.store.forgetSpoken("The weather is grim today.") == nil)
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
            #expect(try s.store.forgetSpoken(text)?.state == .gone, "a strict Forget gets the line: \(text)")
        }
        for text in Self.lookAlikes {
            let s = try ForgetThatTests.Said()
            try s.tell(FableRound11Tests.interview, day: 0)
            #expect(!ForgetSpoken.isStrict(text), "\(text)")
            #expect(try s.store.forgetSpoken(text) == nil, "a look-alike gets her own reply: \(text)")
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

    /// care-after: in the careful time her line names nothing of theirs, and the careful time stays on.
    @Test(arguments: [true, false]) func inTheEpisodeHerForgetLineNamesNothing(byLedger: Bool) async throws {
        let store = try BrainMemoryStoreTests.store()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: SayingModel(), maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        let turn = BrainPhoneTurn(session: session, screen: BrainPhraseScreen())
        let context = BrainTalkContext(time: "18:00")
        if byLedger { turn.inCare = { _ in true } } else { session.memory.flag("hard", pairOnly: false) }
        #expect(session.memory.inCare() == !byLedger)
        var said: [String] = []
        for try await text in turn.snapshots("Forget that.", verdict: nil, context: context,
                                             closing: { ForgetSaid(state: .gone, name: "the interview") }, turnId: "k2") { said.append(text) }
        await turn.settled()
        #expect(said == [ForgetSaid(state: .gone).line] && session.memory.inCare() == !byLedger)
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
        let line = ForgetSaid(state: .gone, name: "the interview").line, plain = ForgetSaid(state: .gone).line
        var said: [String] = []
        var kept: BrainKeptTurn?
        let box = KeptBox()
        for try await text in turn.snapshots("Forget that.", verdict: nil, context: context,
                                             closing: { store.closeForget("Forget that.", turnId: "k2", before: "k1") }, turnId: "k2",
                                             finished: { box.set($0.turn.kept) }) { said.append(text) }
        await turn.settled()
        kept = box.value
        #expect(said == [line], "she says the line and nothing of her reply: \(said)")
        #expect(kept?.reply == plain, "what is kept (her memory, the learn call) names nothing")
        let turns = try store.read("SELECT user_text, reply_text, reply_raw FROM turns").map { $0.compactMap(\.text).joined(separator: " ") }
        #expect(turns.allSatisfy { !$0.contains("Brackwater") && !$0.contains("cannery") && !$0.contains("interview") }, "\(turns)")
        #expect(session.history.allSatisfy { !$0.reply.contains("Brackwater") && !$0.raw.contains("Brackwater") && !$0.text.contains("cannery") })
        if let k2 = session.kept("k2") { #expect(k2.reply == plain) }
        for try await _ in turn.snapshots("How was your day?", verdict: nil, context: context, turnId: "k3") {}
        await turn.settled()
        let prompt = try #require(model.prompts.last)
        let hers = prompt.filter { $0.role == "assistant" }.map(\.content).joined(separator: "\n")
        #expect(!hers.contains("Brackwater") && !prompt.map(\.content).joined().contains("cannery"), "\(hers)")
    }

    /// Says its reply, then holds its end until it is let go: a turn whose words are said and not yet kept.
    final class HeldModel: BrainModel, @unchecked Sendable {
        private let lock = NSLock()
        private var held: AsyncThrowingStream<String, Error>.Continuation?
        private var free = false
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { go in
                go.yield(#"[casual_smile]"Good luck, that sounds like a big day.""#)
                let now = lock.withLock { () -> Bool in
                    if !free { held = go }
                    return free
                }
                if now { go.finish() }
            }
        }
        func release() {
            let go = lock.withLock { () -> AsyncThrowingStream<String, Error>.Continuation? in
                free = true
                defer { held = nil }
                return held
            }
            go?.finish()
        }
    }

    final class Seen: @unchecked Sendable {
        private let lock = NSLock()
        private var _said: ForgetSaid?, _rows: Int?
        var said: ForgetSaid? { lock.withLock { _said } }
        var rows: Int? { lock.withLock { _rows } }
        func set(_ said: ForgetSaid?, rows: Int?) { lock.withLock { (_said, _rows) = (said, rows) } }
    }

    /// "Forget that." asked while the turn before it is still being answered: it waits for that turn's own write, so the
    /// delete finds the words, and they are not kept a moment after she said they are gone.
    @Test func aForgetRightAfterATurnWaitsForThatTurnsWrite() async throws {
        let store = try BrainMemoryStoreTests.store()
        let model = HeldModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        let turn = BrainPhoneTurn(session: session, screen: BrainPhraseScreen())
        let wired = UncheckedBox(turn)
        store.onForgot { wired.value.forget($0) }
        let context = BrainTalkContext(time: "18:00"), seen = Seen()
        func rows() throws -> Int { try store.read("SELECT turn_id FROM turns WHERE turn_id = 'k1'").count }

        let first = turn.snapshots(FableRound11Tests.interview, verdict: nil, context: context, turnId: "k1")
        #expect(try rows() == 0, "the turn before is not kept yet")
        let second = turn.snapshots("Forget that.", verdict: nil, context: context, closing: {
            let before = try? store.read("SELECT turn_id FROM turns WHERE turn_id = 'k1'").count
            let said = store.closeForget("Forget that.", turnId: "k2", before: "k1")
            seen.set(said, rows: before)
            return said
        }, turnId: "k2")
        model.release()
        for try await _ in first {}
        for try await _ in second {}
        await turn.settled()

        #expect(seen.rows == 1, "the delete ran after the turn's write")
        #expect(seen.said?.state == .gone)
        #expect(try rows() == 0, "and nothing was written after it")
        let left = try store.read("SELECT text FROM facts UNION ALL SELECT text FROM threads UNION ALL SELECT user_text FROM turns")
            .compactMap { $0.first?.text }
        #expect(left.allSatisfy { !$0.contains("cannery") && !$0.contains("interview") }, "\(left)")
    }

    final class KeptBox: @unchecked Sendable {
        private let lock = NSLock()
        private var _value: BrainKeptTurn?
        var value: BrainKeptTurn? { lock.withLock { _value } }
        func set(_ v: BrainKeptTurn?) { lock.withLock { _value = v } }
    }
}
