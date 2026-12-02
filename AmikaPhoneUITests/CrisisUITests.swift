// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// Crisis care (D-31, docs/CRISIS.md): a made-up flagged reply is seeded (no Bridge, no guard model); the card must
// show beside her reply in Chat with its call button, with the medical note, and pass Apple's accessibility audit.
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
        XCTAssertTrue(app.descendants(matching: .any)["medicalNote"].firstMatch.exists, "the medical note must show under her reply")
        let call = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "crisisRow-")).firstMatch
        XCTAssertTrue(call.exists, "the card must offer a number to call")
        XCTAssertGreaterThanOrEqual(call.frame.height, 44, "tap target")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-chat-crisis-card"
        shot.lifetime = .keepAlways
        add(shot)
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-CRISIS [phone chat] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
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
