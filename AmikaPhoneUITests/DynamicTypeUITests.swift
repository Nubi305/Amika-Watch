// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Spec 16.9, 21.7, 23.1-k (ci-guards, docs/TESTING.md): Home and Digest at the largest accessibility text size still
/// show their content and keep the tab bar usable. Apple's Dynamic Type audit runs too; its issues are printed as
/// AUDIT-DYNTYPE lines for the design session and do not fail this test (the main audit in LookUITests does).
final class DynamicTypeUITests: XCTestCase {
    private func launchLargest() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testHomeAndDigestAtTheLargestTextSize() throws {
        let app = launchLargest()
        XCTAssertTrue(app.descendants(matching: .any)["amikaFace"].firstMatch.waitForExistence(timeout: 10),
                      "Home must still show Amika at the largest text size")
        screenshot(app, "phone-home-axxxl")
        for tab in ["Amika", "Chat", "Digest", "Camera", "Settings"] {
            XCTAssertTrue(app.tabBars.buttons[tab].isHittable, "tab \(tab) must stay tappable at the largest text size")
        }
        app.tabBars.buttons["Digest"].tap()
        let search = app.descendants(matching: .any)["Search messages"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10), "Digest must still show its search field")
        screenshot(app, "phone-digest-axxxl")
        for tab in ["Amika", "Digest"] {
            app.tabBars.buttons[tab].tap()
            try app.performAccessibilityAudit(for: .dynamicType) { issue in
                let element = issue.element
                print("AUDIT-DYNTYPE [\(tab)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' | \(issue.detailedDescription)")
                return true  // reported, not failing (see the class comment)
            }
        }
    }
}
