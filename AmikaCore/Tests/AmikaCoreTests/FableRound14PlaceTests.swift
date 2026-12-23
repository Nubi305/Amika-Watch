import Foundation
import Testing
@testable import AmikaCore

/// Round 14 (fable-review-core), read on parity-guard at b330410: a place or employer whose own name holds "and" or
/// "on the" is cut at that word. Before b330410 these were filed whole. memory.py _place gives the same. Made-up
/// sentences, real place and shop names. These fail at b330410.
struct FableRound14PlaceTests {
    @Test("A name that holds 'and' or 'on the' is kept whole", arguments: [
        ("I've moved to Brighton and Hove.", "home", "Brighton and Hove"),
        ("I moved to Stow on the Wold last week.", "home", "Stow on the Wold"),
        ("I live in Trinidad and Tobago.", "home", "Trinidad and Tobago"),
        ("I'm starting at Marks and Spencer next Monday.", "work", "Marks and Spencer"),
        ("I'm starting at Bed Bath and Beyond in two weeks.", "work", "Bed Bath and Beyond")])
    func wholeName(said: String, key: String, name: String) {
        let fact = MemoryRules.factsFrom(said).first { $0.key == key }?.text ?? ""
        #expect(fact.contains(name), "\(fact)")
    }

    /// What b330410 set out to do still holds with the names whole.
    @Test func theTimeAndTheClauseStillEndIt() {
        let fact = MemoryRules.factsFrom("I moved to Leeds last week and the new flat is lovely.").first { $0.key == "home" }?.text
        #expect(fact == "They live in Leeds (they moved there).")
    }
}
