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

    @Test("Home: her words' band settles on the card's first number, and her page comes back when the card lands")
    func homeWiring() throws {
        // app-pro step 1 moved the card into her words' band under her (she keeps her floor, PhoneHomePageTests): the
        // band, not the page, now brings the card's numbers into view, and no band is ever shorter than the card needs
        // without scrolling.
        let stage = try Self.source("AmikaPhone/Views/HomeStageViews.swift")
        #expect(stage.contains("private var careShown: Bool { HomeCare.key(model) != nil }"))
        #expect(stage.contains("if plan.beside, !careShown {"))  // never the narrow column beside her in care
        #expect(stage.contains("proxy.scrollTo(ChatScroll.numbersID(key), anchor: .center)"))
        // the id the band scrolls to is the one the card's first number is drawn under
        #expect(stage.contains("CrisisCardView(card: card, announceKey: key, firstRowID: key.map { ChatScroll.numbersID($0) }).id(key)"))
        let band = try #require(stage.range(of: "private struct HomeWordsBand: View {"))
        let reader = try #require(stage.range(of: "ScrollViewReader { proxy in", range: band.upperBound..<stage.endIndex))
        let show = try #require(stage.range(of: "if let key = now.key { HomeCare.show(proxy, key: key) }", range: band.upperBound..<stage.endIndex))
        #expect(reader.lowerBound < show.lowerBound)
        let home = try Self.source("AmikaPhone/Views/PhoneViews.swift")
        let page = try #require(home.range(of: "ScrollViewReader { proxy in  // ship-fix 3 and app-pro"))
        let follow = try #require(home.range(of: ".onChange(of: HomeCareFollow(key: care, lines: model.chat.count, band: keyboardUp ? 1 : 0)) { _, _ in"))
        let top = try #require(home.range(of: "HomeCare.page(proxy)"))
        #expect(page.lowerBound < follow.lowerBound && follow.lowerBound < top.lowerBound)
        #expect(home.contains(".id(HomeCare.pageID)"))
        #expect(stage.contains("static func page(_ proxy: ScrollViewProxy) { proxy.scrollTo(pageID, anchor: .top) }"))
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
}
