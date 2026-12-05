// Runs on the macOS CI runner (Compile probes); not compiled in the Linux container.
import XCTest

/// Evidence only, no rule: does an element-less audit issue appear when a static text crosses the band's edge
/// (the top bar's foot, or the list's end 6 pt above the tab bar), and not when none does? Each screen is audited at
/// two positions and every issue, the band and every text's frame are printed (AUDIT-EVIDENCE-POS / -ISSUE /
/// -TEXT). Asked by the lead after probe run 47575364050 (Voice, dark, default size: an element-less "Dynamic Type
/// font sizes are unsupported" with the Companion Mode footnote crossing the list's end) and 47567043462 (Pair at
/// accessibilityXXXL: an element-less 'Text clipped' with bonjourHelp.1 under the tab bar). The result goes to the
/// user with the question of D-97202; this test never fails on what the audit finds, it only reports it.
final class AuditEvidenceUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    func testVoiceInDarkAuditedWithAndWithoutACrossingText() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaScheme", "dark"]
        app.launch()
        SettingsNav.open(.voice, in: app)
        record(app, screen: "Voice dark", position: "as opened")
        // Both footnotes whole inside the band: the lower one's foot 12 pt above the list's end.
        let lower = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "For the hourly only")).firstMatch
        let upper = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "She speaks every hour")).firstMatch
        bringWhole(app, lower)
        print("AUDIT-EVIDENCE-NOTE [Voice dark] after the move: upper=\(upper.exists ? upper.frame : .zero) lower=\(lower.exists ? lower.frame : .zero)")
        record(app, screen: "Voice dark", position: "footnotes whole")
    }

    func testPairAtTheLargestSizeAuditedWithAndWithoutACrossingText() {
        let app = XCUIApplication()
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        SettingsNav.open(.bridge, in: app)
        let pair = app.buttons["pairBridgeButton"].firstMatch
        for _ in 0..<12 where !(pair.exists && pair.isHittable) { drag(app, by: -200) }
        guard pair.exists && pair.isHittable else {
            XCTFail("Pair Bridge not reached in Settings > Bridge & Pairing at accessibilityXXXL")
            return
        }
        pair.tap()
        _ = app.staticTexts["bonjourHelp"].waitForExistence(timeout: 15)  // shown once discovery gives up
        record(app, screen: "Pair XXXL", position: "as opened")
        bringWhole(app, app.staticTexts["bonjourHelp.1"].firstMatch)
        record(app, screen: "Pair XXXL", position: "bonjourHelp.1 whole")
    }

    /// The band, every static text with whether it is whole, crossing an edge or outside, then one full audit with
    /// every issue printed and none failed.
    private func record(_ app: XCUIApplication, screen: String, position: String) {
        AuditRules.settle(app, timeout: 5)
        let (top, bottom) = band(app)
        let texts = MainActor.assumeIsolated { Self.textsOnMain(app) }
        var crossing: [String] = []
        for (label, frame) in texts {
            let place: String
            if frame.maxY <= top + 0.5 || frame.minY >= bottom - 0.5 {
                place = "outside"
            } else if frame.minY >= top - 0.5 && frame.maxY <= bottom + 0.5 {
                place = "whole"
            } else {
                place = frame.minY < top - 0.5 ? "crosses the top bar" : "crosses the list's end"
                crossing.append("'\(label)' \(place)")
            }
            print("AUDIT-EVIDENCE-TEXT [\(screen)] (\(position)) \(place) '\(label)' y \(Int(frame.minY)) to \(Int(frame.maxY))")
        }
        print("AUDIT-EVIDENCE-POS [\(screen)] (\(position)) band \(Int(top)) to \(Int(bottom)); crossing: \(crossing.isEmpty ? "none" : crossing.joined(separator: "; "))")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "evidence-\(screen)-\(position)"
        shot.lifetime = .keepAlways
        add(shot)
        let count = Counter()  // a box: the handler closure is `sending` (Swift 6, F-build-75)
        do {
            try app.performAccessibilityAudit { issue in
                count.value += 1
                let element = issue.element
                let frame = element?.frame ?? .zero
                print("AUDIT-EVIDENCE-ISSUE [\(screen)] (\(position)) \(issue.compactDescription) | label='\(element?.label ?? "")' frame=\(frame) elementless=\(frame.isEmpty)")
                return true  // evidence only: printed, not judged
            }
        } catch {
            print("AUDIT-EVIDENCE-ISSUE [\(screen)] (\(position)) the audit could not run: \(error)")
        }
        print("AUDIT-EVIDENCE-POS [\(screen)] (\(position)) \(count.value) issue(s) in all")
    }

    /// The top bar's foot and the list's end, 6 pt above the tab bar (the window's foot without one).
    private func band(_ app: XCUIApplication) -> (CGFloat, CGFloat) {
        let bar = app.navigationBars.firstMatch
        let tabBar = AuditRules.tabBarFrame(app)
        return (bar.exists ? bar.frame.maxY : 0, tabBar.isEmpty ? app.windows.firstMatch.frame.maxY : tabBar.minY - 6)
    }

    /// Drags until the element is wholly inside the band, its foot (or head) 12 pt in from the edge it crossed.
    private func bringWhole(_ app: XCUIApplication, _ element: XCUIElement) {
        for _ in 0..<4 {
            guard element.exists else { print("AUDIT-EVIDENCE-NOTE element not loaded"); return }
            let (top, bottom) = band(app)
            let f = element.frame
            if f.minY >= top && f.maxY <= bottom { return }
            let dy = f.maxY > bottom ? (bottom - 12) - f.maxY : (top + 12) - f.minY
            drag(app, by: dy)
            AuditRules.settle(app, timeout: 3)
        }
        print("AUDIT-EVIDENCE-NOTE could not bring '\(element.label.prefix(40))' whole: \(element.frame)")
    }

    /// Drags the list by dy points (negative: content up) in the left margin, 12 pt more for touch slop (run
    /// 47538123209).
    private func drag(_ app: XCUIApplication, by dy: CGFloat) {
        let (top, bottom) = band(app)
        let y = dy < 0 ? bottom - 30 : top + 30
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: y))
        start.press(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: 0, dy: dy + (dy < 0 ? -12 : 12))),
                    withVelocity: .slow, thenHoldForDuration: 0.5)
    }

    @MainActor
    private static func textsOnMain(_ app: XCUIApplication) -> [(String, CGRect)] {
        guard let root = try? app.snapshot() else { return [] }
        var texts: [(String, CGRect)] = []
        var stack = [root]
        while let node = stack.popLast() {
            if node.elementType == .staticText, !node.frame.isEmpty {
                texts.append((node.identifier.isEmpty ? String(node.label.prefix(50)) : node.identifier, node.frame))
            }
            stack.append(contentsOf: node.children.reversed())
        }
        return texts
    }

    private final class Counter: @unchecked Sendable {  // only touched on the test's thread
        var value = 0
    }
}
