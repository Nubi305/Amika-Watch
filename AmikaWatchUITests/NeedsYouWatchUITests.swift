// Runs on the macOS CI runner (.github/workflows/ci.yml, the apple-watch job); not compiled in the Linux container.
import XCTest

/// Needs you on the Watch (docs/NEEDS_YOU.md): Home's row opens the list, one item of each kind with the answers that
/// fit a wrist, and the approval item opens its card again. Made-up items only: `-AmikaUITestNeedsYou`
/// (NeedsYouWatchModel's seed) with `-AmikaUITestApprovals` (the approvals the card reads), no iPhone. One launch, as
/// the other Watch suites: relaunching the watchOS simulator app was flaky on CI.
///
/// ci-green: lead runs 50223094197 and 50387419750 spent about 30 minutes in this test before its list screenshot and
/// the step hit its 55-minute limit before the test ended. Each Crown step re-reads the app's tree, and a search that
/// does not find its element turns the Crown 60 times. So this test looks only for the answer buttons, in the order
/// the list shows them (each a few steps below the last), and never for an item's row by its identifier: a SwiftUI
/// List row on watchOS need not carry the identifier of the stack inside it (not measured on its own; the logs of
/// those runs were cut by a buffered filter). Each item's kind is still checked: by its own answers (an approval
/// offers Open, never Approve; a reminder Done and Later; the other two Dismiss and Open on iPhone), all of them
/// `-<item id>` buttons the view builds from the item's kind (NeedsYouWristItem.answers). NEEDS-YOU lines say how
/// long each part took.
final class NeedsYouWatchUITests: XCTestCase {
    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private let started = Date()
    private func mark(_ what: String) {
        print(String(format: "NEEDS-YOU %@ at %.1f s", what, Date().timeIntervalSince(started)))
    }

    /// The one hittable element with this identifier: Home keeps its own approval cover under this pushed screen, so
    /// a reopened card is in the tree twice and `firstMatch` can be Home's, which nothing can tap.
    private func hittable(_ query: XCUIElementQuery, _ id: String) -> XCUIElement? {
        query.matching(identifier: id).allElementsBoundByIndex.first { $0.exists && $0.isHittable }
    }

    func testTheListShowsEachKindAndReopensTheApprovalCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestApprovals", "-AmikaUITestNeedsYou"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 600))
        mark("launched")
        XCTAssertFalse(app.descendants(matching: .any)["approvalHold"].firstMatch.exists, "a card covers Home at launch")

        // Home's row, below her face: reached with the Crown (CrownScroll), then the list.
        let row = app.descendants(matching: .any)["needsYouRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 600) && CrownScroll.reach(row), "the Needs you row cannot be tapped")
        row.tap()
        mark("list opened")

        // Each item by its answers, top to bottom as the list orders them (NeedsYouWatchModel's seed), so each search
        // starts just above what it looks for. An approval is never approved from the list: only its card's ring.
        let first = app.buttons["dismiss-didNotKnow:ui-t2"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 600), "the list shows no answers")
        let wrist: [String] = ["dismiss-didNotKnow:ui-t2", "openOnPhone-didNotKnow:ui-t2", "dismiss-couldNot:ui-t1",
                               "openOnPhone-couldNot:ui-t1", "done-reminder:ui-b1:1", "later-inAnHour-reminder:ui-b1:1",
                               "reopen-approval:oc-ui1"]
        for id in wrist {
            XCTAssertTrue(CrownScroll.reach(app.buttons[id].firstMatch), "no \(id)")
            mark("reached \(id)")
        }
        XCTAssertFalse(app.buttons["approve-approval:oc-ui1"].exists, "an approval offers Approve from the list")
        screenshot(app, "needs-you-list")

        // Done takes the reminder off (it is a little above the approval's Open, which is in sight).
        let done = app.buttons["done-reminder:ui-b1:1"].firstMatch
        XCTAssertTrue(CrownScroll.reach(done, up: true))
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 600), "Done left the reminder listed")
        mark("done tapped")

        // The approval item opens its card again, over this pushed screen.
        let reopen = app.buttons["reopen-approval:oc-ui1"].firstMatch
        XCTAssertTrue(CrownScroll.reach(reopen))
        reopen.tap()
        XCTAssertTrue(app.staticTexts["Let Amika run gmail send_email?"].firstMatch.waitForExistence(timeout: 600),
                      "the card did not open again")
        mark("card reopened")
        XCTAssertNotNil(hittable(app.descendants(matching: .any), "approvalHold"), "the reopened card has no ring in sight")
        screenshot(app, "needs-you-card")
        guard let deny = hittable(app.buttons, "approvalDeny") else {
            return XCTFail("the reopened card's x is not in sight")
        }
        deny.tap()
        XCTAssertTrue(app.descendants(matching: .any)["approvalHold"].firstMatch.waitForNonExistence(timeout: 600),
                      "x did not close the card")
        mark("card closed")
    }
}
