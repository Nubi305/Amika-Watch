import Foundation
import Testing
@testable import AmikaCore

// crisis-reach (d), D-469 H7: the Mac brain holds a turn's learning until the next turn's crisis verdict
// (amika-brain/amika_brain/learn_hold.py); the iPhone learns at once and takes the turn before back on a flag
// (BrainLearner.turnEnded). Fed the same turns and verdicts, the two memories must hold the same facts.
// Fixtures/learn_hold/parity.json is written by amika-brain/tools/learn_hold_parity.py from the Mac brain (its own
// test checks the file is current). Facts are compared by key and text: the time a fact is learned differs by design.
// Every line is made up.

@Suite("crisis-reach (d): the iPhone's take-back and the Mac brain's hold leave the same facts")
struct LearnHoldParityTests {
    struct Turn: Decodable { let id: String; let text: String; let at: Double; let flagged: Bool; let reply: String? }
    struct Scenario: Decodable { let name: String; let turns: [Turn]; let facts: [[String]] }
    struct Cases: Decodable { let pair_window_s: Double; let start: Double; let scenarios: [Scenario] }

    static func cases() throws -> Cases {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/learn_hold/parity", withExtension: "json"))
        return try JSONDecoder().decode(Cases.self, from: Data(contentsOf: url))
    }

    /// The Bridge's card as the app decodes it: a turn the phrases flagged, which starts an episode (CareNotice.startsEpisode),
    /// as `flagged` does in the Mac's own run of these turns.
    static func card() throws -> CareNotice {
        try JSONDecoder().decode(CareNotice.self, from: Data(#"{"kind":"crisis","categories":["self_harm"],"sources":["user","phrase"],"version":1}"#.utf8))
    }

    @Test("The pair window is the Mac brain's")
    func theWindowIsTheSame() throws {
        #expect(try Self.cases().pair_window_s == CrisisScreen.pairWindow)
    }

    /// `learnsAtKeep` false is the app (her keep leaves the rules to the learner, once the verdict is in); true is a
    /// keep that learns at once, the Bridge's card then finding what the keep wrote. Both must end as the Mac does.
    @Test("Each scenario leaves the Mac brain's facts", arguments: [false, true])
    func eachScenario(learnsAtKeep: Bool) async throws {
        let cases = try Self.cases()
        #expect(cases.scenarios.count >= 10)
        let card = try Self.card()
        for scenario in cases.scenarios {
            let clock = FableRound11Tests.Clock(cases.start)
            let store = try FableRound11Tests.store(clock)
            let learner = BrainLearner(mind: BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, store: store,
                                       idle: .seconds(3600), now: { Date(timeIntervalSince1970: clock.now) },
                                       zone: BrainLearnTests.zone, learnsHisWords: !learnsAtKeep)
            let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: learnsAtKeep)
            for turn in scenario.turns {
                clock.set(cases.start + turn.at)
                let kept = BrainKeptTurn(turnId: turn.id, text: turn.text, reply: turn.reply ?? "Okay.", raw: turn.reply ?? "Okay.")
                _ = memory.keep(kept)
                await learner.turnEnded(kept, verdict: turn.flagged ? card : nil)
            }
            let facts = try store.facts().map { [$0.key, $0.text] }.sorted { $0.lexicographicallyPrecedes($1) }
            #expect(facts == scenario.facts, "\(scenario.name) (learnsAtKeep \(learnsAtKeep)): iPhone \(facts), Mac \(scenario.facts)")
            await learner.wipe()
        }
    }
}
