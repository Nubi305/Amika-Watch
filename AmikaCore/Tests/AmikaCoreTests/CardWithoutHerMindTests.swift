import Foundation
import Testing
@testable import AmikaCore

/// The lead's point 3 at the merge of batch67: the crash-storm bar on f5eca981d gave no card in 2 of 5 crisis turns, and
/// after her first word in the other 3. The card must not wait for her mind at all. Here her mind never answers: her real
/// turn (BrainPhoneTurn, BrainSession, the bound), through PhoneBrainTurn.run and StreamRelay, in the app's order.
@Suite("The crisis card does not need her mind to answer")
struct CardWithoutHerMindTests {
    /// Asked, and silent for good. It ends only when its turn is cancelled.
    final class Silent: BrainModel, @unchecked Sendable {
        let asked = Locked(false)
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            asked.set(true)
            return AsyncThrowingStream { _ in }
        }
    }

    typealias Turn = (silent: Silent, timeUp: Locked<Bool>, result: Locked<BrainPhoneTurnResult?>, events: Locked<[StreamEvent]>,
                      ended: Locked<Bool>, producer: Task<PhoneBrainTurn.Ending, Never>)

    /// Her turn, on a mind that never answers. The bound's clock stands still until the test says time is up, then runs.
    func turn(_ words: String, _ verdict: CareNotice?) throws -> Turn {
        let silent = Silent(), timeUp = Locked(false), clock = Locked(0.0)
        let bounded = BoundedBrainModel(silent, bound: MindBound(firstToken: 10, quiet: 10), now: { clock.get() },
                                        pause: { by in
            if timeUp.get() { clock.update { $0 += by } }
            try? await Task.sleep(nanoseconds: 5_000_000)
        })
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                                   model: bounded, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 20) }
        let turn = BrainPhoneTurn(session: session, screen: BrainPhraseScreen())
        let result = Locked<BrainPhoneTurnResult?>(nil), events = Locked<[StreamEvent]>([]), ended = Locked(false)
        let snapshots = turn.snapshots(words, verdict: verdict, context: BrainTalkContext(time: "20:00"), turnId: "t",
                                       finished: { result.set($0) })
        let producer = Task {
            let ending = await PhoneBrainTurn.run(
                snapshots: snapshots, voice: { _ in nil },
                care: { PhoneCare.onReply(screen: nil, verdict: verdict, userText: words, cardEnabled: true) },
                emit: { event in events.update { $0.append(event) } })
            ended.set(true)
            return ending
        }
        return (silent, timeUp, result, events, ended, producer)
    }

    /// care-after: on a flagged turn her mind is not even asked, so the turn ends though the bound's clock never moves.
    @Test func theCardIsUpFromThePhrasesAloneAndHerMindIsNeverAsked() async throws {
        let id = "t", words = TurnCardsTests.words
        let theirs = TurnCardsTests.Line(id: UUID(), text: words, turn: id)
        var cards = TurnCards()
        func shown(_ lines: [TurnCardsTests.Line]) -> [String] { TurnCardsTests.cardIds(TurnCardsTests.rows(lines, cards)) }

        // Send (PhoneModel.readNow): the phrases alone. Nothing of hers exists yet.
        let phrase = try #require(CrisisBackstop.care(forUserText: words, cardEnabled: true))
        cards.raise(id, phrase, at: TurnCardsTests.t0)
        #expect(shown([theirs]) == ["card-t"])
        var relay = StreamRelay(id: id, sessionId: "s")
        relay.userText = words
        relay.screened = phrase
        let before = relay.takeCard()
        #expect(before?.showsCard == true, "StreamingRelay.run hands the card over before it reads one event")

        let turn = try turn(words, phrase)
        for _ in 0..<60_000 where !turn.ended.get() && !turn.silent.asked.get() { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(!turn.silent.asked.get(), "her mind has no part in a care turn")
        turn.timeUp.set(true)  // a turn that did wait for her mind ends here, and fails above
        #expect(await turn.producer.value != .failed(sentAnything: false))
        let said = try #require(turn.result.get()).turn.events
        #expect(!MindCut.wasCut(said) && !turn.events.get().isEmpty, "the fixed care words were said")
        #expect(shown([theirs]) == ["card-t"], "and the card is up")

        // Its line: the app's fixed one with the card (StreamRelay.chatLine; PhoneModel.landCard when there is none).
        _ = relay.streamBroke(now: 2)
        let line = try #require(relay.chatLine)
        #expect(line.care?.showsCard == true && !line.text.isEmpty)
        let hers = TurnCardsTests.Line(id: UUID(), text: line.text, turn: id, care: line.care)
        #expect(shown([theirs, hers]) == ["card-t"])
        cards.remove(id)
        #expect(shown([theirs, hers]) == ["card-t"], "the same one card, landed")
    }

    /// The model's flag comes after her mind was asked, and her mind never answers: the card stays when the turn times out.
    @Test func aLateFlagsCardStaysWhenHerMindNeverAnswers() async throws {
        let id = "t", words = TurnCardsTests.everyday
        let theirs = TurnCardsTests.Line(id: UUID(), text: words, turn: id)
        var cards = TurnCards()
        func shown(_ lines: [TurnCardsTests.Line]) -> [String] { TurnCardsTests.cardIds(TurnCardsTests.rows(lines, cards)) }

        let turn = try turn(words, nil)
        for _ in 0..<60_000 where !turn.silent.asked.get() && !turn.ended.get() { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(turn.silent.asked.get())
        #expect(!turn.ended.get() && turn.events.get().isEmpty, "her mind has said nothing")
        #expect(shown([theirs]) == [])

        var late = try #require(CrisisBackstop.care(forUserText: TurnCardsTests.words, cardEnabled: true))
        late.sources = ["model"]
        cards.raise(id, late, at: TurnCardsTests.t0)
        var relay = StreamRelay(id: id, sessionId: "s")
        relay.userText = words
        relay.screened = late
        #expect(shown([theirs]) == ["card-t"], "the card is up while her mind is silent")

        // The turn times out.
        turn.timeUp.set(true)
        #expect(await turn.producer.value == .failed(sentAnything: false) && turn.events.get().isEmpty, "not one word of hers")
        #expect(MindCut.wasCut(try #require(turn.result.get()).turn.events))
        _ = relay.streamBroke(now: 2)
        #expect(shown([theirs]) == ["card-t"], "a turn that timed out takes no card away")
        let line = try #require(relay.chatLine)
        #expect(line.care?.showsCard == true && !line.text.isEmpty)
        let hers = TurnCardsTests.Line(id: UUID(), text: line.text, turn: id, care: line.care)
        cards.remove(id)
        #expect(shown([theirs, hers]) == ["card-t"], "the same one card, landed")
    }

    /// The app cannot be compiled here. Every way in reads their words by the phrases before its first `await`, and that
    /// reading asks no mind and waits for nothing.
    @Test(arguments: ["phoneTurn", "answerText"])
    func nothingIsWaitedForBeforeTheCard(entry: String) throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        let body = try DayContextWipeTests.body(of: entry, in: model).map { String($0.components(separatedBy: "//")[0]) }
        let read = try #require(body.firstIndex { $0.contains("readNow(id, text)") }, "\(entry) never reads their words")
        #expect(!body[..<read].contains { $0.contains("await ") }, "\(entry) waits before the card")
        for step in ["readNow", "raise"] {
            let lines = try DayContextWipeTests.body(of: step, in: model).map { $0.components(separatedBy: "//")[0] }
            #expect(!lines.contains { $0.contains("await ") || $0.contains("Task {") || $0.contains("async") }, "\(step) waits")
        }
    }
}
