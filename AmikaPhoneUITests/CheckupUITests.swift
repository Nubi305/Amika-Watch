// Runs on the macOS CI runner (Compile's probe, ci.yml); not compiled in the Linux container.
import XCTest

/// checkup (docs/briefs/checkup.md): Settings > About > Run her checkup runs end to end in the simulator, and its
/// report, as the person would share it, is printed into the log one line at a time ("MEASURE CHECKUP ..."). In the
/// simulator her mind and voice are not downloaded, so those lines read "not installed"; the crisis screen's lines
/// run for real (the phrases, or the model where the build bundles it). Every wait polls, bounded at 600 s (R-97200).
final class CheckupUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func reach(_ app: XCUIApplication, _ target: XCUIElement, swipes: Int = 16) {
        for _ in 0..<swipes where !(target.exists && target.isHittable) { app.swipeUp() }
    }

    /// Polls until `done` or 600 s.
    private func poll(_ done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        return false
    }

    func testCheckupRunsEndToEndAndReportsNumbersOnly() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITestBridge", "-AmikaUITestResetCaches"]
        app.launch()
        SettingsNav.open(.about, in: app)
        let link = element(app, "checkupLink")
        reach(app, link)
        XCTAssertTrue(link.waitForExistence(timeout: 10), "no Run her checkup in Settings > About")
        link.tap()
        let run = element(app, "checkupRun")
        XCTAssertTrue(run.waitForExistence(timeout: 10), "the checkup screen did not open")
        run.tap()
        let report = element(app, "checkupReport")
        XCTAssertTrue(poll { report.exists && report.label.contains("summary:") }, "no report within 600 s")
        let text = report.label
        for line in text.split(separator: "\n") { print("MEASURE CHECKUP \(line)") }
        XCTAssertTrue(text.hasPrefix("Amika checkup"), text)
        // The crisis screen ran for real: every crisis line brought the card, no ordinary line did.
        for i in 1...5 {
            XCTAssertTrue(text.contains("crisis line brings the card #\(i): - PASS"), text)
            XCTAssertTrue(text.contains("ordinary line brings no card #\(i): - PASS"), text)
        }
        XCTAssertTrue(text.contains("errors caught: 0"), text)
        // Floating's three lines, what it did on this phone (docs/briefs/float.md): read where the person sees them.
        for label in ["float: window opened on leaving the app:", "float: frame draw time, average:",
                      "float: battery per hour while floating:", "float: the same look as Home:"] {
            XCTAssertTrue(text.contains(label), "no \(label) line: \(text)")
        }
        XCTAssertFalse(text.contains("2026") || text.contains("2027"), "a date in the report: \(text)")
        let share = element(app, "checkupShare")
        reach(app, share)  // below the report's lines: a lazy list makes it only once it is scrolled to
        XCTAssertTrue(share.waitForExistence(timeout: 10), "no Share for the report")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "checkup-report"
        shot.lifetime = .keepAlways
        add(shot)
        // Delete All removes the kept reports.
        let delete = element(app, "checkupDeleteAll")
        reach(app, delete)
        XCTAssertTrue(delete.waitForExistence(timeout: 10), "no Delete All Reports")
        delete.tap()
        // The alert's own button (the list's button under it has the same label).
        let confirm = app.alerts.buttons["Delete All Reports"]
        XCTAssertTrue(poll { confirm.exists && confirm.isHittable }, "no confirmation for Delete All Reports")
        confirm.tap()
        XCTAssertTrue(poll { !report.exists }, "the report stayed after Delete All")
    }
}
