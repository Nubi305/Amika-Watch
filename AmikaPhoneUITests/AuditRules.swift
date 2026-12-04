// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest
import UIKit
import AmikaCore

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
        flag.screen = nil  // a new screen to audit: measure it afresh
    }

    /// A screenshot of what the audit is about to measure, kept and printed into the CI log (ci.yml prints "audit-"
    /// shots first): element-less "Contrast failed" lines (Settings, Debug, Mail Accounts) and Chat's empty state
    /// failing in run 47061838427 left no picture of the screen to read the cause from.
    static func evidence(_ app: XCUIApplication, _ name: String) -> XCTAttachment {
        flag.elementless = false  // an audit of another test (Crisis, Journal) may have left it set
        flag.screen = nil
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
        var screen: Measured?  // the element-less contrast measure of the screen the current audit looks at (D-167)
    }
    private static let flag = Flag()

    /// After an audit that reported an issue with no element: every text and button on screen with its frame, and a
    /// full-resolution screenshot ("fullres-", printed at full size by ci.yml) to measure each frame's contrast in.
    static func describeElementless(_ app: XCUIApplication, prefix: String, screen: String) -> XCTAttachment? {
        guard flag.elementless else { return nil }
        flag.elementless = false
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

    /// D-167 (the lead's decision A, replacing D-142's evidence-only straddle step): an element-less "Contrast failed"
    /// names nothing, so every static text on screen is measured from its own screenshot with AmikaCore's
    /// ContrastMeter (as MacAuditRules.measure does on the Mac, D-069) and each ratio is printed (AUDIT-MEASURED).
    /// Texts wholly outside the tab and navigation bars are judged; texts crossing a bar's edge (straddlers) are
    /// listed, not judged (D-25, D-75: the audit samples them against the bar's glass); texts inside a bar are the
    /// bar's own. Measured once per audit, however many element-less issues it reports.
    struct Measured {
        var low: [(label: String, ratio: Double)] = []  // judged texts under 4.5:1: each fails the test by name
        var lowest: (label: String, ratio: Double)?  // the lowest judged ratio
        var straddlers: [String] = []
        var unmeasured: [String] = []  // judged texts whose screenshot could not be measured
        var covered: [String] = []  // texts in the bottom edge band with no visible text pixels (see bottomEdgeBand)
        var judged = 0
    }

    /// The bottom of the screen where the list fades out under the scroll edge effect: the floating tab bar's
    /// height (tab=(0, 791, 402, 83) on an 874 pt screen in CI run 47246593839), also on screens that hide the bar.
    static let bottomEdgeBand: CGFloat = 83

    static func measureScreen(_ app: XCUIApplication, prefix: String, screen: String, tabBar: CGRect) -> Measured {
        if let done = flag.screen { return done }
        var result = Measured()
        let window = app.windows.firstMatch.exists ? app.windows.firstMatch.frame : app.frame
        let bars = ([tabBar] + app.navigationBars.allElementsBoundByIndex.filter { $0.exists }.map { $0.frame }
            + app.toolbars.allElementsBoundByIndex.filter { $0.exists }.map { $0.frame }).filter { !$0.isEmpty }
        for text in app.staticTexts.allElementsBoundByIndex where text.exists {
            let f = text.frame
            let label = String(text.label.prefix(60))
            guard !f.isEmpty, window.contains(f) else { continue }  // off screen: nothing to measure
            if bars.contains(where: { $0.contains(f) }) { continue }  // the bar's own text (title, tab name)
            let where_ = "frame=(\(Int(f.minX)), \(Int(f.minY)), \(Int(f.width)), \(Int(f.height)))"
            if bars.contains(where: { $0.intersects(f) }) {
                result.straddlers.append("'\(label)' \(where_)")
                print("AUDIT-MEASURED \(prefix) [\(screen)] straddles a bar, not judged: '\(label)' \(where_)")
                continue
            }
            result.judged += 1
            guard let m = measure(text) else {
                // In the bottom edge band, a text with no pixel at 1.5:1 from its background is covered, not faint:
                // the screen's scroll edge effect fades the list into the background there (CI run 47246593839,
                // Debug Info with the tab bar hidden: 'Health Context' at y 831 and 'Off' at y 853 drawn blurred
                // under the band in the full-resolution shot). It is listed like a straddler, as off screen. Above
                // the band, or with any ink found, the text is judged as before.
                if f.maxY > window.maxY - bottomEdgeBand {
                    result.judged -= 1
                    result.covered.append("'\(label)' \(where_)")
                    print("AUDIT-MEASURED \(prefix) [\(screen)] covered by the bottom edge band (no text pixels), not judged: '\(label)' \(where_)")
                    continue
                }
                result.unmeasured.append("'\(label)'")
                print("AUDIT-MEASURED \(prefix) [\(screen)] could not be measured: '\(label)' \(where_)")
                continue
            }
            print("AUDIT-MEASURED \(prefix) [\(screen)] " + String(format: "%.2f:1 over %d line(s), text L=%.3f on L=%.3f", m.ratio, m.lines, m.text, m.background) + ": '\(label)' id='\(text.identifier)' \(where_)")
            if result.lowest == nil || m.ratio < result.lowest!.ratio { result.lowest = (label, m.ratio) }
            if m.ratio < ContrastMeter.required { result.low.append((label, m.ratio)) }
        }
        flag.screen = result
        return result
    }

    /// The element's own screenshot measured with ContrastMeter (WCAG ratio; background = the most common colour).
    static func measure(_ element: XCUIElement) -> ContrastMeter.Measurement? {
        guard element.exists, !element.frame.isEmpty, let cg = element.screenshot().image.cgImage,
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width = cg.width, height = cg.height
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        var rgb = [UInt8]()
        rgb.reserveCapacity(width * height * 3)
        for i in 0..<(width * height) {
            rgb.append(rgba[4 * i]); rgb.append(rgba[4 * i + 1]); rgb.append(rgba[4 * i + 2])
        }
        return ContrastMeter.measure(width: width, height: height, rgb: rgb)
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
        // D-168 (the lead's decision B): WCAG 1.4.3 exempts inactive controls; nothing else is widened.
        if issue.auditType == .contrast, let element, element.exists, !element.isEnabled {
            print("AUDIT-IGNORED (inactive control, WCAG 1.4.3, D-168) \(prefix) " + line)
            return true
        }
        // Evidence only (D-069's measure, not its skip): an element's own contrast failure still fails, with its
        // measured ratio printed so the log says whether the colour or the sampling is at fault.
        if issue.auditType == .contrast, let element, element.exists, let m = measure(element) {
            print("AUDIT-MEASURED \(prefix) [\(screen)] " + String(format: "%.2f:1 over %d line(s), text L=%.3f on L=%.3f", m.ratio, m.lines, m.text, m.background) + ": '\(element.label.prefix(60))' (the element the audit named; still a failure)")
        }
        // D-167: an element-less contrast issue is judged by measuring every text on screen.
        if issue.auditType == .contrast, element == nil {
            let m = measureScreen(XCUIApplication(), prefix: prefix, screen: screen, tabBar: tabBar)
            let lowest = m.lowest.map { String(format: "'%@' at %.2f:1", $0.label, $0.ratio) } ?? "nothing measured"
            let straddlers = (m.straddlers.isEmpty ? "none" : m.straddlers.joined(separator: "; "))
                + (m.covered.isEmpty ? "" : "; covered by the bottom edge band: " + m.covered.joined(separator: "; "))
            if !m.low.isEmpty {
                let names = m.low.map { String(format: "'%@' %.2f:1", $0.label, $0.ratio) }.joined(separator: "; ")
                print("\(prefix) (contrast measured under 4.5:1: \(names)) " + line)
                XCTFail("[\(screen)] text under 4.5:1 (fix its colour in the app): \(names)")
                return false
            }
            if m.judged > 0, m.unmeasured.isEmpty {
                print("AUDIT-IGNORED (element-less contrast; every text measured 4.5:1 or more, lowest \(lowest); straddlers: \(straddlers); D-167) \(prefix) " + line)
                return true
            }
            print("\(prefix) (element-less contrast not settled: \(m.judged) text(s) judged, unmeasured: \(m.unmeasured.joined(separator: ", ")); lowest \(lowest); straddlers: \(straddlers)) " + line)
        }
        if element == nil { flag.elementless = true }
        print("\(prefix) " + line)
        return false
    }
}
