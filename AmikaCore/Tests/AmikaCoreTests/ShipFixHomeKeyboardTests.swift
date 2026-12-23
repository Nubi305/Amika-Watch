import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/ship-fix.md 8: with the keyboard up Home's message field stays just above it, her newest line is in
/// view after every send, and her face stays visible (she is drawn smaller in the room above the keyboard).
@Suite("ship-fix 8: Home with the keyboard up keeps her face, her newest line and the message field in view")
struct ShipFixHomeKeyboardTests {
    /// Her page's room between the greeting and the message bar with a keyboard up, on iPhones from the SE to the
    /// Pro Max (points; made-up but in the range a 216 to 346 pt keyboard leaves).
    static let rooms: [(width: Double, height: Double)] = [(320, 150), (375, 180), (390, 260), (402, 300), (440, 340), (440, 420)]

    @Test("In the room a keyboard leaves she is whole and inside it, with room left for her words")
    func sheFitsAboveTheKeyboard() {
        let aspect = 0.42  // about her three-quarter figure's width over its height
        for room in Self.rooms {
            let plan = PhoneHomeLayout.fullBodyPlan(width: room.width, height: room.height, aspect: aspect)
            #expect(plan.figureHeight > 0 && plan.figureHeight <= room.height, "\(room)")
            #expect(plan.figureWidth <= room.width, "\(room)")
            if plan.beside {
                #expect(plan.besideWidth >= PhoneHomeLayout.besideMinWidth, "\(room)")
            } else {
                #expect(plan.aboveHeight > 0 && plan.aboveHeight + plan.figureHeight <= room.height, "\(room)")
            }
            // Never so small that her face is a speck: at least a third of the room's height.
            #expect(plan.figureHeight >= room.height / 3, "\(room)")
        }
    }

    @Test("Home: her page is the visible height with the keyboard up too, and the page rests on the message field")
    func glue() throws {
        let home = try AppReviewRound5FixTests.source("AmikaPhone/Views/PhoneViews.swift")
        #expect(home.contains("bodyHeight: visible)"))
        #expect(!home.contains("restHeight"), "she no longer keeps her resting height under the keyboard")
        #expect(home.contains(".onChange(of: keyboardUp) { _, up in if up, HomeCare.key(model) == nil { HomeCare.rest(proxy) } }"))
        #expect(home.contains("if model.chat.last?.fromAmika == false, HomeCare.key(model) == nil { HomeCare.rest(proxy) }"))
        #expect(home.contains(".onChange(of: scenePhase) { _, phase in if phase == .background { KeyboardAway.now() } }"))
        // In care the page follows the card instead (ship-fix 3), and a flagged turn puts the keyboard away.
        #expect(home.contains("if let key = now.key { HomeCare.show(proxy, key: key) }"))
        let stage = try AppReviewRound5FixTests.source("AmikaPhone/Views/HomeStageViews.swift")
        #expect(stage.contains(".accessibilityIdentifier(\"homeMessageBar\")\n            .id(HomeCare.barID)"))
        #expect(stage.contains("proxy.scrollTo(barID, anchor: .bottom)"))
        #expect(stage.contains(".frame(width: width, height: max(bodyHeight, minHeight), alignment: .top)"))
    }
}
