// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// v1.5 Watch interaction (docs/V15_DESIGN.md section 7): Hold-to-Talk on Home, Quick Idea. Screenshots attached.
/// One launch for the whole walk-through, like TalkUITests: relaunching the watchOS simulator app between tests was
/// flaky on CI ("Application info provider returned nil").
final class InteractionUITests: XCTestCase {
    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testHoldToTalkAndQuickIdea() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]  // skips the real mic and the iPhone link
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))

        // #26: holding the Home talk area listens while the finger is down; letting go ends the turn.
        let area = app.buttons["holdToTalkArea"].firstMatch  // a button (isButton trait); a cheaper query than descendants(.any)
        XCTAssertTrue(area.waitForExistence(timeout: 10))
        XCTAssertEqual(area.label, "Talk to Amika")
        screenshot(app, "home-hold-to-talk")
        // press(forDuration:) returns after the finger is up, so the app records what it showed mid-press.
        area.press(forDuration: 1.2)
        let trace = app.staticTexts["holdTrace"]
        XCTAssertTrue(trace.waitForExistence(timeout: 5))
        XCTAssertEqual(trace.label, "held: Listening...")
        let stopped = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", "Listening, double-tap to send"), object: area)
        // Review r2 B2: promptly, i.e. after the 0.3 s stop tail, not at the 15 s cap.
        XCTAssertEqual(XCTWaiter().wait(for: [stopped], timeout: 2), .completed, "listening must stop when the finger is up")
        screenshot(app, "home-after-hold")

        // #17: the Quick Idea button is on Home and opens the idea screen.
        let button = app.buttons["quickIdeaButton"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
        XCTAssertTrue(app.descendants(matching: .any)["quickIdeaField"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["saveIdeaButton"].exists)
        screenshot(app, "quick-idea")

        // Review r2 B2: on the Talk screen a second tap sends the turn, and listening ends promptly (0.3 s tail).
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Talk, double-tap to talk to Amika"].firstMatch.tap()
        let talk = app.buttons["talkButton"]
        XCTAssertTrue(talk.waitForExistence(timeout: 10))
        talk.tap()
        let state = app.staticTexts["talkStateLabel"]
        XCTAssertTrue(state.waitForExistence(timeout: 5))
        let listening = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Listening..."), object: state)
        XCTAssertEqual(XCTWaiter().wait(for: [listening], timeout: 5), .completed)
        talk.tap()
        let sent = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", "Listening..."), object: state)
        XCTAssertEqual(XCTWaiter().wait(for: [sent], timeout: 2), .completed, "tap-to-send must end listening promptly")
        screenshot(app, "talk-after-tap-to-send")
    }
}
