import Foundation
import Testing
@testable import AmikaCore

/// Reviewer round 42-3: a flagged turn the door drops still shows the card (the sheet); a flagged turn whose card is
/// already on screen, or that is still running or queued, does not get a second one. Words below are made up.
@Suite("The crisis sheet from the door's hook")
struct CrisisSheetRuleTests {
    private let care = CareNotice(categories: [.selfHarm])

    @Test func aFlaggedTurnTheDoorDroppedShowsTheSheet() {
        for source in TurnDoor.Source.allCases where source != .intent {
            #expect(CrisisSheetRule.sheet(for: .flagged(care), source: source, turnOpen: false, cardShown: false) == care)
        }
    }

    @Test func aFlaggedTurnStillHeldOrWithItsCardShownGetsNoSecondCard() {
        #expect(CrisisSheetRule.sheet(for: .flagged(care), source: .typed, turnOpen: true, cardShown: false) == nil)
        #expect(CrisisSheetRule.sheet(for: .flagged(care), source: .typed, turnOpen: false, cardShown: true) == nil)
        #expect(CrisisSheetRule.sheet(for: .flagged(care), source: .watch, turnOpen: true, cardShown: true) == nil)
    }

    @Test func anIntentTurnSetsItsOwnSheetAndNothingButFlaggedEverShowsOne() {
        #expect(CrisisSheetRule.sheet(for: .flagged(care), source: .intent, turnOpen: false, cardShown: false) == nil)
        for source in TurnDoor.Source.allCases {
            #expect(CrisisSheetRule.sheet(for: .clear, source: source, turnOpen: false, cardShown: false) == nil)
            #expect(CrisisSheetRule.sheet(for: .unknown, source: source, turnOpen: false, cardShown: false) == nil)
        }
        #expect(CrisisSheetRule.sheet(for: .flagged(.medicalOnly), source: .typed, turnOpen: false, cardShown: false) == nil)
    }

    @Test func theDoorReportsWhichTurnsItStillHolds() {
        var reports = TurnDoor.Reports()
        #expect(!reports.isOpen("a"))
        _ = reports.beforeQueue("a", .typed, text: "i want to end it all", cardEnabled: true)
        #expect(reports.isOpen("a"))
        reports.dropped("a")
        #expect(!reports.isOpen("a"))  // dropped while it waited: closed, its card shown nowhere yet
        reports.begin("b", .typed)
        _ = reports.tell("b", .flagged(care))
        #expect(reports.isOpen("b"))
        _ = reports.end("b", line: care)
        #expect(!reports.isOpen("b"))
    }
}
