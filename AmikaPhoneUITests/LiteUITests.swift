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

    /// Her Kokoro voice (LiteVoice): Settings says whether it is here, offers the download, and has the barge-in switch.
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
        if (status.value as? String ?? status.label).contains("In the app") {
            // phone-ship: the voice came with the app (PhoneModels/voice); nothing to download.
            XCTAssertFalse(app.buttons["liteVoiceDownload"].exists, "a bundled voice offers no download")
        } else {
            let download = app.buttons["liteVoiceDownload"]
            for _ in 0..<4 where !(download.exists && download.isHittable) { app.swipeUp() }
            XCTAssertTrue(download.exists, "a fresh install without the bundled voice offers the download")
        }
        let bargeIn = app.switches["liteBargeIn"]
        for _ in 0..<4 where !(bargeIn.exists && bargeIn.isHittable) { app.swipeUp() }
        XCTAssertTrue(bargeIn.exists)
    }

    /// phone-ship: with no Bridge at all (-AmikaUITest pairs none), her voice speaks from the Kokoro files in the app.
    /// Needs a build that ran `phone_models.py fetch PhoneModels/voice` first (ipa.yml does; ci.yml once the lead adds
    /// the step): otherwise it is skipped, saying so.
    func testHerVoiceWorksFromTheBundledKokoroWithNoBridge() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaVoiceCheck"]
        app.launch()
        SettingsNav.open(.mind, in: app)
        let status = app.descendants(matching: .any)["liteVoiceStatus"]
        for _ in 0..<8 where !status.exists { app.swipeUp() }
        XCTAssertTrue(status.exists)
        let text = (status.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? status.label
        guard text.contains("In the app") else {
            throw XCTSkip("this build has no bundled voice (PhoneModels/voice was not fetched): status \(text)")
        }
        let check = app.buttons["liteVoiceCheck"]
        for _ in 0..<4 where !(check.exists && check.isHittable) { app.swipeUp() }
        check.tap()
        let result = app.staticTexts["liteVoiceCheckResult"]
        // XCTWaiter, not waitForExpectations: Swift 6 refuses to send the test case there (Xcode 26.3, F-build-75).
        let spoke = expectation(for: NSPredicate(format: "label BEGINSWITH %@", "Spoke"), evaluatedWith: result)
        XCTAssertEqual(XCTWaiter.wait(for: [spoke], timeout: 60), .completed, "the voice check never said Spoke")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-voice-bundled"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
