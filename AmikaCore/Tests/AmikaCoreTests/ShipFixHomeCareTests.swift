import Foundation
import Testing
@testable import AmikaCore

// ship-fix 3 (docs/briefs/ship-fix.md): her fixed care line is never cut before the number, on Home or on the Watch.
// The layout rules run here; the views (compiled by the macOS CI) are pinned by source, and
// AmikaPhoneUITests/HomeCareLineUITests looks at Home at every Dynamic Type size.
@Suite("ship-fix 3: the care line and the card's numbers are never cut")
struct ShipFixHomeCareTests {
    private static func source(_ path: String) throws -> String { try AppReviewRound5FixTests.source(path) }

    @Test("With the card on Home her words get all the room above her, at every size; without it the plan is as it was")
    func carePlanGivesHerWordsAllTheRoom() {
        for (w, h) in [(375.0, 667.0), (375, 812), (393, 852), (402, 874), (420, 912), (440, 956), (956, 440)] {
            for aspect in [0.2, 0.36, 0.4, 0.5, 0.75] {
                for space in [0.3, 0.5, 0.75] {
                    let height = h * space
                    let care = PhoneHomeLayout.fullBodyPlan(width: w, height: height, aspect: aspect, care: true)
                    #expect(!care.beside && care.besideWidth == 0)  // never the narrow column beside her
                    #expect(care.aboveHeight == height)             // never the 0.3 band the line was cut in
                    #expect(care.figureHeight >= 1 && care.figureWidth >= 0)
                    let plain = PhoneHomeLayout.fullBodyPlan(width: w, height: height, aspect: aspect)
                    #expect(plain == PhoneHomeLayout.fullBodyPlan(width: w, height: height, aspect: aspect, care: false))
                    if !plain.beside { #expect(plain.aboveHeight <= height * PhoneHomeLayout.aboveShare) }
                }
            }
        }
    }

    @Test("The fixed care line ends with the number: a band or a line limit that ends it earlier hides the number")
    func theLineEndsWithTheNumber() {
        // what she says on a flagged turn with no words of a mind's to keep (the line screens run 51317083583 showed cut)
        let said = CareReply.said("", his: "A made-up line.", check: .init(flagged: true, emergency: "911"))
        #expect(said.hasSuffix("If you're in danger now, call 911."))
    }

    @Test("The Watch's Home shows her whole last line while the card is beside it, two lines (four at large text) otherwise")
    func watchHomeShowsTheWholeCareLine() {
        #expect(WatchHomeLayout.lastTextLimit(care: true, accessibilityText: false) == nil)
        #expect(WatchHomeLayout.lastTextLimit(care: true, accessibilityText: true) == nil)
        #expect(WatchHomeLayout.lastTextLimit(care: false, accessibilityText: false) == WatchHomeLayout.lastTextLines)
        #expect(WatchHomeLayout.lastTextLimit(care: false, accessibilityText: true) == WatchHomeLayout.lastTextLines * 2)
    }

    @Test("Home: the plan is asked with the card's state, the words rest on their end in care, and the page follows the card")
    func homeWiring() throws {
        let stage = try Self.source("AmikaPhone/Views/HomeStageViews.swift")
        #expect(stage.contains("aspect: aspect, care: careShown)"))
        #expect(stage.contains(".defaultScrollAnchor(careShown ? .bottom : nil)"))
        #expect(stage.contains("private var careShown: Bool { HomeCare.key(model) != nil }"))
        #expect(stage.contains("proxy.scrollTo(Optional(key), anchor: .bottom)"))
        // the id the page scrolls to is the one the card is drawn under
        #expect(stage.contains("CrisisCardView(card: card, announceKey: key, firstRowID: key.map(HomeCare.numbersID)).id(key)"))
        // Compile 51471884521 (AccessibilityL): a card taller than the screen rested on its end, its first number
        // above the top. After the card, the page is brought to the first number, only as far as it must.
        let bottom = try #require(stage.range(of: "proxy.scrollTo(Optional(key), anchor: .bottom)"))
        let number = try #require(stage.range(of: "proxy.scrollTo(Optional(numbersID(key)))"))
        #expect(bottom.lowerBound < number.lowerBound)
        let card = try Self.source("Shared/CrisisCardView.swift")
        #expect(card.contains(".id(row.id == rows.first?.id ? firstRowID : nil)"))
        let home = try Self.source("AmikaPhone/Views/PhoneViews.swift")
        let reader = try #require(home.range(of: "ScrollViewReader { proxy in  // ship-fix 3"))
        let follow = try #require(home.range(of: ".onChange(of: HomeCareFollow(key: HomeCare.key(model), lines: model.chat.count), initial: true) { _, now in"))
        let show = try #require(home.range(of: "if let key = now.key { HomeCare.show(proxy, key: key) }"))
        #expect(reader.lowerBound < follow.lowerBound && follow.lowerBound < show.lowerBound)
        // and again when Home comes back on screen with the card up
        #expect(home.contains(".onAppear { if let key = HomeCare.key(model) { HomeCare.show(proxy, key: key) } }"))
    }

    @Test("Home's and the Watch's views of her line carry no line limit of their own in care")
    func noLimitOnHerLine() throws {
        let stage = try Self.source("AmikaPhone/Views/HomeStageViews.swift")
        let words = try #require(stage.range(of: "private struct HomeWords: View {"))
        let composer = try #require(stage.range(of: "private struct HomeComposer: View {"))
        #expect(!stage[words.lowerBound..<composer.lowerBound].contains(".lineLimit("))  // only the composer's field has one
        let watch = try Self.source("AmikaWatch/Views/WatchViews.swift")
        #expect(watch.contains(".lineLimit(WatchHomeLayout.lastTextLimit(care: model.crisisCard != nil, accessibilityText: typeSize.isAccessibilitySize))"))
        #expect(!watch.contains(".lineLimit(WatchHomeLayout.lastTextLines"))
    }

    @Test("The Mac test looks at every text size, with her whole figure and without, each in a test of its own")
    func everySizeHasItsOwnTest() throws {
        let test = try Self.source("AmikaPhoneUITests/HomeCareLineUITests.swift")
        let sizes = ["XS", "S", "M", "L", "XL", "XXL", "XXXL", "AccessibilityM", "AccessibilityL", "AccessibilityXL",
                     "AccessibilityXXL", "AccessibilityXXXL"]
        for size in sizes {
            #expect(test.contains("func testWholeFigureAt\(size)TheCareLineAndTheNumbersAreNotCut() { check(size: \"\(size)\", wholeFigure: true) }"))
            #expect(test.contains("func testPortraitAt\(size)TheCareLineAndTheNumbersAreNotCut() { check(size: \"\(size)\", wholeFigure: false) }"))
        }
        #expect(test.components(separatedBy: "    func test").count - 1 == sizes.count * 2)
        // every assertion of the one long test is still made, and each test has one bound for all its waits
        #expect(test.contains("XCTAssertTrue(shown && number.isHittable, \"\\(name): the card's numbers are not on Home's screen at rest\")"))
        #expect(test.contains("XCTAssertTrue(said.contains(Self.ending)"))
        #expect(test.contains("XCTAssertLessThanOrEqual(lineFrame.maxY, cardFrame.minY + 1"))
        #expect(test.contains("deadline = Date().addingTimeInterval(600)"))
    }
}
