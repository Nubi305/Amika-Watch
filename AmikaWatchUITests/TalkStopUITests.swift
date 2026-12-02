// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 13.10, 4.6, 23.1-j (ci-guards, docs/TESTING.md): Talk -> Listening -> Stop ends the turn ("Tap to Talk"
/// again) and Back returns to Home with Talk still there.
final class TalkStopUITests: XCTestCase {
    func testTalkStopThenHome() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]  // no real mic, no iPhone link
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let homeTalk = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        XCTAssertTrue(homeTalk.waitForExistence(timeout: 10))
        homeTalk.tap()
        let talk = app.buttons["talkButton"]
        XCTAssertTrue(talk.waitForExistence(timeout: 10))
        talk.tap()
        let state = app.staticTexts["talkStateLabel"]
        XCTAssertTrue(app.staticTexts["Listening..."].waitForExistence(timeout: 5))
        let stop = app.buttons["Stop"].firstMatch
        XCTAssertTrue(stop.exists, "Talk must show Stop while listening")
        stop.tap()
        let idle = expectation(for: NSPredicate(format: "label == %@", "Tap to Talk"), evaluatedWith: state)
        wait(for: [idle], timeout: 5)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-talk-stopped"
        shot.lifetime = .keepAlways
        add(shot)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Settings"].firstMatch.waitForExistence(timeout: 5), "Back from Talk must land on Home")
        XCTAssertTrue(homeTalk.exists)
    }
}
