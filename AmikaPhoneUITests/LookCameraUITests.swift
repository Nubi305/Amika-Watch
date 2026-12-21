// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// phone-look step 5 (docs/briefs/phone-look.md): Chat's camera and Photos buttons say plainly who looks or what is
/// missing and how to get it. Each state is seeded (-AmikaSeedLookEyes, debug builds only), since a simulator has no
/// downloaded mind, no camera and no Mac. Waits poll for their element, bounded at 600 s (R-97200); no real date.
final class LookCameraUITests: XCTestCase {
    private let wait: TimeInterval = 600

    override func setUp() {
        continueAfterFailure = false
    }

    private func chat(_ state: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedLookEyes", state]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        XCTAssertTrue(app.buttons["chatPhotos"].waitForExistence(timeout: wait), "Chat has no Photos button")
        return app
    }

    private func line(_ app: XCUIApplication) -> XCUIElement { app.staticTexts["chatLookLine"] }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testWithHerEyesOnThisIPhoneBothButtonsAreThereAndNoMissingLineShows() {
        let app = chat("phone")
        XCTAssertTrue(app.buttons["chatCamera"].exists, "Chat has no camera button")
        XCTAssertTrue(app.buttons["chatPhotos"].isEnabled, "Photos must be usable once her eyes are here")
        XCTAssertFalse(line(app).exists, "nothing is missing: no line under the buttons")
        XCTAssertFalse(app.buttons["chatSend"].exists, "with no words and no picture the field offers Talk, not Send")
        screenshot(app, "phone-look-phone")
    }

    func testWithNoMindTheButtonsAreOffAndSayWhereToGetHer() {
        let app = chat("noMind")
        XCTAssertTrue(line(app).waitForExistence(timeout: wait))
        XCTAssertTrue(line(app).label.contains("my mind isn't downloaded"), "line: \(line(app).label)")
        XCTAssertFalse(app.buttons["chatPhotos"].isEnabled, "nobody can look: Photos is off")
        XCTAssertFalse(app.buttons["chatCamera"].isEnabled, "nobody can look: Camera is off")
        XCTAssertTrue(app.buttons["chatLookGetEyes"].exists, "the line must offer the way to get her mind")
        screenshot(app, "phone-look-no-mind")
    }

    func testWithNoEyesTheLineSaysTheirSizeAndOpensHerMindInSettings() {
        let app = chat("noEyes")
        XCTAssertTrue(line(app).waitForExistence(timeout: wait))
        XCTAssertTrue(line(app).label.contains("My eyes aren't on this iPhone yet"), "line: \(line(app).label)")
        XCTAssertTrue(line(app).label.contains("MB"), "the line names the download's size: \(line(app).label)")
        let get = app.buttons["chatLookGetEyes"]
        XCTAssertTrue(get.exists)
        get.tap()
        XCTAssertTrue(app.navigationBars["Her Mind"].waitForExistence(timeout: wait), "the link must open Settings > Her Mind")
        screenshot(app, "phone-look-no-eyes-settings")
    }

    func testWhileHerEyesDownloadTheLineSaysHowFar() {
        let app = chat("downloading")
        XCTAssertTrue(line(app).waitForExistence(timeout: wait))
        XCTAssertTrue(line(app).label.contains("still downloading (25%)"), "line: \(line(app).label)")
        XCTAssertFalse(app.buttons["chatPhotos"].isEnabled)
    }

    func testWithTooLittleMemoryTheLineSaysHowMuchAndOffersNoDownload() {
        let app = chat("lowMemory")
        XCTAssertTrue(line(app).waitForExistence(timeout: wait))
        XCTAssertTrue(line(app).label.contains("Closing other apps may free enough"), "line: \(line(app).label)")
        XCTAssertFalse(app.buttons["chatLookGetEyes"].exists, "a download does not fix memory")
        XCTAssertFalse(app.buttons["chatPhotos"].isEnabled)
    }

    func testWithAPairedMacTheMacLooksAndTheLineSaysSo() {
        let app = chat("mac")
        XCTAssertTrue(line(app).waitForExistence(timeout: wait))
        XCTAssertTrue(line(app).label.hasPrefix("Your Mac looks: "), "line: \(line(app).label)")
        XCTAssertTrue(app.buttons["chatPhotos"].isEnabled, "the Mac can look: Photos is on")
        XCTAssertFalse(app.buttons["chatLookGetEyes"].exists, "someone can look: no download link under the buttons")
        screenshot(app, "phone-look-mac")
    }

    func testWithLookOffTheLineSaysSo() {
        let app = chat("off")
        XCTAssertTrue(line(app).waitForExistence(timeout: wait))
        XCTAssertEqual(line(app).label, "Look is off in Settings, so I can't see pictures.")
        XCTAssertFalse(app.buttons["chatPhotos"].isEnabled)
    }

    func testAccessibilityAuditOnChatWithTheLookLine() throws {
        let app = chat("noEyes")
        AuditRules.settle(app)
        let tabBar = AuditRules.tabBarFrame(app)
        add(AuditRules.evidence(app, "light-chat-look"))
        try app.performAccessibilityAudit { issue in
            AuditRules.handle(issue, prefix: "AUDIT", screen: "Chat look", tabBar: tabBar)
        }
    }
}
