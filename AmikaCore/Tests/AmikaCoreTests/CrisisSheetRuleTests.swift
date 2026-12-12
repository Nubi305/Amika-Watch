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
        #expect(cover.contains("card.modalPresentationStyle = .fullScreen"))
        #expect(cover.contains("#selector(UIResponder.resignFirstResponder)"))
        #expect(!cover.contains("UIWindow(windowScene:"))
    }

    /// 51-1: the card is owed until it is seen on screen: shown only once the host is in a window and not coming in,
    /// tried again at the front's transition end or after a short wait that never gives up, and back when anything but
    /// Done took it away.
    @Test func theCardIsOwedUntilItIsSeenOnScreen() throws {
        let cover = try Self.source("AmikaPhone/Intents/CrisisCardCover.swift")
        let confirm = try #require(cover.range(of: "guard !host.isBeingPresented, host.viewIfLoaded?.window != nil else { return retry(after: host) }"))
        let shown = try #require(cover.range(of: "shownId = wanted.id  // confirmed on screen"))
        #expect(confirm.lowerBound < shown.lowerBound)
        #expect(cover.components(separatedBy: "shownId = wanted.id").count == 2)  // nowhere else, not on present
        #expect(cover.contains("front.transitionCoordinator == nil else { return retry(after: front) }"))
        #expect(cover.contains("front.present(card, animated: true) { [weak self] in self?.reconcile() }"))
        #expect(cover.contains("if card.presentingViewController == nil { retry(after: nil) }"))
        #expect(cover.contains("coordinator.animate(alongsideTransition: nil)"))
        #expect(cover.contains("retryDelay = min(retryDelay == .zero ? .milliseconds(20) : retryDelay * 2, .milliseconds(500))"))
        #expect(cover.contains("guard left === host, wanted != nil else { return }"))
        #expect(cover.contains("CrisisCardCover.shared.hostLeft(self)"))
        // Done clears the card first, so a dismissal by Done is never taken for one by something else.
        #expect(cover.contains("CrisisLinkSheet(card: shown.card) { AppNavigator.shared.showCrisis(nil) }"))
        // Compile 49018503882: Done's clear went only through a view under the card, which is not updated there.
        let navigator = try Self.source("AmikaPhone/Services/Notifications.swift")
        #expect(navigator.contains("crisisCard = shown\n        CrisisCardCover.shared.show(shown)"))
        for file in ["AmikaPhone/Intents/CrisisCardCover.swift", "AmikaPhone/Services/Notifications.swift",
                     "AmikaPhone/Intents/PhoneIntentDoor.swift", "AmikaPhone/AmikaPhoneApp.swift"] {
            let text = try Self.source(file)
            #expect(!text.contains("crisisCard = ShownCrisisCard") && !text.contains("crisisCard = nil"), "\(file)")
        }
    }
}
