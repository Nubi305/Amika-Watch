// Runs on the macOS CI runner (.github/workflows/ci.yml, the apple-watch job); not compiled in the Linux container.
import XCTest

/// Needs you on the Watch (docs/NEEDS_YOU.md): Home's row opens the list, one item of each kind with the answers that
/// fit a wrist, and the approval item opens its card again. Made-up items only: `-AmikaUITestNeedsYou`
/// (NeedsYouWatchModel's seed) with `-AmikaUITestApprovals` (the approvals the card reads), no iPhone. One launch, as
/// the other Watch suites: relaunching the watchOS simulator app was flaky on CI.
final class NeedsYouWatchUITests: XCTestCase {
    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTheListShowsEachKindAndReopensTheApprovalCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestApprovals", "-AmikaUITestNeedsYou"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 90))
        XCTAssertFalse(app.descendants(matching: .any)["approvalHold"].firstMatch.exists, "a card covers Home at launch")

        // Home's row, below her face: reached with the Crown (CrownScroll), then the list.
        let row = app.descendants(matching: .any)["needsYouRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "no Needs you row on Home")
        XCTAssertTrue(CrownScroll.reach(row), "the Needs you row cannot be tapped")
        row.tap()

        for kind in ["didNotKnow", "couldNot", "reminderFired", "approval"] {
            let item = app.descendants(matching: .any)["needsYouWatch-\(kind)"].firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 10) || CrownScroll.reach(item), "no \(kind) item")
        }
        let wrist: [String] = ["dismiss-didNotKnow:ui-t2", "openOnPhone-didNotKnow:ui-t2", "dismiss-couldNot:ui-t1",
                               "openOnPhone-couldNot:ui-t1", "done-reminder:ui-b1:1", "later-inAnHour-reminder:ui-b1:1",
                               "reopen-approval:oc-ui1"]
        for id in wrist {
            XCTAssertTrue(CrownScroll.reach(app.buttons[id].firstMatch), "no \(id)")
        }
        // An approval is never approved from the list: only its card's ring does that.
        XCTAssertFalse(app.buttons["approve-approval:oc-ui1"].exists)
        screenshot(app, "needs-you-list")

        // Done takes the reminder off.
        let done = app.buttons["done-reminder:ui-b1:1"].firstMatch
        XCTAssertTrue(CrownScroll.reach(done))
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "Done left the reminder listed")

        // The approval item opens its card again, over this pushed screen.
        let reopen = app.buttons["reopen-approval:oc-ui1"].firstMatch
        XCTAssertTrue(CrownScroll.reach(reopen))
        reopen.tap()
        XCTAssertTrue(app.staticTexts["Let Amika run gmail send_email?"].firstMatch.waitForExistence(timeout: 10),
                      "the card did not open again")
        XCTAssertTrue(app.descendants(matching: .any)["approvalHold"].firstMatch.exists, "the reopened card has no ring")
        screenshot(app, "needs-you-card")
        app.buttons["approvalDeny"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["approvalHold"].firstMatch.waitForNonExistence(timeout: 10),
                      "Deny did not close the card")
    }
}
