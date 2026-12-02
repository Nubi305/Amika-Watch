// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// docs/V15_DESIGN.md section 3: the Sparks board has four columns. Seeded data: `-AmikaUITest` (no Bridge).
final class SparksUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testSparksBoardShowsTheFourColumns() {
        let app = launch()
        let open = app.buttons["sparksButton"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        screenshot(app, "home-helpers")
        open.tap()
        for state in ["running", "waiting", "done", "failed"] {
            let column = app.staticTexts["column-\(state)"]
            if !column.waitForExistence(timeout: 3) { app.swipeUp() }
            XCTAssertTrue(column.exists, "missing column \(state)")
        }
        screenshot(app, "sparks-board")
    }

    func testApprovalsInboxApproves() {
        let app = launch()
        let open = app.buttons["approvalsButton"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        open.tap()
        let approve = app.buttons["approve-oc-ui1"]
        XCTAssertTrue(approve.waitForExistence(timeout: 5))
        screenshot(app, "approvals")
        approve.tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: approve)
        waitForExpectations(timeout: 5)
    }
}
