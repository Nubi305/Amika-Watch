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

    /// What the Photos button says it will do: who looks, or what is missing (its accessibility value).
    private func says(_ app: XCUIApplication) -> String { (app.buttons["chatPhotos"].value as? String) ?? "" }

    /// Taps Photos and returns the alert's text (the line), or "" when no alert came.
    private func tapped(_ app: XCUIApplication) -> String {
        app.buttons["chatPhotos"].tap()
        let alert = app.alerts["Amika can't look yet"]
        guard alert.waitForExistence(timeout: wait) else { return "" }
        return alert.staticTexts.allElementsBoundByIndex.map { $0.label }.joined(separator: " ")
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testWithHerEyesOnThisIPhoneBothButtonsSayTheyLookHere() {
        let app = chat("phone")
        XCTAssertTrue(app.buttons["chatCamera"].exists, "Chat has no camera button")
        XCTAssertEqual(says(app), "Amika looks on this iPhone. The picture stays here and isn't kept.")
        XCTAssertEqual(app.buttons["chatCamera"].value as? String, says(app))
        XCTAssertFalse(app.buttons["chatSend"].exists, "with no words and no picture the field offers Talk, not Send")
        screenshot(app, "phone-look-phone")
    }

    func testWithNoMindATapSaysWhereToGetHer() {
        let app = chat("noMind")
        XCTAssertTrue(says(app).contains("my mind isn't downloaded"), "value: \(says(app))")
        XCTAssertTrue(tapped(app).contains("my mind isn't downloaded"))
        XCTAssertTrue(app.alerts.buttons["Open Settings > Her Mind"].exists, "the alert must offer the way to get her mind")
        screenshot(app, "phone-look-no-mind")
        app.alerts.buttons["OK"].tap()
    }

    func testWithNoEyesTheAlertSaysTheirSizeAndOpensHerMindInSettings() {
        let app = chat("noEyes")
        let line = tapped(app)
        XCTAssertTrue(line.contains("My eyes aren't on this iPhone yet"), "alert: \(line)")
        XCTAssertTrue(line.contains("MB"), "the line names the download's size: \(line)")
        screenshot(app, "phone-look-no-eyes")
        app.alerts.buttons["Open Settings > Her Mind"].tap()
        XCTAssertTrue(app.navigationBars["Her Mind"].waitForExistence(timeout: wait), "the alert must open Settings > Her Mind")
        screenshot(app, "phone-look-no-eyes-settings")
    }

    func testWhileHerEyesDownloadTheButtonSaysHowFar() {
        let app = chat("downloading")
        XCTAssertTrue(says(app).contains("still downloading (25%)"), "value: \(says(app))")
    }

    func testWithTooLittleMemoryTheAlertSaysHowMuchAndOffersNoDownload() {
        let app = chat("lowMemory")
        XCTAssertTrue(tapped(app).contains("Closing other apps may free enough"))
        XCTAssertFalse(app.alerts.buttons["Open Settings > Her Mind"].exists, "a download does not fix memory")
        app.alerts.buttons["OK"].tap()
    }

    func testWithAPairedMacTheButtonsSayTheMacLooks() {
        let app = chat("mac")
        XCTAssertTrue(says(app).hasPrefix("Your Mac looks: "), "value: \(says(app))")
        screenshot(app, "phone-look-mac")
    }

    func testWithLookOffTheAlertSaysSo() {
        let app = chat("off")
        XCTAssertEqual(says(app), "Look is off in Settings, so I can't see pictures.")
        XCTAssertTrue(tapped(app).contains("Look is off in Settings"))
        app.alerts.buttons["OK"].tap()
    }

    func testAccessibilityAuditOnChatWithTheLookButtons() throws {
        let app = chat("noEyes")
        AuditRules.settle(app)
        let tabBar = AuditRules.tabBarFrame(app)
        add(AuditRules.evidence(app, "light-chat-look"))
        try app.performAccessibilityAudit { issue in
            AuditRules.handle(issue, prefix: "AUDIT", screen: "Chat look", tabBar: tabBar)
        }
    }
}
