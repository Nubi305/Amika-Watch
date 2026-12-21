// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 23.1-j, 13.4, 18.3 (ci-guards, docs/TESTING.md): on the Watch, Digest -> thread -> Send asks "Send reply to
/// ...?", and Send hands the reply to the iPhone link: queued here, as a UI test has no iPhone. The Watch gets its digest
/// only from the iPhone, so `-AmikaSeedDigest` (DEBUG builds) seeds AmikaCore's Demo digest (made-up people).
final class WatchReplyUITests: XCTestCase {
    @MainActor func testThreadOpenAndSend() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedDigest"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let digest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Digest'")).firstMatch
        XCTAssertTrue(digest.waitForExistence(timeout: 10), "missing Digest on Home")
        for _ in 0..<6 where !digest.isHittable { XCUIDevice.shared.rotateDigitalCrown(delta: 0.5) }
        digest.tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sarah Lee'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the seeded digest has no Sarah Lee row")
        row.tap()
        XCTAssertTrue(app.textFields["Dictate Reply"].firstMatch.waitForExistence(timeout: 5), "thread has no reply field")
        // The suggested reply (DemoMode.digest's "Yes, 7 works."): dictation can't be typed on a watchOS simulator.
        let suggestion = app.buttons["Yes, 7 works."].firstMatch
        for _ in 0..<4 where !(suggestion.exists && suggestion.isHittable) { app.swipeUp() }
        XCTAssertTrue(suggestion.exists, "the thread shows no suggested reply")
        suggestion.tap()
        let send = app.buttons["Send"].firstMatch
        for _ in 0..<4 where !(send.exists && send.isHittable) { app.swipeUp() }
        XCTAssertTrue(send.isEnabled, "Send stays disabled after the suggestion filled the draft")
        send.tap()
        // Spec 18.3 asks first; HIG 7 (watch-link step 7): its buttons are Send and Cancel, not Yes / No.
        let confirm = app.buttons["replyConfirmSend"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Send must ask first (spec 18.3)")
        XCTAssertEqual(confirm.label, "Send")
        XCTAssertEqual(app.buttons["replyConfirmCancel"].firstMatch.label, "Cancel")
        confirm.tap()
        let status = app.descendants(matching: .any)["replyStatus"].firstMatch
        for _ in 0..<4 where !(status.exists && status.isHittable) { app.swipeUp() }
        XCTAssertTrue(status.waitForExistence(timeout: 5), "the reply must be sent or visibly queued, never dropped")
        XCTAssertEqual(status.label, "Queued - will send when iPhone connects")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-reply-queued"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
