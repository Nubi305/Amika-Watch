// Runs on the macOS CI runner (.github/workflows/ci.yml, the apple-watch job); not compiled in the Linux container.
import XCTest

/// Ways in step 2 (docs/briefs/ways-in.md): the Errand screen on the wrist. The simulator has no microphone and no
/// iPhone, so `-AmikaUITestErrand <stage>` shows a made-up errand settled in that stage (ErrandStore), and
/// `-AmikaUITestErrandsOn` stands for the person's own switch. Made-up text only (D-009). Waits poll, bounded at 600 s
/// (R-97200). The haptic each outcome plays, and a real recording sent to a real iPhone, are NOT MEASURED here.
final class ErrandWatchUITests: XCTestCase {
    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + arguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 600))
        return app
    }

    private func stage(_ app: XCUIApplication) -> String {
        let stage = app.descendants(matching: .any)["errandStage"].firstMatch
        XCTAssertTrue(stage.waitForExistence(timeout: 600), "no stage on the Errand screen")
        return stage.label
    }

    /// Needs you: her which-one question with numbered choices to tap.
    func testNeedsYouShowsNumberedChoices() {
        let app = launch(["-AmikaUITestErrandsOn", "-AmikaUITestErrand", "needs_you"])
        XCTAssertTrue(app.buttons["errandButton"].firstMatch.waitForExistence(timeout: 600), "no Errand button")
        XCTAssertEqual(stage(app), "Needs you")
        let choices = app.buttons.matching(identifier: "errandChoice")
        XCTAssertTrue(choices.firstMatch.waitForExistence(timeout: 600) || CrownScroll.reach(choices.firstMatch), "no choices")
        print("MEASURE ways-in errand needs-you choices=\(choices.count)")
        // Take 6: the iPhone's state is said, from the session (no iPhone in this simulator: waiting, never reachable).
        let link = app.descendants(matching: .any)["errandLink"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 600) || CrownScroll.reach(link), "no iPhone status on the Errand screen")
        print("MEASURE ways-in errand link=\(link.label)")
        XCTAssertNotEqual(link.label, "iPhone reachable")
        XCTAssertEqual(choices.count, 2)
        // Numbered from the bookings the hands listed, never from her line's words (review-53 MUST 4).
        XCTAssertEqual(choices.element(boundBy: 0).label, "Choice 1")
        screenshot(app, "errand-needs-you")
    }

    func testDoneShowsItsLine() {
        let app = launch(["-AmikaUITestErrandsOn", "-AmikaUITestErrand", "done"])
        XCTAssertEqual(stage(app), "Done")
        XCTAssertTrue(app.staticTexts["errandLine"].firstMatch.waitForExistence(timeout: 600), "no line")
        screenshot(app, "errand-done")
    }

    func testBlockedShowsWhy() {
        let app = launch(["-AmikaUITestErrandsOn", "-AmikaUITestErrand", "blocked"])
        XCTAssertEqual(stage(app), "Couldn't do it")
        XCTAssertTrue(app.staticTexts["errandLine"].firstMatch.waitForExistence(timeout: 600), "no line")
        screenshot(app, "errand-blocked")
    }

    /// Errands are off until the person turns them on: the screen says what is kept, and there is no Errand button.
    func testErrandsAreOffUntilTurnedOn() {
        let app = launch(["-AmikaUITestErrand", "done"])
        XCTAssertTrue(app.staticTexts["errandConsent"].firstMatch.waitForExistence(timeout: 600), "no consent line")
        XCTAssertFalse(app.buttons["errandButton"].firstMatch.exists, "an Errand button before errands were turned on")
        screenshot(app, "errand-consent")
    }
}
