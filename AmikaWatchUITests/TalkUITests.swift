// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 17.11: "Open Watch app, tap Talk, verify Listening state appears." Spec 19.5: screenshots.
/// One launch for the whole walk-through: relaunching the watchOS simulator app between tests was flaky on CI
/// ("Application ... does not have a process ID").
final class TalkUITests: XCTestCase {
    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testWatchWalkThrough() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]  // skips the real mic and the iPhone link
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        screenshot(app, "home")

        for (label, name) in [("Look, double-tap to let Amika see", "look"), ("Settings", "settings")] {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 10), "missing \(label)")
            button.tap()
            screenshot(app, name)
            app.navigationBars.buttons.firstMatch.tap()
        }

        app.buttons["Talk, double-tap to talk to Amika"].firstMatch.tap()
        let talk = app.buttons["talkButton"]
        XCTAssertTrue(talk.waitForExistence(timeout: 10))
        talk.tap()
        XCTAssertTrue(app.staticTexts["Listening..."].waitForExistence(timeout: 5))
        screenshot(app, "talk-listening")

        AlwaysListeningSteps.run(app, test: self)
    }
}
