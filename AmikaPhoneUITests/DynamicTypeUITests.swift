// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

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
        // Reset caches: a chat saved by an earlier test replaced "Say Hi to Amika" on Amika and Chat (CI run
        // 47009983251, both sizes).
        app.launchArguments = ["-AmikaUITestResetCaches"] + (contentSize.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? [])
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
                openSettingsRoot(app)
                XCTAssertTrue(tapAfterScrolling(app, app.buttons["labLink"]), "Lab: link not reachable in Settings at \(sizeName)")
            case "Pair":
                // Relaunched, so Settings opens at its top, where Pair Bridge is. Scrolling back up from the Lab link
                // did not work: the drag toward the top starts at 16 % of the window, which the Demo Mode banner and
                // the navigation bar now cover, so 48 drags up and 48 down never reached Pair Bridge at the default
                // size (CI run 47172303568: AUDIT-DT-UNREACHED [Pair], this test took 1446 s).
                app.terminate()
                app.launch()
                XCTAssertTrue(tapTab(app, "Settings"), "Pair: Settings tab not reachable at \(sizeName)")
                XCTAssertTrue(tapAfterScrolling(app, app.buttons["pairBridgeButton"]),
                              "Pair: button not reachable in Settings at \(sizeName)")
                let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
                for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"]
                    where springboard.alerts.buttons[label].waitForExistence(timeout: 1) {
                    springboard.alerts.buttons[label].tap()
                    break
                }
            default:
                XCTAssertTrue(tapTab(app, key.screen), "\(key.screen): tab not reachable at \(sizeName)")
            }
            if contentSize != nil { auditClipped(app, screen: key.screen, at: "top") }
            let element = key.query(app)
            let reached = scrollIntoReach(app, element)
            XCTAssertTrue(reached, "\(key.screen): key text not reachable at \(sizeName)")
            if !reached { describeUnreached(app, screen: key.screen, size: sizeName) }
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

    /// Taps a tab. The bar minimises when a screen scrolls down (tabBarMinimizeBehavior), so scroll back up first
    /// if its button isn't hittable.
    @discardableResult
    private func tapTab(_ app: XCUIApplication, _ name: String) -> Bool {
        let button = app.tabBars.buttons[name]
        for _ in 0..<4 where !(button.exists && button.isHittable) { app.swipeDown() }
        guard button.exists && button.isHittable else { return false }
        button.tap()
        return true
    }

    /// Back to the Settings list: Back out of a pushed screen that hides the tab bar (Lab), then the Settings tab.
    private func openSettingsRoot(_ app: XCUIApplication) {
        for _ in 0..<2 where !app.tabBars.firstMatch.exists {
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists { back.tap() }
            _ = app.tabBars.firstMatch.waitForExistence(timeout: 2)
        }
        tapTab(app, "Settings")
        tapTab(app, "Settings")  // tapping the selected tab pops any pushed screen back to the list
    }

    /// What was on screen when a key text could not be reached (CI run 47040633621: Settings, Lab and Pair at
    /// accessibilityXXXL, with no clue in the log): a screenshot CI prints, and the bars and first texts.
    private func describeUnreached(_ app: XCUIApplication, screen: String, size: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "dt-unreached-\(screen)-\(size)"
        shot.lifetime = .keepAlways
        add(shot)
        let navs = app.navigationBars.allElementsBoundByIndex.map { $0.identifier }
        let sheets = app.sheets.count + app.alerts.count
        let texts = app.staticTexts.allElementsBoundByIndex.prefix(12).map { "'\($0.label.prefix(40))'@\(Int($0.frame.minY))" }
        print("AUDIT-DT-UNREACHED [\(screen)] (\(size)) running=\(app.state == .runningForeground) navs=\(navs) tabBar=\(app.tabBars.firstMatch.exists) sheetsOrAlerts=\(sheets) texts=\(texts)")
    }

    private final class Collected: @unchecked Sendable {  // only touched on the test's thread
        var items: [String] = []
    }

    /// Scrolls until the element exists and is hittable. Lists build rows lazily, so a bottom row may not
    /// exist until scrolled to: scroll first, don't wait for existence first (as DesignUITests' theme picker).
    /// "Reached" = exists and its centre is inside the window (static texts and headers are often not hittable).
    /// `towardTop`: look above first (the element is known to sit above where the list was left).
    private func scrollIntoReach(_ app: XCUIApplication, _ element: XCUIElement, towardTop: Bool = false) -> Bool {
        _ = element.waitForExistence(timeout: 3)
        let window = app.windows.firstMatch.frame
        func visible() -> Bool {
            // Existence and frame from one snapshot. Asked one after the other, a lazy row could go between the two
            // while the list moved, and the frame read failed the test ("No matches found ... pairBridgeButton", CI
            // run 47246593839, then both iterations of run 47437996197 at the old line 167). A snapshot of a
            // missing row throws instead: not reached yet, scroll on. snapshot() is main-actor isolated and its
            // result is not Sendable (CI run 47259536886), so it runs inside MainActor.assumeIsolated (UI tests run
            // on the main thread) and only the frame, a Sendable CGRect, comes out.
            let frame: CGRect? = MainActor.assumeIsolated { (try? element.snapshot())?.frame }
            guard let f = frame else { return false }
            return !f.isEmpty && window.contains(CGPoint(x: f.midX, y: f.midY))
        }
        // Down the list first, then back up: Settings stays scrolled where the last screen left it (the Lab link
        // is near the bottom, Pair Bridge near the top), and at accessibilityXXXL Settings is about 30 screens long.
        // Each direction ends early once the list stops moving (its first loaded cell keeps its label and frame
        // across a drag): a miss then costs the list's length, not 96 drags (run 47457820967: 1529 s for one miss).
        let top = listTop(app)
        func listSignature() -> String? {
            MainActor.assumeIsolated { (try? app.cells.firstMatch.snapshot()).map { "\($0.label)@\($0.frame)" } }
        }
        for up in [!towardTop, towardTop] {
            var still = 0
            for _ in 0..<64 where !visible() && still < 2 {
                let before = listSignature()
                scroll(app, up: up, top: top)
                if let before, before == listSignature() { still += 1 } else { still = 0 }
            }
        }
        return visible()
    }

    /// One swipe's worth of scrolling, dragged in the left margin (x 8) of the lower screen. Not app.swipeUp():
    /// that swipes through the screen's centre, which at accessibilityXXXL is inside Settings' multi-line Bridge
    /// URL field (under a Demo Mode banner that takes the top 40 %), so the field scrolled, not the list: 72
    /// swipes left Settings at its top and Appearance, the Lab link and Pair Bridge unreached
    /// (AUDIT-DT-UNREACHED, CI run 47061838427, texts "Bridge"@361 and the URL field beneath).
    /// The drag spans 70 % of the window: at 34 % (y 0.82 to 0.48), 36 drags down and 36 back up left Appearance
    /// and the Lab link unreached at accessibilityXXXL in CI run 47076194160, the margin drags moving Settings only
    /// a third of a screen each (the dt-unreached screenshots show the list near its top). The finger may pass over
    /// the Demo Mode banner; the touch stays with the list it started on.
    /// `span` 0.2 is a nudge (tapAfterScrolling): a 70 % drag to clear the tab bar pushed the reached Pair Bridge
    /// row out of the lazy list, and the tap found no "pairBridgeButton" (CI run 47091853132).
    /// `top`: the highest y a drag may start or end at (listTop), so a drag toward the top starts on the list.
    /// Slow, no fling (run 47457820967): with .fast, Settings at its top had Pair Bridge just below the window
    /// ('Plain HTTP' at y 857), the first drag down flung it past the window before it was looked for, and every
    /// drag back up landed at the top again, where it is hidden: 96 drags, Pair unreached. A slow drag moves the
    /// list by the drag's length and stops, so a row is looked for at every 70 % of a screen.
    private func scroll(_ app: XCUIApplication, up: Bool, span: CGFloat = 0.7, top: CGFloat = 0) {
        let window = app.windows.firstMatch.frame
        let lowY = window.height * 0.86
        let highY = min(max(window.height * (0.86 - span), top), lowY - 40)
        let low = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: lowY))
        let high = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: highY))
        let (from, to) = up ? (low, high) : (high, low)
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    /// Just below the Demo Mode banner and the navigation bar: a drag that starts on either moves nothing
    /// (CI run 47172303568). Read once per search, not per drag (each query walks the whole tree).
    private func listTop(_ app: XCUIApplication) -> CGFloat {
        let banner = app.descendants(matching: .any)["demoModeBanner"].firstMatch
        let nav = app.navigationBars.firstMatch
        let bottoms = [banner.exists ? banner.frame.maxY : 0, nav.exists ? nav.frame.maxY : 0]
        return (bottoms.max() ?? 0) + 16
    }

    private func tapAfterScrolling(_ app: XCUIApplication, _ element: XCUIElement, towardTop: Bool = false) -> Bool {
        guard scrollIntoReach(app, element, towardTop: towardTop) else { return false }
        // e.g. still under the floating tab bar: nudge, and look again if the nudge lost it
        for _ in 0..<3 where !(element.exists && element.isHittable) { scroll(app, up: true, span: 0.2) }
        if !(element.exists && element.isHittable) {
            guard scrollIntoReach(app, element, towardTop: towardTop), element.isHittable else { return false }
        }
        element.tap()
        return true
    }
}
