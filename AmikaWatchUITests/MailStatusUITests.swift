// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// mail-truth (docs/briefs/mail-truth.md, spec 16.6): an expired or revoked Gmail token shows "Gmail disconnected" on
/// the Watch's Digest screen, not "All caught up". `-AmikaUITestGmailDisconnected` (DEBUG builds) seeds a digest whose
/// source_status says gmail "disconnected", as the iPhone passes it on from the Bridge (AmikaCore DigestPush).
final class MailStatusUITests: XCTestCase {
    @MainActor func testGmailDisconnectedBadgeOnTheDigest() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestGmailDisconnected"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let digest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Digest'")).firstMatch
        XCTAssertTrue(digest.waitForExistence(timeout: 10), "missing Digest on Home")
        for _ in 0..<6 where !digest.isHittable { XCUIDevice.shared.rotateDigitalCrown(delta: 0.5) }
        digest.tap()
        let badge = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Gmail disconnected'")).firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 10), "the Digest screen shows no 'Gmail disconnected'")
        let caughtUp = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'All caught up'")).firstMatch
        XCTAssertFalse(caughtUp.exists, "an unread account must never read as 'All caught up'")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-gmail-disconnected"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
