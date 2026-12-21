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
        SettingsNav.open(.mind, in: app)
        let header = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Lite Amika")).firstMatch
        for _ in 0..<6 where !header.exists { app.swipeUp() }
        XCTAssertTrue(header.exists, "Settings must say whether Lite Amika runs on this iPhone")
    }

    /// Her Kokoro voice (LiteVoice): Settings says whether it is here, offers the download on its own, and has the
    /// barge-in switch. Since ipa-room her voice is not in the app: a fresh install says it is not here and offers it.
    func testSettingsOffersHerVoiceAndBargeIn() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        SettingsNav.open(.mind, in: app)
        let status = app.descendants(matching: .any)["liteVoiceStatus"]
        for _ in 0..<8 where !status.exists { app.swipeUp() }
        XCTAssertTrue(status.exists, "Settings must say whether her voice is downloaded")
        // The rows under the status are built lazily: when the status is the last row on screen they do not exist
        // yet (lead run 47031428070), so scroll until each is reachable.
        let text = (status.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? status.label
        XCTAssertFalse(text.contains("In the app"), "ipa-room: her voice is not bundled any more: \(text)")
        if text.contains("Not on this iPhone") {
            XCTAssertTrue(text.contains("replies in text"), "until her voice is here she replies in text: \(text)")
            let download = app.buttons["liteVoiceDownload"]
            for _ in 0..<4 where !(download.exists && download.isHittable) { app.swipeUp() }
            XCTAssertTrue(download.exists, "a fresh install offers her voice on its own")
            XCTAssertTrue(download.label.hasPrefix("Download her voice ("), download.label)
        }
        let bargeIn = app.switches["liteBargeIn"]
        for _ in 0..<4 where !(bargeIn.exists && bargeIn.isHittable) { app.swipeUp() }
        XCTAssertTrue(bargeIn.exists)
    }

    /// ipa-room: with no Bridge at all (-AmikaUITest pairs none), her voice downloads on its own from the pinned
    /// Hugging Face files (about 95 MB, each SHA-256 checked), and then speaks a made-up test line. Needs the
    /// network; the wait polls and gives up after 600 s (R-97200).
    func testHerVoiceDownloadsOnItsOwnAndSpeaksWithNoBridge() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaVoiceCheck"]
        app.launch()
        SettingsNav.open(.mind, in: app)
        let status = app.descendants(matching: .any)["liteVoiceStatus"]
        for _ in 0..<8 where !status.exists { app.swipeUp() }
        XCTAssertTrue(status.exists)
        let download = app.buttons["liteVoiceDownload"]
        for _ in 0..<4 where !(download.exists && download.isHittable) { app.swipeUp() }
        if download.exists { download.tap() }
        // XCTWaiter, not waitForExpectations: Swift 6 refuses to send the test case there (Xcode 26.3, F-build-75).
        // The row reads as one element, "Voice (Kokoro, stock), On this iPhone" (Compile run 50666108012).
        let here = expectation(for: NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "On this iPhone", "On this iPhone"),
                               evaluatedWith: status)
        let landed = XCTWaiter.wait(for: [here], timeout: 600)
        let text = (status.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? status.label
        XCTAssertEqual(landed, .completed, "her voice never arrived: \(text)")
        guard landed == .completed else { return }
        let check = app.buttons["liteVoiceCheck"]
        for _ in 0..<4 where !(check.exists && check.isHittable) { app.swipeUp() }
        check.tap()
        let result = app.staticTexts["liteVoiceCheckResult"]
        let spoke = expectation(for: NSPredicate(format: "label BEGINSWITH %@", "Spoke"), evaluatedWith: result)
        XCTAssertEqual(XCTWaiter.wait(for: [spoke], timeout: 600), .completed, "the voice check never said Spoke")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-voice-downloaded"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
