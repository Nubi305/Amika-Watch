// Runs on the macOS CI runner (.github/workflows/ci.yml, or a Compile's probe); not compiled in the Linux container.
import XCTest

/// watch-alive step 3: a Talk asked from outside the app (her line, Siri, the control) opens the Talk screen, so the
/// live mic is never behind another screen; and a turn whose words stayed on the Watch says so, with Retry.
/// The link itself is not here (a lone simulator has no iPhone): AmikaCore's TalkUplinkTests drive it.
final class WristTalkUITests: XCTestCase {
    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestTalkAsked"] + extra
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 600))
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func waitForState(_ app: XCUIApplication, _ words: String) {
        let label = app.staticTexts["talkStateLabel"].firstMatch
        let says = expectation(for: NSPredicate(format: "exists == true AND label == %@", words), evaluatedWith: label)
        wait(for: [says], timeout: 600)
    }

    func testATalkAskedFromOutsideOpensTheTalkScreenListening() {
        let app = launch([])
        waitForState(app, "Listening...")
        XCTAssertTrue(app.buttons["talkButton"].firstMatch.exists, "the Talk screen is not up while the mic is live")
        screenshot(app, "wrist-talk-listening")
    }

    func testWordsThatStayedOnTheWatchSaySoWithRetry() throws {
        let app = launch(["-AmikaSeedLinkLost", "not sent"])
        waitForState(app, "Not sent - Open iPhone app to reconnect")
        XCTAssertTrue(app.buttons["talkRetryButton"].firstMatch.waitForExistence(timeout: 600), "no Retry under it")
        screenshot(app, "wrist-talk-not-sent")
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-WATCH [wrist-talk-not-sent] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' | \(issue.detailedDescription)")
            return false
        }
    }

    func testWordsThatMayHaveArrivedAreNotSaidToBeUnsent() {
        let app = launch(["-AmikaSeedLinkLost", "unknown"])
        waitForState(app, "I'm not sure it went through - check iPhone")
        screenshot(app, "wrist-talk-not-sure")
    }
}
