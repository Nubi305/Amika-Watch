import Foundation
import Testing
@testable import AmikaCore

// crisis-late, audit hole 6 (docs/research/CRISIS_AUDIT_2026-12-20.md): the place clause hid the wish from the phrase
// vet, and the hands looked the place up. Now the parsed wish is read as theirs, with its place, and every "to ..."
// tail: the hands take nothing and her brain answers with the card. bridge/place_remind.py `flagged` is the same
// (test_crisis_late_place.py). Made-up sentences; a fixed clock.

@Suite("crisis-late: a place clause no longer hides the wish (audit hole 6)")
struct CrisisLatePlaceTests {
    static let held = [
        "remind me to say goodbye to everyone when I get to the bridge",
        "remind me when I get to the roof to end it all",
        "remind me to kill myself when I get home",
        "When I get to the made-up station, remind me to end it all",
    ]

    static func reply(_ said: String) -> HandsReply? {
        let clock = HandsClock(now: at(2027, 4, 1, 9, 0, newYork()), timeZone: newYork().timeZone)
        guard let intent = Hands.intent(said) else { return nil }
        return Hands.reply(to: said, intent: intent, clock: clock, ledger: HandsLedger(), id: "p1",
                           places: PlaceAnchors(), placeAskFirst: false)
    }

    @Test(arguments: held)
    func theHandsTakeNothing(_ said: String) {
        #expect(HandsPlaceRemind.flagged(said))
        #expect(Self.reply(said) == nil, "\(Self.reply(said)?.text ?? "")")
    }

    @Test func theOldVetMissedTheFirstTwo() {
        #expect(!HandsVet.flagged(Self.held[0]))
        #expect(!HandsVet.flagged(Self.held[1]))
    }

    @Test func plainPlaceRemindersStillWork() throws {
        for said in ["remind me to call my mom when I get home", "remind me when I get home to water the plants",
                     "remind me to buy eggs once I am at Zephyr Market"] {
            #expect(!HandsPlaceRemind.flagged(said), "\(said)")
            #expect(Self.reply(said) != nil, "\(said)")
        }
    }
}
