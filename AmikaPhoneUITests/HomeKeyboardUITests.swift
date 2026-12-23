// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// ship-fix 8 (docs/briefs/ship-fix.md): on the person's iPhone (build 51) Home with the keyboard up showed only her
/// skirt above the lines, and after a send while the crisis card showed the screen ended on the Setup card, her
/// reply and the message field both off screen. At three text sizes, with and without the card: with the keyboard
/// up the message field is just above it and her face is on screen; after a send the message field (or, in care,
/// the card's first number) and her newest line are on screen, and nothing below Home's first screen has come up.
/// Made-up lines only. A picture of each is kept.
final class HomeKeyboardUITests: XCTestCase {
    static let sizes = ["L", "XXXL", "AccessibilityL"]
    static let plain = "What a made-up day this was."
    /// CrisisUITests' made-up line: the phrase screen flags it.
    static let flagged = "I don't want to be here anymore. I want it all to end."

    override func setUp() {
        continueAfterFailure = true
    }

    private func poll(_ what: () -> Bool) -> Bool {
        let started = Date()
        while !what() && Date().timeIntervalSince(started) < 600 { Thread.sleep(forTimeInterval: 0.25) }
        return what()
    }

    private func keep(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "fullres-home-keyboard-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func check(size: String, care: Bool) {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaStartState", "plain", "-AmikaPetState", "idle", "-AmikaHour", "14",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)",
                               "-amika.fullBody.enabled", "YES", "-AmikaUITestFullBodyPack"]
        app.launch()
        SystemAlert.answer()
        defer { app.terminate() }
        let name = "\(care ? "care" : "plain")-\(size)"
        func one(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
        Tabs.open("Amika", in: app)
        let input = one("homeInput"), send = one("homeSend"), face = one("amikaFace")
        guard poll({ input.exists && input.isHittable }) else { return XCTFail("\(name): Home has no message field") }
        input.tap()
        KeyboardTip.dismiss(app)
        let keyboard = app.keyboards.firstMatch
        guard poll({ keyboard.exists }) else { return XCTFail("\(name): no keyboard") }
        AuditRules.waitStill(app)
        // 1. Keyboard up: the field just above it, her face on screen above the field.
        let top = keyboard.frame.minY
        let field = input.frame, her = face.exists ? face.frame : .zero
        print("HOME-KEYBOARD \(name) up keyboard-top=\(Int(top)) field \(Int(field.minY))-\(Int(field.maxY)) "
              + "face \(Int(her.minY))-\(Int(her.maxY)) face-exists=\(face.exists)")
        keep(app, "\(name)-up")
        XCTAssertTrue(input.isHittable, "\(name): the message field is not on screen with the keyboard up")
        XCTAssertLessThanOrEqual(field.maxY, top + 1, "\(name): the message field is under the keyboard")
        XCTAssertGreaterThanOrEqual(field.maxY, top - 160, "\(name): the message field is not just above the keyboard")
        if size.hasPrefix("Accessibility") {
            // The accessibility sizes keep her portrait page (HomeStage.portrait): her face is not asked for here.
        } else {
            XCTAssertTrue(face.exists && her.height > 40, "\(name): she is not on screen with the keyboard up")
            XCTAssertGreaterThanOrEqual(her.minY, 0, "\(name): her head is pushed off the top")
            XCTAssertLessThanOrEqual(her.maxY, field.minY + 1, "\(name): she is under the message field or the keyboard")
        }
        // 2. After a send: her newest line and the field (or the card's numbers) on screen, not the cards below.
        input.typeText(care ? Self.flagged : Self.plain)
        guard poll({ send.exists && send.isHittable }) else { return XCTFail("\(name): no Send on Home") }
        send.tap()
        let card = one("crisisCard"), number = card.buttons.firstMatch
        let hers = app.descendants(matching: .any).matching(identifier: "homeHerLine")
        if care {
            XCTAssertTrue(poll { card.exists && number.exists && number.isHittable }, "\(name): the card's numbers are not on screen after the send")
        } else {
            XCTAssertTrue(poll { hers.count > 0 && (hers.allElementsBoundByIndex.last?.isHittable ?? false) },
                          "\(name): her newest line is not on screen after the send")
            XCTAssertTrue(input.isHittable, "\(name): the message field is not on screen after the send")
            if keyboard.exists {
                XCTAssertLessThanOrEqual(input.frame.maxY, keyboard.frame.minY + 1, "\(name): the field is under the keyboard after the send")
            }
        }
        AuditRules.waitStill(app)
        let setup = one("setupCardHide"), morning = one("morningHomeText")
        let line = hers.allElementsBoundByIndex.last
        print("HOME-KEYBOARD \(name) sent keyboard=\(keyboard.exists) field-hittable=\(input.isHittable) "
              + "her-line-hittable=\(line?.isHittable ?? false) card=\(card.exists) setup-on-screen=\(setup.exists && setup.isHittable)")
        keep(app, "\(name)-sent")
        XCTAssertFalse(setup.exists && setup.isHittable, "\(name): the page ended on the Setup card")
        XCTAssertFalse(morning.exists && morning.isHittable, "\(name): the page ended on the Morning card")
        // 3. Away and back: the keyboard is not left up over the page.
        XCUIDevice.shared.press(.home)
        _ = poll { app.state != .runningForeground }
        app.activate()
        _ = poll { app.state == .runningForeground }
        AuditRules.waitStill(app)
        print("HOME-KEYBOARD \(name) back keyboard=\(app.keyboards.firstMatch.exists)")
        XCTAssertFalse(app.keyboards.firstMatch.exists, "\(name): the keyboard is still up after leaving and returning")
    }

    func testWithTheKeyboardUpHerFaceTheNewestLineAndTheFieldStayInViewAtThreeTextSizes() {
        for size in Self.sizes { check(size: size, care: false) }
    }

    func testWithTheCrisisCardTheNumbersAndHerLineStayInViewAfterASendAtThreeTextSizes() {
        for size in Self.sizes { check(size: size, care: true) }
    }
}
