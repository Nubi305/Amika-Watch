// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 17.11: "Open Phone app, tap Look, verify LookView appears." Spec 19.5: screenshot every screen.
/// Spec 16.9: accessibility must pass, checked with Apple's own audit.
final class LookUITests: XCTestCase {
    private let tabs = ["Amika", "Chat", "Digest", "Camera", "Settings"]

    func testCameraTabShowsLookNow() {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Camera"].tap()
        XCTAssertTrue(app.buttons["lookNowButton"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Amika hasn't looked yet - Tap Look Now"].exists)
    }

    func testAllFiveScreensExistAndAreScreenshotted() {
        let app = XCUIApplication()
        app.launch()
        for tab in tabs {
            let button = app.tabBars.buttons[tab]
            XCTAssertTrue(button.exists, "missing tab \(tab)")
            button.tap()
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "phone-\(tab.lowercased())"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    func testAccessibilityAuditOnEveryScreen() throws {
        let app = XCUIApplication()
        app.launch()
        for tab in tabs {
            app.tabBars.buttons[tab].tap()
            AuditRules.settle(app)
            let tabBar = AuditRules.tabBarFrame(app)
            add(AuditRules.evidence(app, "light-\(tab.lowercased())"))
            // Shared rules (AuditRules.swift): every issue printed; only D-46 and D-25 are skipped, and logged.
            try app.performAccessibilityAudit { issue in
                AuditRules.handle(issue, prefix: "AUDIT", screen: tab, tabBar: tabBar)
            }
            if let shot = AuditRules.describeElementless(app, prefix: "AUDIT", screen: tab) { add(shot) }
            if let shot = AuditRules.straddleRecheck(app, prefix: "AUDIT", screen: tab, tabBar: tabBar) { add(shot) }  // the lead's measurement
        }
    }
}
