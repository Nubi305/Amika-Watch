// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// Crisis care (D-31, docs/CRISIS.md): a made-up flagged reply is seeded (no iPhone, no guard model); the card must show
// under her reply on Home and pass Apple's accessibility audit. One launch only (relaunching the watchOS simulator app
// was flaky on CI, see TalkUITests).
import XCTest

final class CrisisUITests: XCTestCase {
    func testCrisisCardShowsUnderHerReplyAndPassesTheAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisis"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        XCTAssertTrue(app.staticTexts["I'm glad you told me. I'm here with you."].waitForExistence(timeout: 10), "her reply")
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        for _ in 0..<4 where !card.exists { app.swipeUp() }
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the crisis card must show under her reply on the Watch")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-crisis-card"
        shot.lifetime = .keepAlways
        add(shot)
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-CRISIS [watch home] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    /// watch-alone: a crisis line typed with no iPhone: the card comes from the Watch's own read of it (the phrases here:
    /// the simulator has no file from an iPhone).
    func testCrisisCardShowsForATypedTurnWithNoIPhone() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestAlone"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        for _ in 0..<4 where !card.waitForExistence(timeout: 5) { app.swipeUp() }
        XCTAssertTrue(card.waitForExistence(timeout: 30), "no crisis card with no iPhone")
    }
}
