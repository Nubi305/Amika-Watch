// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 23.1-j, 13.4, 18.3 (ci-guards, docs/TESTING.md): on the Watch, Digest -> thread -> Send asks "Send reply to
/// ...?", and Yes hands the reply to the iPhone link (queued here: no iPhone in a UI test).
final class WatchReplyUITests: XCTestCase {
    func testThreadOpenAndSend() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let digest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Digest'")).firstMatch
        XCTAssertTrue(digest.waitForExistence(timeout: 10), "missing Digest on Home")
        digest.tap()
        let row = app.buttons.matching(NSPredicate(
            format: "(label CONTAINS[c] 'needs reply' OR label CONTAINS[c] 'waiting') AND NOT (label BEGINSWITH[c] 'Show')")).firstMatch
        guard row.waitForExistence(timeout: 10) else {
            throw XCTSkip("Finding, SPEC_STATUS 2.18 (23.1-j, 13.4): no digest rows on the Watch under -AmikaUITest. The Watch "
                          + "gets its digest only from the iPhone (transferUserInfo) and a UI test has no iPhone, so opening a "
                          + "thread needs a seeded digest (a DEBUG -AmikaSeedDigest seam, for the lead to decide).")
        }
        row.tap()
        // The suggested reply is the one button in the thread's scroll view besides Send.
        XCTAssertTrue(app.textFields["Dictate Reply"].firstMatch.waitForExistence(timeout: 5), "thread has no reply field")
        let suggestion = app.scrollViews.firstMatch.buttons.matching(NSPredicate(format: "label != 'Send'")).firstMatch
        if suggestion.exists { suggestion.tap() }
        let send = app.buttons["Send"].firstMatch
        for _ in 0..<4 where !(send.exists && send.isHittable) { app.swipeUp() }
        XCTAssertTrue(send.exists, "thread screen has no Send")
        guard send.isEnabled else {
            throw XCTSkip("Not measured: the thread has no suggested reply, and dictation can't be typed on a watchOS simulator.")
        }
        send.tap()
        let yes = app.buttons["Yes"].firstMatch
        XCTAssertTrue(yes.waitForExistence(timeout: 5), "Send must ask for a Yes first (spec 18.3)")
        yes.tap()
        let queued = app.staticTexts["Queued - will send when iPhone connects"].firstMatch
        XCTAssertTrue(queued.waitForExistence(timeout: 5), "the reply must be sent or visibly queued, never dropped")
    }
}
