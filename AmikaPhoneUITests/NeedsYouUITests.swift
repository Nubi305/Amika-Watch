// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Needs you (docs/NEEDS_YOU.md): the list with one item of each kind, the Home row absent at 0, and an approval
/// answered in the list. Made-up items only: `-AmikaUITestNeedsYou` (PhoneNeedsYou.seed) with `-AmikaUITest`'s
/// seeded approvals (SparksModel.seed: oc-ui1, oj-hermes-j-ok-ap1), no Bridge.
final class NeedsYouUITests: XCTestCase {
    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + extra
        app.launch()
        return app
    }

    /// Home's row, scrolled into reach (it sits below her page), then the list.
    private func openList(_ app: XCUIApplication) {
        let row = app.buttons["approvalsButton"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the Needs you row is missing")
        for _ in 0..<6 where !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(app.navigationBars["Needs you"].waitForExistence(timeout: 5))
    }

    /// A button in the list, scrolled to: the seeded approvals (dated 1 December) sort below the newer items, and a
    /// row below the fold is not in the tree (Compile 49053342535).
    private func reach(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let button = app.buttons[id]
        let list = app.collectionViews.firstMatch
        for _ in 0..<8 where !(button.exists && button.isHittable) { (list.exists ? list : app).swipeUp() }
        return button
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// (a) One item of each kind, each with its answers, and the screen passes the audit at the default size.
    func testTheListShowsOneOfEachKindAndPassesTheAudit() throws {
        let app = launch(["-AmikaUITestNeedsYou"])
        openList(app)
        for kind in ["reminderFired", "couldNot", "didNotKnow", "approval"] {
            XCTAssertTrue(app.descendants(matching: .any)["needsYou-\(kind)"].firstMatch.waitForExistence(timeout: 5),
                          "no \(kind) item")
        }
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'done-reminder:'")).count, 1)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'later-'")).count, 4)  // in 10 minutes, in 1 hour, this evening, tomorrow morning
        XCTAssertTrue(app.buttons["tryAgain-couldNot:ui-t1"].exists)
        XCTAssertTrue(app.buttons["tellHer-didNotKnow:ui-t2"].exists)
        XCTAssertTrue(app.buttons["dismiss-didNotKnow:ui-t2"].exists)  // every item can be taken away by a tap
        screenshot(app, "needs-you")
        AuditRules.settle(app)
        // A sheet over the tab bar, so the under-the-tab-bar rule (D-25) is off, as on the Journal sheet.
        try app.performAccessibilityAudit { issue in
            AuditRules.handle(issue, prefix: "AUDIT", screen: "NeedsYou", tabBar: .zero)
        }
    }

    /// (b) Nothing waits: no row on Home at all.
    func testTheHomeRowIsAbsentAtZero() {
        let app = launch(["-AmikaUITestNeedsYouEmpty"])
        let sparks = app.buttons["sparksButton"]  // the helpers row is there, so Home has loaded below her page
        XCTAssertTrue(sparks.waitForExistence(timeout: 10))
        for _ in 0..<6 where !sparks.isHittable { app.swipeUp() }
        XCTAssertFalse(app.buttons["approvalsButton"].exists, "a Needs you row with nothing waiting")
        screenshot(app, "needs-you-zero")
    }

    /// (c) Approve and Deny go through the approvals' own call (SparksModel.decide) and take the item off; the
    /// expired one offers neither, only Dismiss, and dismissing it decides nothing (the others stay as they were).
    func testAnApprovalIsAnsweredInTheListAndAnExpiredOneSendsNothing() {
        let app = launch(["-AmikaUITestNeedsYou"])
        openList(app)
        let dismiss = reach(app, "dismiss-oc-ui-old")
        XCTAssertTrue(dismiss.exists, "the expired approval is not listed")
        XCTAssertFalse(app.buttons["approve-oc-ui-old"].exists, "an expired approval offers Approve")
        XCTAssertFalse(app.buttons["deny-oc-ui-old"].exists, "an expired approval offers Deny")
        XCTAssertTrue(app.staticTexts["Expired. Not done."].exists)
        dismiss.tap()
        XCTAssertTrue(dismiss.waitForNonExistence(timeout: 5))
        let approve = reach(app, "approve-oc-ui1")
        let deny = reach(app, "deny-oj-hermes-j-ok-ap1")
        XCTAssertTrue(approve.exists && deny.exists, "dismissing the expired one changed another")
        XCTAssertTrue(app.buttons["deny-oc-ui1"].exists && app.buttons["approve-oj-hermes-j-ok-ap1"].exists)
        approve.tap()
        XCTAssertTrue(approve.waitForNonExistence(timeout: 5), "approved item still listed")
        XCTAssertTrue(reach(app, "deny-oj-hermes-j-ok-ap1").exists, "approving one took the other")
        deny.tap()
        XCTAssertTrue(deny.waitForNonExistence(timeout: 5), "denied item still listed")
        screenshot(app, "needs-you-approvals")
    }
}
