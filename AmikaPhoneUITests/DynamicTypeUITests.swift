// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// D-46: instead of Apple's "partially unsupported" Dynamic Type warning, check the real thing. At the largest
/// accessibility text size each screen's key text exists, can be scrolled into reach, and is taller than at the
/// default size (it grew instead of being clipped to one line).
final class DynamicTypeUITests: XCTestCase {
    private struct Key {
        let screen: String
        let query: @MainActor (XCUIApplication) -> XCUIElement
    }

    private var keys: [Key] { [
        // Bubbles and empty states combine their texts into one element, so match on part of the label.
        Key(screen: "Amika") { DynamicTypeUITests.labelled($0, "Say Hi to Amika") },
        Key(screen: "Chat") { DynamicTypeUITests.labelled($0, "Say Hi to Amika") },
        Key(screen: "Digest") { $0.navigationBars.staticTexts["Digest"].firstMatch },
        Key(screen: "Camera") { DynamicTypeUITests.labelled($0, "hasn't looked yet") },
        Key(screen: "Settings") { $0.staticTexts["Appearance"].firstMatch },
        Key(screen: "Lab") { $0.staticTexts["labHeadline"].firstMatch },
        Key(screen: "Pair") { $0.staticTexts["pairingInstructions"].firstMatch },
    ] }

    private static func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    override func setUp() {
        continueAfterFailure = true  // report every screen, not just the first that fails
    }

    func testKeyTextsGrowAndStayReachableAtLargestAccessibilitySize() {
        let normal = heights(contentSize: nil)
        let large = heights(contentSize: "UICTContentSizeCategoryAccessibilityXXXL")
        for key in keys {
            let n = normal[key.screen] ?? 0, l = large[key.screen] ?? 0
            print("AUDIT-DT-SCALE [\(key.screen)] default=\(n) accessibilityXXXL=\(l)")
            XCTAssertGreaterThan(n, 0, "\(key.screen): key text not found or not reachable at the default size")
            XCTAssertGreaterThan(l, n * 1.3, "\(key.screen): key text did not grow at the largest accessibility size")
        }
    }

    /// Height of each screen's key text after scrolling it into reach (0 = missing or unreachable).
    private func heights(contentSize: String?) -> [String: CGFloat] {
        let app = XCUIApplication()
        app.launchArguments = contentSize.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? []
        addUIInterruptionMonitor(withDescription: "Camera permission") { alert in
            for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app.launch()
        var result: [String: CGFloat] = [:]
        for key in keys {
            switch key.screen {
            case "Lab":
                app.tabBars.buttons["Settings"].tap()
                tapAfterScrolling(app, app.buttons["labLink"])
            case "Pair":
                app.tabBars.buttons["Settings"].tap()  // tapping the selected tab pops Lab back to Settings
                tapAfterScrolling(app, app.buttons["pairBridgeButton"])
                let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
                for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"]
                    where springboard.alerts.buttons[label].waitForExistence(timeout: 1) {
                    springboard.alerts.buttons[label].tap()
                    break
                }
            default:
                app.tabBars.buttons[key.screen].tap()
            }
            let element = key.query(app)
            guard element.waitForExistence(timeout: 10) else { result[key.screen] = 0; continue }
            for _ in 0..<10 where !element.isHittable { app.swipeUp() }
            result[key.screen] = element.isHittable ? element.frame.height : 0
        }
        app.terminate()
        return result
    }

    private func tapAfterScrolling(_ app: XCUIApplication, _ element: XCUIElement) {
        guard element.waitForExistence(timeout: 5) else { return }
        for _ in 0..<10 where !element.isHittable { app.swipeUp() }
        if element.isHittable { element.tap() }
    }
}
