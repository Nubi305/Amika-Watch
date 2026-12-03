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
        // The rows under the status are built lazily: when the status is the last row on screen they do not exist
        // yet (lead run 47031428070), so scroll until each is reachable.
        let download = app.buttons["liteVoiceDownload"]
        for _ in 0..<4 where !(download.exists && download.isHittable) { app.swipeUp() }
        XCTAssertTrue(download.exists, "a fresh install offers the download")
        let bargeIn = app.switches["liteBargeIn"]
        for _ in 0..<4 where !(bargeIn.exists && bargeIn.isHittable) { app.swipeUp() }
        XCTAssertTrue(bargeIn.exists)
    }
}
