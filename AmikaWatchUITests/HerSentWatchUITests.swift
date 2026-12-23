// Runs on the macOS CI runner (.github/workflows/ci.yml, the apple-watch job); not compiled in the Linux container.
import XCTest

/// her-messages step 4 on the Watch (docs/briefs/her-messages.md): Home's "She sent" row opens her log, newest first,
/// and one tap pauses her (and resumes her). Made-up lines only: `-AmikaUITestHerSent` (HerSentWatchModel's seed), no
/// iPhone. One launch, as the other Watch suites.
final class HerSentWatchUITests: XCTestCase {
    func testSheSentListsHerMessagesAndOneTapPausesHer() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestHerSent"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 90))

        let row = app.descendants(matching: .any)["herSentRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "no She sent row on Home")
        XCTAssertTrue(CrownScroll.reach(row), "the She sent row cannot be tapped")
        row.tap()

        let pause = app.buttons["herSentPause"].firstMatch
        XCTAssertTrue(pause.waitForExistence(timeout: 10), "no pause button")
        XCTAssertTrue(app.staticTexts["Sam Rivera"].firstMatch.waitForExistence(timeout: 10)
                      || CrownScroll.reach(app.staticTexts["Sam Rivera"].firstMatch), "her newest line is not listed")
        XCTAssertEqual(pause.label, "Pause Her")
        pause.tap()
        XCTAssertTrue(app.buttons["Resume Her"].firstMatch.waitForExistence(timeout: 5), "one tap did not pause her")
        app.buttons["Resume Her"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Pause Her"].firstMatch.waitForExistence(timeout: 5), "one tap did not resume her")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-her-sent"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
