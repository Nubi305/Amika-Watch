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

    /// The words and the button under them are whole: on the screen, not under the back button or each other.
    private func fits(_ app: XCUIApplication, button: String, line: UInt = #line) {
        let words = app.staticTexts["talkStateLabel"].firstMatch.frame
        let press = app.buttons[button].firstMatch.frame
        let back = app.navigationBars.buttons.firstMatch.frame
        print("WATCH-FIT words=\(words) \(button)=\(press) back=\(back) window=\(app.frame)")
        XCTAssertFalse(back.isEmpty, "no back button to measure against", line: line)
        XCTAssertGreaterThanOrEqual(words.minY, back.maxY - 1, "the words are under the title row", line: line)
        XCTAssertGreaterThanOrEqual(press.minY, words.maxY - 1, "the button is over the words", line: line)
        XCTAssertLessThanOrEqual(press.maxY, app.frame.maxY, "the button runs off the screen", line: line)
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
        fits(app, button: "talkRetryButton")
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
        XCTAssertFalse(app.buttons["talkRetryButton"].exists, "not sure must not ask for a second telling")
        fits(app, button: "talkButton")
    }

    /// review-64 (R-022): a turn that never left the Watch leaves the helplines up, on Talk and on Home, until closed.
    func testALostTurnKeepsTheHelplinesUntilTheyAreClosed() {
        let app = launch(["-AmikaSeedCrisis", "-AmikaSeedLinkLost", "not sent"])
        waitForState(app, "Not sent - Open iPhone app to reconnect")
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 600), "the lost turn took the helplines away")
        print("WATCH-CARD card=\(card.frame) window=\(app.frame)")
        screenshot(app, "wrist-talk-not-sent-with-helplines")
        let close = app.buttons["crisisCardClose"].firstMatch
        for _ in 0..<12 where !close.isHittable { app.swipeUp() }
        XCTAssertTrue(close.isHittable, "no Close within reach")
        screenshot(app, "wrist-talk-helplines-close")
        close.tap()
        XCTAssertTrue(card.waitForNonExistence(timeout: 600), "Close did not close it")
    }

    /// A Talk asked while the Errand screen or the approval card is up: Talk is on screen and is what listens.
    func testATalkAskedOverAnotherScreenShowsTalkFirst() {
        for (name, extra) in [("errand", "-AmikaUITestErrand"), ("approval", "-AmikaUITestApprovals")] {
            let app = launch([extra])
            waitForState(app, "Listening...")
            XCTAssertTrue(app.buttons["talkButton"].firstMatch.isHittable, "Talk is not in front of the \(name)")
            screenshot(app, "wrist-talk-over-\(name)")
            app.terminate()
        }
    }
}
