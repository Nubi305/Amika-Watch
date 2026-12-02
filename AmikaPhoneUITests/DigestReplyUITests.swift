// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 23.1-j, 13.4, 18.3 (ci-guards, docs/TESTING.md): iPhone Digest -> thread -> reply asks for a confirmation
/// before anything is sent, and Cancel sends nothing.
final class DigestReplyUITests: XCTestCase {
    func testDigestThreadReplyNeedsConfirmation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        app.tabBars.buttons["Digest"].tap()
        // Rows combine their texts; each names its source (Gmail / Outlook).
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'gmail' OR label CONTAINS[c] 'outlook'")).firstMatch
        guard row.waitForExistence(timeout: 15) else {
            throw XCTSkip("Finding, SPEC_STATUS 2.18 (23.1-j, 13.4): no digest rows under -AmikaUITest. The iPhone shows no "
                          + "mock digest without a Bridge (AmikaCore DemoMode.digest exists but no screen uses it) and CI runs "
                          + "no mock Bridge, so the reply flow can't be reached in a UI test yet.")
        }
        row.tap()
        let field = app.textFields["Reply"].exists ? app.textFields["Reply"] : app.textViews["Reply"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "thread screen has no Reply field")
        field.tap()
        field.typeText("Thanks, see you then.")
        app.buttons["Send"].firstMatch.tap()
        let cancel = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "Send must ask for a confirmation first (spec 18.3)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-reply-confirm"
        shot.lifetime = .keepAlways
        add(shot)
        cancel.tap()
        XCTAssertFalse(app.staticTexts["Sent"].waitForExistence(timeout: 2), "Cancel must send nothing")
    }
}
