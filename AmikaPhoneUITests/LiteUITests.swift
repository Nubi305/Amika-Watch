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

    /// Her Kokoro voice (LiteVoice): Settings says whether it is here, offers the download, and has the barge-in switch.
    func testSettingsOffersHerVoiceAndBargeIn() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        let status = app.descendants(matching: .any)["liteVoiceStatus"]
        for _ in 0..<8 where !status.exists { app.swipeUp() }
        XCTAssertTrue(status.exists, "Settings must say whether her voice is downloaded")
        XCTAssertTrue(app.buttons["liteVoiceDownload"].exists, "a fresh install offers the download")
        XCTAssertTrue(app.switches["liteBargeIn"].exists)
    }
}
