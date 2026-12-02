// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// The simulator cannot run Apple's on-device model, so this seeds one lite exchange and checks the label (docs/LITE.md).
import XCTest

final class LiteChatUITests: XCTestCase {
    func testLiteReplyIsLabelledInChat() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedLite"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        let badge = app.staticTexts["liteBadge"]
        XCTAssertTrue(badge.waitForExistence(timeout: 5), "a lite reply must be labelled lite on the iPhone")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-chat-lite"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testSettingsExplainsLiteAmika() {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        let header = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Lite Amika")).firstMatch
        for _ in 0..<6 where !header.exists { app.swipeUp() }
        XCTAssertTrue(header.exists, "Settings must say whether Lite Amika runs on this iPhone")
    }
}
