// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Heart & rituals (docs/MOMENTS.md): the shortened breathing session (6 s, -AmikaUITest uses BreathingPattern.uiTest),
/// the same with Reduce Motion forced on (no animation, haptics stay: the words still change), the stress check-in
/// card with its one-time disclaimer, and the morning brief. Each screen gets a screenshot and Apple's audit.
final class MomentsUITests: XCTestCase {
    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-WATCH [\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + extra
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 90))
        return app
    }

    private func breathe(_ app: XCUIApplication, _ name: String) throws {
        let phase = app.staticTexts["breathingPhase"]
        XCTAssertTrue(phase.waitForExistence(timeout: 15), "the breathing session did not start")
        screenshot(app, "\(name)-running")
        let first = phase.label
        // In 1 s, out 2 s: the word changes within the 6-second session.
        let changed = NSPredicate { _, _ in !phase.exists || phase.label != first }
        wait(for: [XCTNSPredicateExpectation(predicate: changed, object: nil)], timeout: 6)
        let done = app.staticTexts["breathingDone"]
        XCTAssertTrue(done.waitForExistence(timeout: 15), "the session did not finish")
        XCTAssertEqual(done.label, "Nice. That was one minute.")
        screenshot(app, "\(name)-done")
        try audit(app, name)
    }

    func testShortBreathingSession() throws {
        try breathe(launch(["-AmikaUITestBreathing"]), "breathing")
    }

    func testBreathingWithReduceMotion() throws {
        try breathe(launch(["-AmikaUITestBreathing", "-AmikaReduceMotionTest"]), "breathing-reduce-motion")
    }

    func testStressCheckInShowsTheDisclaimerFirst() throws {
        let app = launch(["-AmikaUITestStress"])
        let disclaimer = app.staticTexts["healthDisclaimer"]
        XCTAssertTrue(disclaimer.waitForExistence(timeout: 15), "the disclaimer did not come first")
        XCTAssertTrue(disclaimer.label.contains("not medical advice"))
        screenshot(app, "stress-disclaimer")
        try audit(app, "stress-disclaimer")
        app.buttons["disclaimerOK"].firstMatch.tap()
        let text = app.staticTexts["momentText"]
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertTrue(text.label.hasPrefix("Your heart rate has been high"))
        XCTAssertTrue(app.buttons["momentBreathe"].firstMatch.exists)
        screenshot(app, "stress-card")
        try audit(app, "stress-card")
    }

    func testMorningBrief() throws {
        let app = launch(["-AmikaUITestMorning"])
        let text = app.staticTexts["morningText"]
        XCTAssertTrue(text.waitForExistence(timeout: 15), "the morning brief is not on screen")
        XCTAssertTrue(text.label.hasPrefix("Good morning."))
        XCTAssertTrue(app.buttons["forgetMoments"].firstMatch.exists, "no way to clear the moments ledger")
        screenshot(app, "morning")
        try audit(app, "morning")
    }
}
