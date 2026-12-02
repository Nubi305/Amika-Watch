// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Steal list #3/#27 (docs/V15_DESIGN.md section 2): the approval card is on screen with a pending approval; a tap
/// does nothing, a 0.8 s hold approves, tap x denies. Seeded data: `-AmikaUITestApprovals` (two approvals, no iPhone).
/// One launch for the whole walk-through. Named to sort after TalkUITests: the first launch on a cold watchOS
/// simulator timed out on CI.
final class WatchApprovalUITests: XCTestCase {
    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testApprovalCardWalkThrough() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestApprovals"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 90))

        let first = app.staticTexts["Let Amika run gmail send_email?"]
        XCTAssertTrue(first.waitForExistence(timeout: 15), "the approval card is not on screen")
        let hold = app.descendants(matching: .any)["approvalHold"].firstMatch
        XCTAssertTrue(hold.exists)
        screenshot(app, "approval-card")

        hold.tap()  // a short press must not approve
        XCTAssertTrue(first.waitForExistence(timeout: 2), "a tap approved")

        hold.press(forDuration: 1.5)
        XCTAssertTrue(first.waitForNonExistence(timeout: 10), "the hold did not approve")

        let second = app.staticTexts["hermes asks: OK to go on?"]
        XCTAssertTrue(second.waitForExistence(timeout: 10), "the next approval did not appear")
        screenshot(app, "approval-next")
        app.buttons["approvalDeny"].firstMatch.tap()
        XCTAssertTrue(second.waitForNonExistence(timeout: 10), "x did not deny")
        screenshot(app, "approval-done")
    }
}
