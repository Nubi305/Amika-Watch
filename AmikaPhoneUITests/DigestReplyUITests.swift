// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 23.1-j, 13.4, 18.3, 16.2 (ci-guards, docs/TESTING.md): iPhone Digest -> thread -> Send asks for a confirmation
/// first; Cancel sends nothing; "Send Reply" on a Demo Mode thread sends nothing either and says so. Under -AmikaUITest
/// there is no Bridge key, so the app is in Demo Mode and shows AmikaCore's Demo digest (made-up people).
final class DigestReplyUITests: XCTestCase {
    func testDigestThreadReplyNeedsConfirmation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestDigestTab"]  // app-pro step 2: no Digest tab with no Mac
        app.launch()
        app.tabBars.buttons["Digest"].tap()
        // Rows combine their texts, starting with the sender (AmikaCore DemoMode.digest: Sarah Lee, needs reply).
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sarah Lee'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "Demo Mode must show the mock digest (spec 16.2)")
        row.tap()
        let field = app.descendants(matching: .any)["replyField"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "thread screen has no Reply field")
        field.tap()
        field.typeText("Thanks, see you then.")
        let send = app.buttons["replySendButton"].firstMatch
        XCTAssertTrue(send.isEnabled, "Send stays disabled with a draft")
        send.tap()
        let cancel = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "Send must ask for a confirmation first (spec 18.3)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-reply-confirm"
        shot.lifetime = .keepAlways
        add(shot)
        cancel.tap()
        let status = app.descendants(matching: .any)["replyStatus"].firstMatch
        XCTAssertFalse(status.waitForExistence(timeout: 2), "Cancel must send nothing")
        send.tap()
        let confirm = app.buttons["Send Reply"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "the confirmation has no Send Reply")
        confirm.tap()
        XCTAssertTrue(status.waitForExistence(timeout: 10), "no reply status after Send Reply")
        XCTAssertEqual(status.label, "Demo Mode - nothing was sent", "a Demo thread must never reach the Bridge (spec 16.2)")
    }
}
