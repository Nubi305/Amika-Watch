// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

<<<<<<< HEAD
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
=======
/// D-46: instead of Apple's "partially unsupported" Dynamic Type warning, check the real thing. At the largest
/// accessibility text size each screen's key text exists and can be scrolled into reach, and Apple's
/// text-clipped audit finds nothing on the screen (no ignore rules for that one). The default size is checked for
/// reach too, and the key text's height at both sizes is logged as AUDIT-DT-SCALE.
final class DynamicTypeUITests: XCTestCase {
    private struct Key {
        let screen: String
        let query: (XCUIApplication) -> XCUIElement  // not @MainActor: called from nonisolated test code (r2 B1)
    }

    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"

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

    func testKeyTextsReachableAndNothingClippedAtLargestAccessibilitySize() {
        let normal = visit(contentSize: nil)
        let large = visit(contentSize: Self.largest)
        for key in keys {
            let n = normal[key.screen] ?? 0, l = large[key.screen] ?? 0
            print("AUDIT-DT-SCALE [\(key.screen)] default=\(n) accessibilityXXXL=\(l)")
        }
    }

    /// Visits every screen; returns each key text's height once scrolled into reach (0 = not reachable).
    /// At the largest size it also runs the text-clipped audit on each screen and fails on any issue.
    private func visit(contentSize: String?) -> [String: CGFloat] {
        let sizeName = contentSize == nil ? "default size" : "accessibilityXXXL"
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
                XCTAssertTrue(tapAfterScrolling(app, app.buttons["labLink"]), "Lab: link not reachable in Settings at \(sizeName)")
            case "Pair":
                app.tabBars.buttons["Settings"].tap()  // tapping the selected tab pops Lab back to Settings
                XCTAssertTrue(tapAfterScrolling(app, app.buttons["pairBridgeButton"]),
                              "Pair: button not reachable in Settings at \(sizeName)")
                let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
                for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"]
                    where springboard.alerts.buttons[label].waitForExistence(timeout: 1) {
                    springboard.alerts.buttons[label].tap()
                    break
                }
            default:
                app.tabBars.buttons[key.screen].tap()
            }
            if contentSize != nil { auditClipped(app, screen: key.screen, at: "top") }
            let element = key.query(app)
            let reached = scrollIntoReach(app, element)
            XCTAssertTrue(reached, "\(key.screen): key text not reachable at \(sizeName)")
            result[key.screen] = reached ? element.frame.height : 0
            if contentSize != nil, reached { auditClipped(app, screen: key.screen, at: "key text") }
        }
        app.terminate()
        return result
    }

    /// Apple's text-clipped audit on what is on screen now; every issue fails (no AuditRules ignores here).
    private func auditClipped(_ app: XCUIApplication, screen: String, at place: String) {
        AuditRules.settle(app, timeout: 5)
        let clipped = Collected()  // a class, not a captured var: the handler closure is `sending` (Swift 6)
        do {
            try app.performAccessibilityAudit(for: .textClipped) { issue in
                let element = issue.element
                let line = "AUDIT-DT-CLIPPED [\(screen)] (\(place)) \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)"
                print(line)
                clipped.items.append(element?.label ?? issue.compactDescription)
                return true  // collected here so the failure message can name the screen and the text
            }
        } catch {
            XCTFail("\(screen): text-clipped audit could not run at accessibilityXXXL: \(error)")
        }
        for text in clipped.items { XCTFail("\(screen): text clipped at accessibilityXXXL (\(place)): '\(text)'") }
    }

    private final class Collected: @unchecked Sendable {  // only touched on the test's thread
        var items: [String] = []
    }

    /// Scrolls until the element exists and is hittable. Lists build rows lazily, so a bottom row may not
    /// exist until scrolled to: scroll first, don't wait for existence first (as DesignUITests' theme picker).
    private func scrollIntoReach(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        _ = element.waitForExistence(timeout: 3)
        for _ in 0..<12 where !(element.exists && element.isHittable) { app.swipeUp() }
        return element.exists && element.isHittable
    }

    private func tapAfterScrolling(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        guard scrollIntoReach(app, element) else { return false }
        element.tap()
        return true
>>>>>>> 58823619a4791def17f45902c6449d1701cc576d
    }
}
