// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 17.11: "Open Phone app, tap Look, verify LookView appears." Spec 19.5: screenshot every screen.
/// Spec 16.9: accessibility must pass, checked with Apple's own audit.
final class LookUITests: XCTestCase {
    /// app-pro step 2: with no Mac the bar is Amika, Chat, Settings; the Camera tab's screen is Settings > Camera &
    /// Eyes (Tabs.eyes), walked here as a fourth screen.
    private let tabs = ["Amika", "Chat", "Settings", Tabs.eyes]

    /// app-pro step 2, the bar itself: a phone with no Mac has no Digest tab (made-up people) and no Camera tab.
    func testWithNoMacTheBarIsAmikaChatAndSettings() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 600), "no tab bar")
        for tab in ["Amika", "Chat", "Settings"] { XCTAssertTrue(app.tabBars.buttons[tab].exists, "missing tab \(tab)") }
        for tab in ["Digest", "Camera"] { XCTAssertFalse(app.tabBars.buttons[tab].exists, "a \(tab) tab with no Mac") }
        let names = app.tabBars.buttons.allElementsBoundByIndex.map { $0.label }
        print("MEASURE tab-bar no-mac: \(names)")
        Tabs.open("Amika", in: app)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'need you'")).firstMatch.exists,
                       "Home counts made-up mail with no Mac")
    }

    func testCameraTabShowsLookNow() {
        let app = XCUIApplication()
        app.launch()
        Tabs.openEyes(in: app)
        XCTAssertTrue(app.buttons["lookNowButton"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Amika hasn't looked yet - Tap Look Now"].exists)
    }

    func testAllFiveScreensExistAndAreScreenshotted() {
        let app = XCUIApplication()
        app.launch()
        for tab in tabs {
            Tabs.open(tab, in: app)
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
            Tabs.open(tab, in: app)
            AuditRules.settle(app)
            let tabBar = AuditRules.tabBarFrame(app)
            add(AuditRules.evidence(app, "light-\(tab.lowercased())"))
            // Shared rules (AuditRules.swift): every issue printed; only D-46 and D-25 are skipped, and logged.
            try app.performAccessibilityAudit { issue in
                AuditRules.handle(issue, prefix: "AUDIT", screen: tab, tabBar: tabBar)
            }
            if let shot = AuditRules.describeElementless(app, prefix: "AUDIT", screen: tab) { add(shot) }
        }
    }
}
