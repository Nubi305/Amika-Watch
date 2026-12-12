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

/// The app's side of 42-3 and 49-4, read from its source (the app does not compile on Linux).
@Suite("The crisis cover's wiring in the app")
struct CrisisCoverWiringTests {
    private static func source(_ path: String) throws -> String {
        try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent(path), encoding: .utf8)
    }

    /// 49-4: Delete All's notice draws its card only in Chat's composer, so it never counts as the card on screen.
    @Test func onlyACardBesideHerLineCountsAsShown() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        let body = try PhoneHandsTurnBeginsWiringTests.body(of: "crisisCardState", in: model)
        #expect(body.contains("reports.isOpen(id)"))
        #expect(body.contains("$0.turnId == id && $0.care?.showsCard == true"))
        #expect(!body.contains("busyNotice"))
    }

    /// 42-3: the hook keeps the listener before it, leaves intents to their own path and decides by the rule.
    @Test func theHookKeepsTheListenerBeforeItAndUsesTheRule() throws {
        let cover = try Self.source("AmikaPhone/Intents/CrisisCardCover.swift")
        #expect(cover.contains("before?(id, source, screened)"))
        #expect(cover.contains("guard screened.flagged, source != .intent, let model else { return }"))
        #expect(cover.contains("CrisisSheetRule.sheet(for: screened, source: source, turnOpen: state.turnOpen,"))
        let app = try Self.source("AmikaPhone/AmikaPhoneApp.swift")
        #expect(app.contains("CrisisCardHook.listen(to: model)"))
        #expect(app.contains(".modifier(CrisisCardPresenter())"))
    }

    /// 43-3 and 49-5: presented from the screen in front, full screen, the keyboard down first; no window of its own.
    @Test func theCardIsPresentedFromTheScreenInFront() throws {
        let cover = try Self.source("AmikaPhone/Intents/CrisisCardCover.swift")
        #expect(cover.contains("while let next = top.presentedViewController, !next.isBeingDismissed { top = next }"))
        #expect(cover.contains("host.modalPresentationStyle = .fullScreen"))
        #expect(cover.contains("#selector(UIResponder.resignFirstResponder)"))
        #expect(!cover.contains("UIWindow(windowScene:"))
    }
}
