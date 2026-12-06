import Foundation
import Testing
@testable import AmikaCore

// Fable-review-app round 5, the fixes in the app (AmikaPhone is compiled by the macOS CI, not here): what the source
// says, and what AmikaCore does with it. Made-up words only.
@Suite("App review round 5: fixes")
struct AppReviewRound5FixTests {
    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("Her own path waits for the turn's verdict at most TurnVerdicts.replyWait, then the phrase backstop")
    func verdictIsBounded() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("let verdict = held(await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait))"))
        #expect(!model.contains("let verdict = await turnVerdict(id, heard)"))
    }

    @Test("Every turn starts from no words heard; only a turn spoken here records what played, none included")
    func startedWordsPerTurn() throws {
        let relay = try Self.source("AmikaPhone/Services/StreamingRelay.swift")
        #expect(relay.contains("voice.newTurn()"))
        #expect(relay.contains("speakingHere = speakHere"))
        #expect(relay.contains("if !stopped, let current, speakingHere { heardAtStop = (current.id, voice.startedWords) }"))
    }

    @Test("A Stop while her model still writes: the app reads her turn once it has ended, then cuts by what played")
    func waitsForHerTurn() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let settle = try #require(model.range(of: "let herTurn = herMind.turn { await herTurn.settled() }"))
        let read = try #require(model.range(of: "if let spoken = heardAtStop, herEnding.kept != nil"))  // read as run returns (app round 6)
        #expect(settle.lowerBound < read.lowerBound)
    }

    @Test("A Stop before her first sentence played (0 words): an unflagged turn keeps no reply, a flagged one an empty reply")
    func nothingPlayedNothingHeard() async throws {
        let (turn, _) = try HerTurnWatchCutRound10Tests.turn()
        _ = try await HerTurnWatchCutRound10Tests.finish(turn, "How was the market?", id: "z1")
        #expect(await turn.heardKept("z1", words: 0) == nil)
        let (flaggedTurn, _) = try HerTurnWatchCutRound10Tests.turn()
        _ = try await HerTurnWatchCutRound10Tests.finish(flaggedTurn, "How was the market?", id: "z2",
                                                         verdict: CareNotice(categories: [.selfHarm], sources: ["phrase"]))
        let kept = await flaggedTurn.heardKept("z2", words: 0)
        #expect(kept?.reply == "")
        #expect(kept?.text == "How was the market?")
    }
}
