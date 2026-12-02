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
            // Print every issue with its element, so the CI log says exactly what to fix (artifacts aren't readable).
            try app.performAccessibilityAudit { issue in
                let element = issue.element
                print("AUDIT [\(tab)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' type=\(element?.elementType.rawValue ?? 0) frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
                return false  // false = still a failure
            }
        }
    }
}
