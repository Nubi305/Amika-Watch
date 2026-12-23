import Foundation
import Testing
@testable import AmikaCore

// First-run step 8 (docs/briefs/first-run.md), from the Fable first-day QA: the app's wiring, read from its source on
// Linux. The behaviour is proven on the macOS runner by FirstDayChatUITests; these keep the wiring from going away.
@Suite("First-run step 8: the crisis card, Chat's scroll and keyboard, and a pull to refresh with no Mac")
struct FirstDayChatSourceTests {
    private let chat = EasySetupSourceTests.source("AmikaPhone/Views/PhoneViews.swift")
    private let composer = EasySetupSourceTests.source("AmikaPhone/Views/ChatStatusBar.swift")
    private let wiring = EasySetupSourceTests.source("AmikaPhone/Models/PhoneWiring.swift")

    @Test func aFlaggedTurnPutsTheKeyboardAwayAndScrollsToTheCard() {
        #expect(chat.contains("KeyboardAway.now()"))
        #expect(chat.contains(".id(ChatScroll.cardID(key))"))
        #expect(chat.contains("newest.showCard(proxy, card: TurnCards.key(turn: line.turnId ?? line.id.description), reduceMotion: reduceMotion)"))
        #expect(chat.contains("settle(proxy, to: ChatScroll.cardID(card), anchor: .top, then: ChatScroll.numbersID(card),"))
        #expect(chat.contains("anchor: ChatScroll.numbersAnchor, reduceMotion: reduceMotion)"))
        #expect(chat.contains("firstRowID: ChatScroll.numbersID(key)"))
        // care-after M5: a card that comes before her line is brought into view the same way, by the same key
        #expect(chat.contains("if let key { newest.showCard(proxy, card: key, reduceMotion: reduceMotion) }"))
    }

    @Test func chatFollowsUnlessScrolledUpAndTheKeyboardCanGo() {
        #expect(chat.contains("} else if newest.newLine(fromThem: !line.fromAmika) {"))
        #expect(chat.contains(".scrollDismissesKeyboard(.immediately)"))
        #expect(composer.contains("UIResponder.keyboardWillShowNotification"))
        #expect(composer.contains("\"chatKeyboardDone\""))
        // Return on the empty field puts the keyboard away (the QA's test02), in Chat and on Home.
        #expect(composer.contains("if KeyboardReturn.putsAway(text) { streaming.input = \"\"; KeyboardAway.now() }"))
        #expect(EasySetupSourceTests.source("AmikaPhone/Views/HomeStageViews.swift")
            .contains("if KeyboardReturn.putsAway(text) { streaming.input = \"\"; KeyboardAway.now() }"))
    }

    @Test func aPullToRefreshWithNoMacAsksNothingAndSaysNothing() {
        #expect(wiring.contains("guard model.macPaired else { chatProblem = nil; return }"))
        // The guard comes before the Bridge is asked.
        let guardAt = wiring.range(of: "guard model.macPaired else")?.lowerBound
        let askAt = wiring.range(of: "model.client().chatHistory")?.lowerBound
        #expect(guardAt != nil && askAt != nil && guardAt! < askAt!)
    }
}
