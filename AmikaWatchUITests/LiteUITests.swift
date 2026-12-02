// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// The simulator cannot run Apple's on-device model, so this seeds one lite reply and checks the label (docs/LITE.md).
import XCTest

final class LiteUITests: XCTestCase {
    func testLiteReplyShowsTheLiteBadge() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedLite"]
        app.launch()
        let badge = app.staticTexts["liteBadge"]
        XCTAssertTrue(badge.waitForExistence(timeout: 5), "a lite reply must be labelled lite on the Watch")
        XCTAssertEqual(badge.label, "Lite Amika, on-device reply")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-lite-badge"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testFullRepliesHaveNoBadge() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        XCTAssertTrue(app.buttons["Talk, double-tap to talk to Amika"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["liteBadge"].exists)
    }
}
