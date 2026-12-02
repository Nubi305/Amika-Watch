// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Always Listening (D-007): after Start, the Watch says it is listening for the wake phrase. In -AmikaUITest mode
/// there is no real mic and no iPhone; -AmikaUITestListening turns the synced switch on.
final class ListeningUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestListening"]
        app.launch()
        return app
    }

    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testStartShowsListeningForTheWakePhrase() {
        let app = launch()
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        let row = app.buttons["alwaysListeningRow"].firstMatch
        _ = row.waitForExistence(timeout: 3)
        scrollTo(row, in: app)
        XCTAssertTrue(row.exists, "missing Always Listening row")
        row.tap()
        let start = app.buttons["startListeningButton"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        screenshot(app, "listening-armed")
        start.tap()
        let status = app.staticTexts["listeningStatus"].firstMatch
        let heard = expectation(for: NSPredicate(format: "label == %@", "Listening for \"Hey Amika\""), evaluatedWith: status)
        wait(for: [heard], timeout: 5)
        XCTAssertTrue(app.buttons["stopListeningButton"].firstMatch.exists)
        screenshot(app, "listening-on")
    }
}
