// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// Crisis care (D-31, docs/CRISIS.md): a made-up flagged reply is seeded (no Bridge, no guard model); the card must
// show beside her reply in Chat with its call button, and pass Apple's accessibility audit.
import XCTest

final class CrisisUITests: XCTestCase {
    func testCrisisCardShowsBesideHerReplyAndPassesTheAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisis"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        XCTAssertTrue(app.staticTexts["I'm glad you told me. I'm here with you."].waitForExistence(timeout: 5), "her reply")
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the crisis card must show beside her reply")
        let call = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ OR label BEGINSWITH %@", "crisisRow-", "Call ")).firstMatch
        XCTAssertTrue(call.waitForExistence(timeout: 5), "the card must offer a number to call")
        XCTAssertGreaterThanOrEqual(call.frame.height, 44, "tap target")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-chat-crisis-card"
        shot.lifetime = .keepAlways
        add(shot)
        // The card is judged here, by the shared rules (AuditRules.swift: only D-46 and D-25 are skipped, and logged;
        // CI run 46941263767 failed on D-46 alone). The rest of the Chat screen belongs to the design audit
        // (DesignUITests), so its issues are printed but not counted.
        // Settled first, as every other audit: auditing as soon as the card appeared measured her reply and the
        // card's title mid-transition, "Contrast failed" (CI run 47009983251).
        AuditRules.settle(app)
        let cardFrame = card.frame
        let tabBar = AuditRules.tabBarFrame(app)
        try app.performAccessibilityAudit { issue in
            let inCard = issue.element.map { cardFrame.intersects($0.frame) } ?? true
            let ignored = AuditRules.handle(issue, prefix: inCard ? "AUDIT-CRISIS" : "AUDIT-CRISIS (outside the card)", screen: "phone chat", tabBar: tabBar)
            return ignored || !inCard
        }
    }

    func testSettingsHasTheCrisisSupportRows() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["crisisCardToggle"]
        for _ in 0..<8 where !toggle.exists { app.swipeUp() }
        XCTAssertTrue(toggle.exists, "Settings must have the crisis card switch")
        XCTAssertEqual(toggle.value as? String, "1", "the card is on by default")
        XCTAssertTrue(app.buttons["crisisCountryPicker"].exists || app.otherElements["crisisCountryPicker"].exists
                      || app.staticTexts["Helpline country"].exists, "Settings must let the user choose the country")
    }
}
