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
        flag.failed = false
        flag.screen = nil
        // Lead run 47352586384: the thread's 'Yes, 7 works.' was named 42 pt lower than in the passing run while the
        // evidence screenshots were the same, so the screen moved between this screenshot and the audit. Each text's
        // and button's frame now, to print beside the frame the audit names (AUDIT-EVIDENCE-SHIFT).
        flag.framesAtEvidence = [:]
        // Text fields and views too (run 47457820967: the thread's empty Reply field grew during the audit).
        // From one snapshot (Compile 49632014130: 4.4 to 23.7 s per audit pass here on frame queries, one per
        // element), the same content as the queries (AuditRulesEvidenceUITests holds the two equal on one screen);
        // the queries stay as the fallback when the snapshot fails.
        flag.framesAtEvidence = evidenceFramesFromSnapshot(app) ?? evidenceFramesFromQueries(app)
        flag.evidenceAt = Date()
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "audit-\(name)"
        shot.lifetime = .keepAlways
        return shot
    }

    /// evidence's frames, label -> frame, as the queries read them: every static text, then button, text field and
    /// text view, each in tree order, the first of a label kept, empty labels left out.
    static func evidenceFramesFromQueries(_ app: XCUIApplication) -> [String: CGRect] {
        var out: [String: CGRect] = [:]
        let recorded = app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
            + app.textFields.allElementsBoundByIndex + app.textViews.allElementsBoundByIndex
        for item in recorded where item.exists {
            let label = item.label
            if !label.isEmpty, out[label] == nil { out[label] = item.frame }
        }
        return out
    }

    /// The same from one snapshot: same types, same order, same rule; nil when the snapshot fails. Label and frame
    /// are the only fields kept, and both are on every snapshot node.
    static func evidenceFramesFromSnapshot(_ app: XCUIApplication) -> [String: CGRect]? {
        MainActor.assumeIsolated { evidenceFramesOnMain(app) }
    }
    @MainActor
    private static func evidenceFramesOnMain(_ app: XCUIApplication) -> [String: CGRect]? {
        guard let root = try? app.snapshot() else { return nil }
        var ordered: [(type: XCUIElement.ElementType, label: String, frame: CGRect)] = []
        var stack = [root]
        while let node = stack.popLast() {
            ordered.append((node.elementType, node.label, node.frame))
            stack.append(contentsOf: node.children.reversed())  // tree order, as the queries walk it
        }
        var out: [String: CGRect] = [:]
        for type in [XCUIElement.ElementType.staticText, .button, .textField, .textView] {
            for node in ordered where node.type == type && !node.label.isEmpty && out[node.label] == nil {
                out[node.label] = node.frame
            }
        }
        return out
    }

    /// Set by `handle` when an issue comes with no element (frame zero): Settings and Debug "Contrast failed",
    /// Mail Accounts "Contrast nearly passed", the thread's "Text clipped" (CI run 47076194160). The audit names
    /// nothing there, so `describeElementless` prints what was on screen to measure each text against.
    private final class Flag: @unchecked Sendable {  // only touched on the test's thread and the audit handler
        var elementless = false
        var failed = false  // a non-ignored issue fired in the current audit
        var framesAtEvidence: [String: CGRect] = [:]  // label -> frame when `evidence` took its screenshot
        var evidenceAt: Date?
        var screen: Measured?  // the element-less contrast measure of the screen the current audit looks at (D-167)
        var deferring = false  // inside `steadyAudit`: failures are kept until the content is known to have held still
        var deferred: [String] = []  // the failures of the current attempt, by name
    }
    private static let flag = Flag()

    /// After an audit that reported an issue with no element: every text and button on screen with its frame, and a
    /// full-resolution screenshot ("fullres-", printed at full size by ci.yml) to measure each frame's contrast in.
    static func describeElementless(_ app: XCUIApplication, prefix: String, screen: String) -> XCTAttachment? {
        if flag.failed {
            // One evidence round (the lead, after run 47352586384): what the system showed when the audit failed, and
            // the screen right after it returned.
            flag.failed = false
            describeSystem(prefix: prefix, screen: screen)
            printShiftAll(app, prefix: prefix, screen: screen)
            if !flag.elementless {
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "fullres-after-\(prefix.lowercased())-\(screen.lowercased())"
                shot.lifetime = .keepAlways
                return shot
            }
        }
        guard flag.elementless else { return nil }
        flag.elementless = false
        return onScreen(app, prefix: prefix, screen: screen)
    }

    /// Every text, button and field on screen with its frame, then a full-resolution screenshot ("fullres-", printed
    /// at full size by ci.yml and compile.yml's probe): what an audit issue that names no element is read against.
    /// The shot's name has no spaces (the CI print loop splits find's output on them).
    static func onScreen(_ app: XCUIApplication, prefix: String, screen: String) -> XCTAttachment {
        let items = app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
            + app.textFields.allElementsBoundByIndex + app.secureTextFields.allElementsBoundByIndex
        for item in items where item.exists {
            let f = item.frame
            print("AUDIT-ELEMENTLESS-ON-SCREEN \(prefix) [\(screen)] type=\(item.elementType.rawValue) label='\(item.label.prefix(60))' value='\((item.value as? String ?? "").prefix(30))' id='\(item.identifier)' frame=(\(Int(f.minX)), \(Int(f.minY)), \(Int(f.width)), \(Int(f.height)))")
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        let name = "\(prefix)-\(screen)".lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" }
        shot.name = "fullres-" + String(name)
        shot.lifetime = .keepAlways
        return shot
    }

    /// Springboard at audit time: alerts, notification banners, and anything of it over the top 200 pt (a banner or
    /// alert sliding in would move or cover the app while the audit samples it).
    static func describeSystem(prefix: String, screen: String) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let time = Date().formatted(.iso8601)
        var found = 0
        func show(_ kind: String, _ items: [XCUIElement]) {
            for item in items.prefix(12) where item.exists {
                let f = item.frame
                found += 1
                print("AUDIT-SYSTEM \(prefix) [\(screen)] \(time) \(kind) type=\(item.elementType.rawValue) label='\(item.label.prefix(80))' id='\(item.identifier)' frame=(\(Int(f.minX)), \(Int(f.minY)), \(Int(f.width)), \(Int(f.height)))")
            }
        }
        show("alert", springboard.alerts.allElementsBoundByIndex)
        let banner = NSPredicate(format: "identifier CONTAINS[c] 'Notification' OR identifier CONTAINS[c] 'Banner' OR identifier CONTAINS[c] 'ShortLook'")
        show("banner", springboard.descendants(matching: .any).matching(banner).allElementsBoundByIndex)
        // Filtered here, not with a block predicate (XCUITest queries take format predicates).
        let labelled = springboard.staticTexts.allElementsBoundByIndex.prefix(40) + springboard.buttons.allElementsBoundByIndex.prefix(40)
        show("top", labelled.filter { $0.exists && $0.frame.minY < 200 && $0.frame.maxY > 0 && !$0.label.isEmpty })
        if found == 0 { print("AUDIT-SYSTEM \(prefix) [\(screen)] \(time) springboard shows no alert, banner or labelled element in the top 200 pt") }
    }

    /// The named element's frame when `evidence` took its screenshot beside its frame now (at audit time).
    static func printShift(_ element: XCUIElement?, frame: CGRect, prefix: String, screen: String) {
        let label = element?.label ?? ""
        let then = flag.framesAtEvidence[label].map { "\($0)" } ?? "not on screen by that label"
        let at = flag.evidenceAt.map { $0.formatted(.iso8601) } ?? "no evidence screenshot"
        print("AUDIT-EVIDENCE-SHIFT \(prefix) [\(screen)] label='\(label.prefix(60))' at evidence (\(at))=\(then) at audit (\(Date().formatted(.iso8601)))=\(frame)")
    }

    /// Run 47437996197: 'Test Connection' sat at y 557 at evidence and 577 at audit, with its frame still before the
    /// audit. Every text and button recorded at evidence time, beside its frame now (right after the audit), so the
    /// log says whether the whole page moved (all shifted alike: a scroll) or something grew (only those below it).
    static func printShiftAll(_ app: XCUIApplication, prefix: String, screen: String) {
        guard !flag.framesAtEvidence.isEmpty else { return }
        var same = 0
        let items = app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
            + app.textFields.allElementsBoundByIndex + app.textViews.allElementsBoundByIndex
        var seen = Set<String>()
        for item in items where item.exists {
            let label = item.label
            guard !label.isEmpty, !seen.contains(label), let then = flag.framesAtEvidence[label] else { continue }
            seen.insert(label)
            let now = item.frame
            if abs(now.minY - then.minY) <= 1, abs(now.height - then.height) <= 1 { same += 1; continue }
            print("AUDIT-EVIDENCE-SHIFT-ALL \(prefix) [\(screen)] label='\(label.prefix(60))' dy=\(Int((now.minY - then.minY).rounded())) dh=\(Int((now.height - then.height).rounded())) at evidence=\(then) after audit=\(now)")
        }
        let gone = flag.framesAtEvidence.keys.filter { !seen.contains($0) }.count
        print("AUDIT-EVIDENCE-SHIFT-ALL \(prefix) [\(screen)] unchanged=\(same) gone-or-renamed=\(gone)")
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
                record("[\(screen)] text under 4.5:1 (fix its colour in the app): \(names)")
                flag.failed = true
                return flag.deferring
            }
            if m.judged > 0, m.unmeasured.isEmpty {
                print("AUDIT-IGNORED (element-less contrast; every text measured 4.5:1 or more, lowest \(lowest); straddlers: \(straddlers); D-167) \(prefix) " + line)
                return true
            }
            print("\(prefix) (element-less contrast not settled: \(m.judged) text(s) judged, unmeasured: \(m.unmeasured.joined(separator: ", ")); lowest \(lowest); straddlers: \(straddlers)) " + line)
        }
        if element == nil { flag.elementless = true }
        flag.failed = true
        print("\(prefix) " + line)
        printShift(element, frame: frame, prefix: prefix, screen: screen)
        guard flag.deferring else { return false }
        record("\(prefix) [\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(frame)")
        return true
    }

    /// A failure now, or kept for `steadyAudit` to fail by name once it knows whether the content held still.
    private static func record(_ failure: String) {
        if flag.deferring { flag.deferred.append(failure) } else { XCTFail(failure) }
    }

    // MARK: - The steady audit (the lead, after run 47632254030)

    /// What the content did through an audit: held still, moved and then held still on a later attempt, or moved on
    /// every attempt. Run 47632254030 (Home's Setup card at the largest size): every element was 839 pt lower after
    /// the audit than at the evidence screenshot, and texts measured at 17.00 to 21.00:1 failed contrast.
    enum Steadiness: String { case still = "still", settled = "moved and settled", moving = "still moving" }

    struct Outcome {
        var steadiness: Steadiness
        var attempts: Int
        var failures: [String]  // by name, from the last attempt: each one still fails
    }

    /// Runs Apple's audit with `handle` (or `judge`, which returns a failure's words or nil), reading every labelled
    /// text's and button's frame before and after it. When the content moved, it is scrolled back to where it was
    /// before the audit and the audit runs again, up to twice more. Nothing is widened: every failure of the last
    /// attempt fails the test by name, with the case printed beside it (AUDIT-STEADY). Settle and evidence first,
    /// as every suite did, and the element-less description after.
    @discardableResult
    static func steadyAudit(_ app: XCUIApplication, for types: XCUIAccessibilityAuditType = .all, prefix: String,
                            screen: String, tabBar: CGRect, in test: XCTestCase, evidence name: String? = nil,
                            judge: (@Sendable (XCUIAccessibilityAuditIssue) -> String?)? = nil,
                            failNow: Bool = true) throws -> Outcome {
        // Through the audit's failures to what describes them, then stop: the suite's own setting comes back after.
        let continues = test.continueAfterFailure
        test.continueAfterFailure = true
        defer { test.continueAfterFailure = continues }
        // Where the time goes, per step (the lead, after the nightly 49441321361: Home's steps at the largest size cost
        // 100 to 200 s each): printed only, nothing judged on it.
        var clock = Date()
        var times: [String] = []
        func lap(_ part: String) {
            times.append("\(part) \(String(format: "%.1f", Date().timeIntervalSince(clock)))")
            clock = Date()
        }
        defer { print("AUDIT-STEADY-TIME \(prefix) [\(screen)] s: \(times.joined(separator: ", "))") }
        settle(app)
        lap("settle")
        test.add(evidence(app, name ?? "\(prefix)-\(screen)".lowercased()))
        lap("evidence")
        var outcome = Outcome(steadiness: .still, attempts: 0, failures: [])
        var everMoved = false
        var thrown: Error?
        for attempt in 1...3 {
            outcome.attempts = attempt
            let before = frames(app)
            lap("frames\(attempt)")
            flag.screen = nil  // measure the screen where this attempt finds it
            flag.deferred = []
            flag.deferring = true
            do {
                try app.performAccessibilityAudit(for: types) { issue in
                    guard let judge else {
                        return AuditRules.handle(issue, prefix: prefix, screen: screen, tabBar: tabBar)
                    }
                    if let failure = judge(issue) { AuditRules.keep(failure) }
                    return true
                }
                thrown = nil
            } catch {
                thrown = error
            }
            flag.deferring = false
            lap("audit\(attempt)")
            let failures = flag.deferred
            let after = frames(app)
            lap("frames-after\(attempt)")
            let move = movement(from: before, to: after)
            print("AUDIT-STEADY \(prefix) [\(screen)] attempt \(attempt): \(failures.count) failure(s); " + (move.moved
                ? "moved, median dy=\(Int(move.dy.rounded())) over \(move.count) labels" : "held still over \(move.count) labels"))
            outcome.failures = failures
            if !move.moved {
                outcome.steadiness = everMoved ? .settled : .still
                break
            }
            everMoved = true
            outcome.steadiness = .moving
            if failures.isEmpty || attempt == 3 { break }  // nothing to re-judge, or no attempt left
            scrollBack(app, by: move.dy, to: before)
            lap("scroll-back\(attempt)")
        }
        print("AUDIT-STEADY \(prefix) [\(screen)] \(outcome.steadiness.rawValue) after \(outcome.attempts) attempt(s), \(outcome.failures.count) failure(s)")
        if failNow {
            for failure in outcome.failures { XCTFail("\(failure) (content \(outcome.steadiness.rawValue))") }
        }
        if let shot = describeElementless(app, prefix: prefix, screen: screen) { test.add(shot) }
        lap("elementless")
        if let thrown { throw thrown }
        if failNow, !outcome.failures.isEmpty { throw Failed(screen: screen, outcome: outcome) }
        return outcome
    }

    struct Failed: Error, CustomStringConvertible {
        let screen: String
        let outcome: Outcome
        var description: String {
            "the audit of \(screen) failed (\(outcome.failures.count), content \(outcome.steadiness.rawValue) after \(outcome.attempts) attempt(s)); stopping"
        }
    }

    /// Kept by a `judge` closure: the closure runs inside the audit, where the outcome is not built yet.
    static func keep(_ failure: String) { flag.deferred.append(failure) }

    /// Every labelled text and button by label (the first of each), from one snapshot of the app.
    static func frames(_ app: XCUIApplication) -> [String: CGRect] {
        MainActor.assumeIsolated { framesOnMain(app) }
    }

    @MainActor
    private static func framesOnMain(_ app: XCUIApplication) -> [String: CGRect] {
        guard let root = try? app.snapshot() else { return [:] }
        var out: [String: CGRect] = [:]
        var stack = [root]
        while let node = stack.popLast() {
            if node.elementType == .staticText || node.elementType == .button, !node.label.isEmpty, !node.frame.isEmpty,
               out[node.label] == nil {
                out[node.label] = node.frame
            }
            stack.append(contentsOf: node.children)
        }
        return out
    }

    /// Whether any label in both reads moved or changed height by more than a point, and the median vertical move.
    static func movement(from before: [String: CGRect], to after: [String: CGRect]) -> (moved: Bool, dy: CGFloat, count: Int) {
        var moves: [CGFloat] = []
        var moved = false
        for (label, then) in before {
            guard let now = after[label] else { continue }
            moves.append(now.minY - then.minY)
            if abs(now.minY - then.minY) > 1 || abs(now.height - then.height) > 1 { moved = true }
        }
        moves.sort()
        return (moved, moves.isEmpty ? 0 : moves[moves.count / 2], moves.count)
    }

    /// Until two reads half a second apart agree; gives up at 600 s (F-ci-113).
    static func waitStill(_ app: XCUIApplication) {
        var last = frames(app)
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
            let now = frames(app)
            if !movement(from: last, to: now).moved { return }
            last = now
        }
        print("AUDIT-STEADY the screen was still moving after 600 s")
    }

    /// Drags the content back by `dy` (positive: it moved down, so it goes up), slow and held so it does not fling,
    /// in steps that fit between the bars, until the labels sit within 2 pt of `before` (at most 12 drags).
    private static func scrollBack(_ app: XCUIApplication, by dy: CGFloat, to before: [String: CGRect]) {
        var remaining = -dy  // the content's move still to make; negative is up
        for _ in 0..<12 {
            guard abs(remaining) > 2 else { break }
            let window = app.windows.firstMatch.exists ? app.windows.firstMatch.frame : app.frame
            let nav = app.navigationBars.firstMatch
            let top = max(window.minY + 100, nav.exists ? nav.frame.maxY : 0) + 30
            let bar = tabBarFrame(app)
            let bottom = (bar.isEmpty ? window.maxY - 100 : bar.minY) - 30
            let step = max(-(bottom - top), min(bottom - top, max(-300, min(300, remaining))))
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: step < 0 ? bottom : top))
            start.press(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: 0, dy: step + (step < 0 ? -12 : 12))),
                        withVelocity: .slow, thenHoldForDuration: 0.5)
            waitStill(app)
            remaining = -movement(from: before, to: frames(app)).dy
        }
        print("AUDIT-STEADY scrolled back by \(Int(dy.rounded())) pt; \(Int(abs(remaining).rounded())) pt off where the audit began")
        settle(app, timeout: 5)
    }
}
