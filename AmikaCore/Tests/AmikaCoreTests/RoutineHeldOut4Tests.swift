import Foundation
import Testing
@testable import AmikaCore

// routines, review-66's re-check (MUST B): two sets of 60 made-up sentences, half of them no routine. Set 4
// (Fixtures/routines_told_4.json) was committed before the rules changed, scored on the old rules, then the rules were
// changed on it: a tuning set from there on. A parse is right only when all of it matches (ToldScore).

struct FreshSets: Decodable {
    var set_4: [ToldCase]?
    var held_out_5: [ToldCase]?

    static func load(_ n: Int) throws -> [ToldCase] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/routines_told_\(n)", withExtension: "json"))
        let sets = try JSONDecoder().decode(FreshSets.self, from: Data(contentsOf: url))
        return try #require(sets.set_4 ?? sets.held_out_5)
    }
}

@Suite("routines: 60 fresh sentences the rules were changed on")
struct RoutineFresh4Tests {
    @Test func theFourthSetMeetsTheBars() throws {
        let s = ToldScore.score(try FreshSets.load(4), show: true)
        print("routines set 4: precision \(s.precision) (\(s.right)/\(s.parsed)), recall \(s.recall) (\(s.right)/\(s.routines))")
        #expect(s.precision >= 0.9)
        #expect(s.recall >= 0.8)
    }
}

/// Set 5: 60 more, half no routine, written by a writer who had not seen the rules and scored once, after the rules were
/// final. The first score is in the notes; a miss is left as it is.
@Suite("routines: 60 fresh sentences written blind")
struct RoutineBlind5Tests {
    @Test func theFifthSetMeetsTheBars() throws {
        let s = ToldScore.score(try FreshSets.load(5), show: true)
        print("routines set 5: precision \(s.precision) (\(s.right)/\(s.parsed)), recall \(s.recall) (\(s.right)/\(s.routines))")
        #expect(s.precision >= 0.9)
        #expect(s.recall >= 0.8)
    }
}
