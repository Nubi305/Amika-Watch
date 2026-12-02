// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Always Listening (D-007), run at the end of the one-launch Watch walk-through: Settings > Always Listening >
/// Start listening shows 'Listening for "Hey Amika"'. In -AmikaUITest mode there is no real mic and no iPhone.
enum AlwaysListeningSteps {
    @MainActor
    static func run(_ app: XCUIApplication, test: XCTestCase) {
        // Back to Home from the Talk screen.
        for _ in 0..<3 where !app.buttons["Settings"].firstMatch.exists {
            let back = app.navigationBars.buttons.firstMatch
            if back.exists { back.tap() } else { break }
        }
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 10), "missing Settings on Home")
        settings.tap()
        let row = app.buttons["alwaysListeningRow"].firstMatch
        _ = row.waitForExistence(timeout: 5)
        for _ in 0..<8 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.exists, "missing Always Listening row")
        row.tap()
        let start = app.buttons["startListeningButton"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10), "missing Start listening")
        attach(app, "listening-armed", test: test)
        start.tap()
        let status = app.staticTexts["listeningStatus"].firstMatch
        let listening = test.expectation(for: NSPredicate(format: "label == %@", "Listening for \"Hey Amika\""), evaluatedWith: status)
        test.wait(for: [listening], timeout: 10)
        XCTAssertTrue(app.buttons["stopListeningButton"].firstMatch.exists)
        attach(app, "listening-on", test: test)
    }

    @MainActor
    private static func attach(_ app: XCUIApplication, _ name: String, test: XCTestCase) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        test.add(shot)
    }
}
