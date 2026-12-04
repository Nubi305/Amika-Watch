// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// One rule set for every iPhone accessibility audit (LookUITests light, DesignUITests dark, LabUITests).
/// Every issue is printed with its element so the CI log says what to fix. Only two kinds are skipped, each logged
/// as AUDIT-IGNORED with its reason; everything else fails the test.
/// Not @MainActor: the test methods that call it are nonisolated (review r2 B1).
enum AuditRules {
    /// Waits until the screen has stopped loading before Apple's audit samples colours: a skeleton row swapping
    /// for the Bridge error banner mid-audit measures as failed contrast. The condition is "no skeleton row
    /// (accessibility label 'Loading') left", up to `timeout`.
    static func settle(_ app: XCUIApplication, timeout: TimeInterval = 15) {
        _ = app.wait(for: .runningForeground, timeout: 5)
        let loading = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Loading"))
        let deadline = Date().addingTimeInterval(timeout)
        while loading.count > 0, Date() < deadline { Thread.sleep(forTimeInterval: 0.25) }
        if loading.count > 0 { print("AUDIT-NOTE still loading after \(Int(timeout)) s; auditing anyway") }
        // Settle: the row that replaced the skeleton fades in (SwiftUI's default insertion), about 0.35 s, and a
        // step or tab that just changed is still moving in. 0.5 s measured onboarding's "Test Connection" button as
        // "Contrast failed" in lead run 47019368397, on code that had passed in run 47009983251.
        Thread.sleep(forTimeInterval: 1.2)
    }

    /// A screenshot of what the audit is about to measure, kept and printed into the CI log (ci.yml prints "audit-"
    /// shots first): element-less "Contrast failed" lines (Settings, Debug, Mail Accounts) and Chat's empty state
    /// failing in run 47061838427 left no picture of the screen to read the cause from.
    static func evidence(_ app: XCUIApplication, _ name: String) -> XCTAttachment {
        flag.described = false
        flag.elementless = false  // an audit of another test (Crisis, Journal) may have left it set
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "audit-\(name)"
        shot.lifetime = .keepAlways
        return shot
    }

    /// Set by `handle` when an issue comes with no element (frame zero): Settings and Debug "Contrast failed",
    /// Mail Accounts "Contrast nearly passed", the thread's "Text clipped" (CI run 47076194160). The audit names
    /// nothing there, so `describeElementless` prints what was on screen to measure each text against.
    private final class Flag: @unchecked Sendable {  // only touched on the test's thread and the audit handler
        var elementless = false
        var described = false  // describeElementless ran for the last audit: straddleRecheck may follow
    }
    private static let flag = Flag()

    /// After an audit that reported an issue with no element: every text and button on screen with its frame, and a
    /// full-resolution screenshot ("fullres-", printed at full size by ci.yml) to measure each frame's contrast in.
    static func describeElementless(_ app: XCUIApplication, prefix: String, screen: String) -> XCTAttachment? {
        guard flag.elementless else { return nil }
        flag.elementless = false
        flag.described = true
        let items = app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
            + app.textFields.allElementsBoundByIndex + app.secureTextFields.allElementsBoundByIndex
        for item in items where item.exists {
            let f = item.frame
            print("AUDIT-ELEMENTLESS-ON-SCREEN \(prefix) [\(screen)] type=\(item.elementType.rawValue) label='\(item.label.prefix(60))' value='\((item.value as? String ?? "").prefix(30))' id='\(item.identifier)' frame=(\(Int(f.minX)), \(Int(f.minY)), \(Int(f.width)), \(Int(f.height)))")
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "fullres-\(prefix.lowercased())-\(screen.lowercased())"
        shot.lifetime = .keepAlways
        return shot
    }

    /// The lead's measurement for element-less "Contrast failed" (CI run 47172303568: Settings, Debug; each time a
    /// row crossed the floating tab bar's top edge). After describeElementless: (1) print every text, button and
    /// cell whose frame crosses the bar's top edge, (2) drag the list by about half of the shortest such row so
    /// none straddles the edge, print them again, and (3) audit the screen once more. Both results are logged as
    /// AUDIT-STRADDLE lines. Evidence only: the first audit's issue has already failed the test, and the second
    /// audit's issues are printed, not failed. XCUIElement exposes no colours, so no colour names are printed.
    /// Returns a full-resolution shot of the screen the second audit measured (after the drag): in CI run
    /// 47208824525 that audit failed rows far from the bar (Debug's 'Status' at y 84, 'iPhone and Watch app' at
    /// y 143) and no picture showed where they sat.
    @discardableResult
    static func straddleRecheck(_ app: XCUIApplication, prefix: String, screen: String, tabBar: CGRect) -> XCTAttachment? {
        guard flag.described else { return nil }
        flag.described = false
        let tag = "AUDIT-STRADDLE \(prefix) [\(screen)]"
        guard !tabBar.isEmpty else {
            print("\(tag) no tab bar on this screen: nothing can straddle it")
            return nil
        }
        func straddlers() -> [XCUIElement] {
            let items = app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
                + app.cells.allElementsBoundByIndex
            return items.filter { item in
                guard item.exists else { return false }
                let f = item.frame
                return f.minY < tabBar.minY && f.maxY > tabBar.minY && f.midX >= tabBar.minX && f.midX <= tabBar.maxX
            }
        }
        func log(_ when: String, _ rows: [XCUIElement]) {
            if rows.isEmpty { print("\(tag) \(when): nothing crosses the tab bar's top edge y=\(Int(tabBar.minY))") }
            for row in rows {
                let f = row.frame
                print("\(tag) \(when): type=\(row.elementType.rawValue) label='\(row.label.prefix(60))' id='\(row.identifier)' frame=(\(Int(f.minX)), \(Int(f.minY)), \(Int(f.width)), \(Int(f.height))) barTop=\(Int(tabBar.minY))")
            }
        }
        let before = straddlers()
        log("before", before)
        print("\(tag) colours: not available (XCUIElement exposes no foreground or background colour)")
        guard let shortest = before.map({ $0.frame.height }).filter({ $0 > 0 }).min() else { return nil }
        // Up by half a row: the straddling rows move half their height up, off the edge, or the next row's top
        // half moves under it; slow, held, so the list does not coast on.
        let distance = max(12, shortest / 2)
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: tabBar.minY - 80))
        let end = start.withOffset(CGVector(dx: 0, dy: -distance))
        start.press(forDuration: 0.2, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.5)
        settle(app, timeout: 5)
        log("after a \(Int(distance)) pt drag", straddlers())
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "fullres-straddle-\(prefix.lowercased())-\(screen.lowercased())"
        shot.lifetime = .keepAlways
        let issues = Count()
        do {
            try app.performAccessibilityAudit { issue in
                let element = issue.element
                issues.value += 1
                print("\(tag) second audit: \(issue.compactDescription) | label='\(element?.label ?? "")' frame=\(element?.frame ?? .zero)")
                return true  // evidence only (the lead): the first audit already failed the test
            }
            print("\(tag) second audit: \(issues.value) issue(s), D-46 included")
        } catch {
            print("\(tag) second audit could not run: \(error)")
        }
        return shot
    }

    private final class Count: @unchecked Sendable {  // only touched on the test's thread and the audit handler
        var value = 0
    }

    /// The tab bar's frame, or .zero when the screen hides it (Lab hides it; asking a missing bar for its frame
    /// fails the test, as LabUITests did on CI run 46932585760).
    static func tabBarFrame(_ app: XCUIApplication) -> CGRect {
        let bar = app.tabBars.firstMatch
        return bar.exists ? bar.frame : .zero
    }

    /// The handler for `performAccessibilityAudit`: true = ignored (logged), false = a failure (logged).
    static func handle(_ issue: XCUIAccessibilityAuditIssue, prefix: String, screen: String, tabBar: CGRect) -> Bool {
        let element = issue.element
        let frame = element?.frame ?? .zero
        let line = "[\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' type=\(element?.elementType.rawValue ?? 0) frame=\(frame) | \(issue.detailedDescription)"
        // D-46: Apple's audit reports this on stock system text styles too (developer.apple.com/forums/thread/758261);
        // DynamicTypeUITests checks the real thing at the largest accessibility size instead.
        if issue.auditType == .dynamicType, issue.compactDescription.contains("partially unsupported") {
            print("AUDIT-IGNORED (partially unsupported, D-46) \(prefix) " + line)
            return true
        }
        // D-25: a row scrolled under the floating tab bar is measured against the bar's glass, not its own
        // background; it reads normally once scrolled into view.
        // D-74: the same for an element whose centre is below the bar's top edge but past the screen's bottom (the
        // bar reaches the screen's edge): it is off screen, and the audit has no pixels of it to measure (Home's
        // "Our Story" at y 873 to 931 on an 874 pt screen, CI run 47009983251).
        // D-75: and for an element partly under the bar (its bottom edge past the bar's top): the audit samples the
        // covered part against the bar's glass (Home's "Our Story" at y 757 to 815 with the bar from y 791, CI run
        // 47040633621). The part above the bar, and the whole element once scrolled, are on the palette.
        if issue.auditType == .contrast, !tabBar.isEmpty, !frame.isEmpty, frame.maxY > tabBar.minY + 1,
           frame.midX >= tabBar.minX, frame.midX <= tabBar.maxX {
            print("AUDIT-IGNORED (under the tab bar or below the screen, D-25, D-74, D-75) \(prefix) " + line)
            return true
        }
        if element == nil { flag.elementless = true }
        print("\(prefix) " + line)
        return false
    }
}
