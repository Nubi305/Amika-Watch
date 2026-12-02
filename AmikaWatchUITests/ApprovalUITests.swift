// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Steal list #3/#27 (docs/V15_DESIGN.md section 2): the approval card is on screen with a pending approval, and a
/// 0.8 s hold approves it. Seeded data: `-AmikaUITestApprovals` (no iPhone needed).
final class ApprovalUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestApprovals"]
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testApprovalCardIsVisibleAndHoldApproves() {
        let app = launch()
        let hold = app.descendants(matching: .any)["approvalHold"]
        XCTAssertTrue(hold.waitForExistence(timeout: 5), "the approval card is not on screen")
        XCTAssertTrue(app.staticTexts["Let Amika run gmail send_email?"].exists)
        screenshot(app, "approval-card")
        hold.press(forDuration: 1.5)
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: hold)
        waitForExpectations(timeout: 5)
        screenshot(app, "approval-approved")
    }

    func testShortPressDoesNotApprove() {
        let app = launch()
        let hold = app.descendants(matching: .any)["approvalHold"]
        XCTAssertTrue(hold.waitForExistence(timeout: 5))
        hold.tap()
        XCTAssertTrue(hold.waitForExistence(timeout: 1), "a tap must not approve")
    }

    func testTapXDenies() {
        let app = launch()
        let deny = app.buttons["approvalDeny"]
        XCTAssertTrue(deny.waitForExistence(timeout: 5))
        deny.tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.descendants(matching: .any)["approvalHold"])
        waitForExpectations(timeout: 5)
    }
}
