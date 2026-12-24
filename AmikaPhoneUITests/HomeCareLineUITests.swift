// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// ship-fix 3 (docs/briefs/ship-fix.md): Home never cuts her fixed care line before the number. Screens run
/// 51317083583 showed Home's bubble ending at "If you're in danger now, call", the number and the crisis card below
/// the edge of the band her words scroll in (her whole figure), and at a large text size the line and the card below
/// the fold. At every Dynamic Type size, with her whole figure and without it: after the made-up flagged line
/// (CrisisUITests' own), Home shows the card's own numbers on screen (its first row can be tapped, so it is neither
/// clipped nor under the fold), and her line is the whole fixed care line. A picture of each is kept.
final class HomeCareLineUITests: XCTestCase {
    static let sizes = ["XS", "S", "M", "L", "XL", "XXL", "XXXL", "AccessibilityM", "AccessibilityL", "AccessibilityXL",
                        "AccessibilityXXL", "AccessibilityXXXL"]
    /// CrisisUITests' made-up line: the phrase screen flags it.
    static let theirs = "I don't want to be here anymore. I want it all to end."
    /// How the fixed care line ends before the emergency number (AmikaCore LateFlag.lineNothingUndone).
    static let ending = "If you're in danger now, call"

    override func setUp() {
        continueAfterFailure = true
    }

    private func poll(_ what: () -> Bool) -> Bool {
        let started = Date()
        while !what() && Date().timeIntervalSince(started) < 600 { Thread.sleep(forTimeInterval: 0.25) }
        return what()
    }

    private func check(size: String, wholeFigure: Bool) {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaStartState", "plain", "-AmikaPetState", "idle", "-AmikaHour", "14",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"]
            + (wholeFigure ? ["-amika.fullBody.enabled", "YES", "-AmikaUITestFullBodyPack"] : ["-amika.fullBody.enabled", "NO"])
        app.launch()
        SystemAlert.answer()
        defer { app.terminate() }
        let name = "\(wholeFigure ? "whole" : "portrait")-\(size)"
        func all(_ id: String) -> XCUIElementQuery { app.descendants(matching: .any).matching(identifier: id) }
        Tabs.open("Chat", in: app)
        let input = all("chatInput").firstMatch, send = all("chatSend").firstMatch, stop = all("chatStop").firstMatch
        guard poll({ input.exists && input.isHittable }) else { return XCTFail("\(name): Chat has no field") }
        input.tap()
        KeyboardTip.dismiss(app)
        input.typeText(Self.theirs)
        guard poll({ send.exists && send.isHittable }) else { return XCTFail("\(name): no Send") }
        send.tap()
        guard poll({ all("crisisCard").firstMatch.exists }) else { return XCTFail("\(name): no card in Chat") }
        XCTAssertTrue(poll { !stop.exists && !all("streamingDraft").firstMatch.exists }, "\(name): her reply never ended")
        Tabs.open("Amika", in: app)
        let card = all("crisisCard").firstMatch
        let number = card.buttons.firstMatch
        let hers = all("homeHerLine")
        // The page settles on the card by itself (HomeCare.show): nothing is dragged here.
        let shown = poll { card.exists && number.exists && number.isHittable }
        AuditRules.waitStill(app)
        let line = hers.allElementsBoundByIndex.last
        let said = line.map { $0.exists ? $0.label : "" } ?? ""
        let band = Reach.band(app)
        let cardFrame = Reach.frame(of: card), lineFrame = line.flatMap { Reach.frame(of: $0) }
        print("HOME-CARE \(name) numbers-on-screen=\(shown && number.isHittable) band \(Int(band.top))-\(Int(band.bottom)) "
              + "line \(lineFrame.map { "\(Int($0.minY))-\(Int($0.maxY))" } ?? "none") card \(cardFrame.map { "\(Int($0.minY))-\(Int($0.maxY))" } ?? "none")")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "fullres-home-care-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(shown && number.isHittable, "\(name): the card's numbers are not on Home's screen at rest")
        XCTAssertTrue(said.contains(Self.ending), "\(name): her line on Home is not the whole care line: '\(said)'")
        if let cardFrame, let lineFrame {
            XCTAssertLessThanOrEqual(lineFrame.maxY, cardFrame.minY + 1, "\(name): the card lies over her line")
        }
    }

    func testWithHerWholeFigureTheCareLineAndTheNumbersAreNeverCutAtAnyTextSize() {
        for size in Self.sizes { check(size: size, wholeFigure: true) }
    }

    func testWithoutHerWholeFigureTheCareLineAndTheNumbersAreNeverCutAtAnyTextSize() {
        for size in Self.sizes { check(size: size, wholeFigure: false) }
    }
}
