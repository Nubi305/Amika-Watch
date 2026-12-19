// Runs on the macOS CI runner (.github/workflows/ci.yml, the apple-watch job); not compiled in the Linux container.
import XCTest

/// Needs you on the Watch (docs/NEEDS_YOU.md): Home's row opens the list, one item of each kind with the answers that
/// fit a wrist, and the approval item opens its card again. Made-up items only: `-AmikaUITestNeedsYou`
/// (NeedsYouWatchModel's seed) with `-AmikaUITestApprovals` (the approvals the card reads), no iPhone. One launch, as
/// the other Watch suites: relaunching the watchOS simulator app was flaky on CI.
///
/// ci-green: lead runs 50223094197 and 50387419750 spent about 30 minutes in this test before its list screenshot, and
/// the step hit its 55-minute limit. ci-green run 50428334251 (NEEDS-YOU lines) showed why: the first item's answers
/// were found at once, but for each answer further down, CrownScroll turned the Crown its full 60 steps (about 345 s
/// each) without making it hittable, while a plain `tap()` on the same buttons right after worked in seconds (XCTest
/// scrolls a button into view itself). So the answers are checked by existence, and tapped. Whether the Crown scrolls
/// this pushed list at all in the simulator is not known; Home's row is still reached with it. Each item's kind is
/// checked by its own answers (an approval offers Open, never Approve; a reminder Done and Later; the other two
/// Dismiss and Open on iPhone), all `-<item id>` buttons the view builds from the item's kind
/// (NeedsYouWristItem.answers). NEEDS-YOU lines say how long each part took.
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

        // Each item by its answers, as the list orders them (NeedsYouWatchModel's seed). An approval is never approved
        // from the list: only its card's ring.
        let wrist: [String] = ["dismiss-didNotKnow:ui-t2", "openOnPhone-didNotKnow:ui-t2", "dismiss-couldNot:ui-t1",
                               "openOnPhone-couldNot:ui-t1", "done-reminder:ui-b1:1", "later-inAnHour-reminder:ui-b1:1",
                               "reopen-approval:oc-ui1"]
        for id in wrist {
            XCTAssertTrue(app.buttons[id].firstMatch.waitForExistence(timeout: 600), "no \(id)")
            mark("found \(id)")
        }
        XCTAssertFalse(app.buttons["approve-approval:oc-ui1"].exists, "an approval offers Approve from the list")
        screenshot(app, "needs-you-list")

        // Done takes the reminder off (tap() brings it into view first).
        let done = app.buttons["done-reminder:ui-b1:1"].firstMatch
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 600), "Done left the reminder listed")
        mark("done tapped")

        // The approval item opens its card again, over this pushed screen.
        let reopen = app.buttons["reopen-approval:oc-ui1"].firstMatch
        XCTAssertTrue(reopen.waitForExistence(timeout: 600), "the approval's Open went with the reminder")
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
