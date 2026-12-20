// Runs on the macOS CI runner (Compile probes); not compiled in the Linux container.
import XCTest
import AmikaCore  // AuditRules.measure returns ContrastMeter.Measurement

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
        _ = app.staticTexts["bonjourHelp"].waitForExistence(timeout: 600)  // shown once discovery gives up; ends on the event (F-ci-113)
        record(app, screen: "Pair XXXL", position: "as opened")
        bringWhole(app, app.staticTexts["bonjourHelp.1"].firstMatch)
        record(app, screen: "Pair XXXL", position: "bonjourHelp.1 whole")
    }

    // The lead's question for the user's decision (after probe 47582191431): with every named element brought whole
    // into view and audited, how many named elements fail, by issue type? A sweep from the screen's top down, 200 pt
    // at a time; an audit runs at each position where a named element (an accessibility identifier) is whole in the
    // band that no earlier audit had whole. Element-attached issues are judged by AuditRules.handle (D-210, unchanged);
    // element-less ones are only counted. Evidence only: prints AUDIT-NAMED-* lines and never fails on what it finds.

    func testVoiceInDarkNamedElementsAuditedWhole() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaScheme", "dark"]
        app.launch()
        SettingsNav.open(.voice, in: app)
        sweep(app, screen: "Voice dark")
    }

    func testPairAtTheLargestSizeNamedElementsAuditedWhole() {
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
        _ = app.staticTexts["bonjourHelp"].waitForExistence(timeout: 600)  // shown once discovery gives up; ends on the event (F-ci-113)
        sweep(app, screen: "Pair XXXL")
    }

    func testMindDownloadAskAtTheLargestSizeNamedElementsAuditedWhole() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedMindDownload", "ask",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        SettingsNav.open(.mind, in: app)
        let link = app.buttons["mindDownloadLink"].firstMatch
        Reach.element(link, in: app)  // both ways: swipes up lost rows at this size (nightly 49032989540)
        guard link.exists else {
            XCTFail("Her Mind's download row not found at accessibilityXXXL")
            return
        }
        link.tap()
        _ = app.navigationBars["Her mind on this iPhone"].waitForExistence(timeout: 600)  // ends on the event (F-ci-113)
        sweep(app, screen: "Mind ask XXXL")
    }

    private func sweep(_ app: XCUIApplication, screen: String) {
        let started = Date()
        for _ in 0..<12 {  // to the top: stop once a drag moves nothing
            let before = MainActor.assumeIsolated { Self.layoutOnMain(app) }
            drag(app, by: 300)
            AuditRules.settle(app, timeout: 2)
            if MainActor.assumeIsolated({ Self.layoutOnMain(app) }) == before { break }
        }
        var seen = Set<String>()
        var covered = Set<String>()
        var failing: [String: Set<String>] = [:]  // issue type -> named elements that fail with it
        var ignored: [String: Set<String>] = [:]
        var elementless: [String: Int] = [:]
        var audits = 0
        var tried = Set<String>()
        for step in 0..<30 {
            AuditRules.settle(app, timeout: 3)
            let (top, bottom) = band(app)
            var named = MainActor.assumeIsolated { Self.namedOnMain(app) }
            // A named element that fits the band but is cut by an edge and was never audited whole: brought whole first
            // (probe 47601551918: Pair's help texts, 403 pt tall in a 487 pt band, were stepped past by the 200 pt drags).
            if let cut = named.first(where: { !covered.contains($0.0) && !tried.contains($0.0)
                    && $0.1.height <= bottom - top - 24 && $0.1.maxY > top && $0.1.minY < bottom
                    && !($0.1.minY >= top - 0.5 && $0.1.maxY <= bottom + 0.5) }) {
                tried.insert(cut.0)
                bringWhole(app, app.descendants(matching: .any)[cut.0].firstMatch)
                AuditRules.settle(app, timeout: 2)
                named = MainActor.assumeIsolated { Self.namedOnMain(app) }
                print("AUDIT-NAMED-BROUGHT [\(screen)] step \(step) \(cut.0) brought whole: \(named.first { $0.0 == cut.0 }?.1 ?? .zero)")
            }
            seen.formUnion(named.map { $0.0 })
            // Whole in the band, or taller than the band with its top in it (as much of it as the screen can show;
            // the lead's step for Pair's tall texts after probe 47591465151).
            let tall = named.filter { $0.1.height > bottom - top && $0.1.minY >= top - 0.5 && $0.1.minY < bottom }.map { $0.0 }
            let whole = named.filter { $0.1.minY >= top - 0.5 && $0.1.maxY <= bottom + 0.5 }.map { $0.0 } + tall
            if !tall.isEmpty { print("AUDIT-NAMED-TALL [\(screen)] step \(step) taller than the band, top in it: \(tall.sorted().joined(separator: ", "))") }
            let fresh = Set(whole).subtracting(covered)
            if !fresh.isEmpty, Date().timeIntervalSince(started) < 9 * 60 {  // three screens inside the probe's 31-minute stop
                audits += 1
                print("AUDIT-NAMED-POS [\(screen)] step \(step) band \(Int(top)) to \(Int(bottom)); whole: \(whole.sorted().joined(separator: ", "))")
                let tabBar = AuditRules.tabBarFrame(app)
                let box = Issues()
                do {
                    try app.performAccessibilityAudit { issue in
                        let type = issue.compactDescription
                        guard let element = issue.element, !element.frame.isEmpty else {
                            box.items.append((type, nil, false))
                            print("AUDIT-NAMED-ISSUE [\(screen)] step \(step) element-less: \(issue.compactDescription)")
                            return true
                        }
                        let name = element.identifier.isEmpty ? "'\(element.label.prefix(40))'" : element.identifier
                        let isIgnored = AuditRules.handle(issue, prefix: "AUDIT-NAMED-RULES", screen: screen, tabBar: tabBar)
                        box.items.append((type, name, isIgnored))
                        print("AUDIT-NAMED-ISSUE [\(screen)] step \(step) \(isIgnored ? "ignored by the rules" : "FAILS") \(name): \(issue.compactDescription) frame=\(element.frame)")
                        if !isIgnored {
                            // Everything the issue carries, and what lies under its frame, at the moment it is reported
                            // (the lead's question: what did the audit sample on a text measured 20:1 or more?).
                            AuditEvidenceUITests.describe(issue, element, in: XCUIApplication(), screen: screen, step: step)
                            // Named by its type, not `Self`: `Self` in an instance method is type(of: self), so it likely captured self
                            // into the `sending` handler (probe 47599288812 did not compile on it; the earlier fix alone did not help).
                            let shot = XCTAttachment(screenshot: element.screenshot())
                            shot.name = "named-fails-\(screen)-\(step)-\(name)"
                            shot.lifetime = .keepAlways
                            box.shots.append(shot)
                            let whole = XCTAttachment(screenshot: XCUIApplication().screenshot())  // not the captured app: the handler is `sending` (Swift 6, probe 47596702068)
                            whole.name = "named-fails-screen-\(screen)-\(step)-\(name)"
                            whole.lifetime = .keepAlways
                            box.shots.append(whole)
                        }
                        return true  // evidence only: counted here, never failed
                    }
                } catch {
                    print("AUDIT-NAMED-ISSUE [\(screen)] step \(step) the audit could not run: \(error)")
                }
                box.shots.forEach { add($0) }
                for (type, name, isIgnored) in box.items {
                    if let name {
                        if isIgnored { ignored[type, default: []].insert(name) } else { failing[type, default: []].insert(name) }
                    } else {
                        elementless[type, default: 0] += 1
                    }
                }
                covered.formUnion(whole)
            }
            let before = MainActor.assumeIsolated { Self.layoutOnMain(app) }
            drag(app, by: -200)
            AuditRules.settle(app, timeout: 2)
            if MainActor.assumeIsolated({ Self.layoutOnMain(app) }) == before { break }  // the foot of the screen
        }
        let failCount = Set(failing.values.flatMap { $0 }).count
        print("AUDIT-NAMED-SUM [\(screen)] \(audits) audit(s), \(Int(Date().timeIntervalSince(started))) s; named elements seen \(seen.count), audited whole \(covered.count), never whole: \(seen.subtracting(covered).sorted().joined(separator: ", ").isEmpty ? "none" : seen.subtracting(covered).sorted().joined(separator: ", "))")
        print("AUDIT-NAMED-SUM [\(screen)] named elements failing: \(failCount)" + failing.keys.sorted().map { "; \($0): \(failing[$0]!.sorted().joined(separator: ", "))" }.joined())
        print("AUDIT-NAMED-SUM [\(screen)] named, ignored by the rules: " + (ignored.isEmpty ? "none" : ignored.keys.sorted().map { "\($0): \(ignored[$0]!.sorted().joined(separator: ", "))" }.joined(separator: "; ")))
        print("AUDIT-NAMED-SUM [\(screen)] element-less issues: " + (elementless.isEmpty ? "none" : elementless.keys.sorted().map { "\($0) x\(elementless[$0]!)" }.joined(separator: "; ")))
    }

    /// Every element with an accessibility identifier and a frame, in one snapshot (element queries took 60 to 80 s
    /// per check on the runner, probe run 47575364050).
    @MainActor
    private static func namedOnMain(_ app: XCUIApplication) -> [(String, CGRect)] {
        guard let root = try? app.snapshot() else { return [] }
        var named: [(String, CGRect)] = []
        var stack = [root]
        while let node = stack.popLast() {
            if !node.identifier.isEmpty, !node.frame.isEmpty { named.append((node.identifier, node.frame)) }
            stack.append(contentsOf: node.children.reversed())
        }
        return named
    }

    /// The named elements' places as one string, to tell whether a drag moved the screen.
    @MainActor
    private static func layoutOnMain(_ app: XCUIApplication) -> String {
        namedOnMain(app).map { "\($0.0)@\(Int($0.1.minY))" }.joined(separator: ",")
    }

    private final class Issues: @unchecked Sendable {  // only touched on the test's thread
        var items: [(String, String?, Bool)] = []
        var shots: [XCTAttachment] = []
    }

    /// AUDIT-NAMED-DETAIL: the issue's type and both descriptions, the element's type, state and frame, the bars'
    /// frames, every switch and text whose frame meets it, and the measured contrast of the element's own pixels.
    private static func describe(_ issue: XCUIAccessibilityAuditIssue, _ element: XCUIElement, in app: XCUIApplication,
                                 screen: String, step: Int) {
        let f = element.frame
        let head = "AUDIT-NAMED-DETAIL [\(screen)] step \(step)"
        print("\(head) auditType=\(issue.auditType.rawValue) compact='\(issue.compactDescription)' detailed='\(issue.detailedDescription)'")
        print("\(head) element type=\(element.elementType.rawValue) id='\(element.identifier)' label='\(element.label.prefix(80))' value='\(String(describing: element.value ?? ""))' enabled=\(element.isEnabled) selected=\(element.isSelected) hittable=\(element.isHittable) frame=\(f)")
        let bar = app.navigationBars.firstMatch
        let tab = app.tabBars.firstMatch
        print("\(head) navigation bar=\(bar.exists ? bar.frame : .zero) tab bar=\(tab.exists ? tab.frame : .zero) window=\(app.windows.firstMatch.frame)")
        for kind in [("switch", app.switches), ("text", app.staticTexts), ("button", app.buttons)] {
            for other in kind.1.allElementsBoundByIndex where other.exists && other.frame.intersects(f) {
                print("\(head) under its frame: \(kind.0) id='\(other.identifier)' label='\(other.label.prefix(60))' frame=\(other.frame)")
            }
        }
        if let m = AuditRules.measure(element) {
            print("\(head) " + String(format: "measured %.2f:1 over %d line(s), text L=%.3f on L=%.3f", m.ratio, m.lines, m.text, m.background))
        } else {
            print("\(head) not measured (ContrastMeter found no text lines in its frame)")
        }
    }

    // The lead's check after probe 47591465151: Voice's Presence footer was named "Dynamic Type font sizes are
    // unsupported". Its height and its neighbouring footers' heights at the default size and at accessibilityXXXL:
    // grows, the text scales (the audit is wrong about it); does not grow, an app fault. Evidence only.
    func testVoiceFooterHeightsAtTheDefaultAndTheLargestSize() {
        var heights: [String: [String: CGFloat]] = [:]  // footer -> size -> height
        for size in ["default", "UICTContentSizeCategoryAccessibilityXXXL"] {
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaScheme", "dark"]
                + (size == "default" ? [] : ["-UIPreferredContentSizeCategoryName", size])
            app.launch()
            SettingsNav.open(.voice, in: app)
            var last = ""
            for _ in 0..<30 {
                AuditRules.settle(app, timeout: 2)
                for (label, frame) in MainActor.assumeIsolated({ Self.textsOnMain(app) }) where label.count >= 50 {
                    let key = String(label.prefix(50))
                    if heights[key]?[size] == nil {
                        heights[key, default: [:]][size] = frame.height
                        print("AUDIT-FOOTER-HEIGHT [Voice dark] (\(size)) '\(key)' height \(Int(frame.height)) width \(Int(frame.width)) y \(Int(frame.minY))")
                    }
                }
                // Texts, not named elements: Voice's first rows have no ids, so at XXXL a named-only layout never
                // changed and the loop stopped at the top (probe 47601551918: no footer seen at XXXL).
                let now = MainActor.assumeIsolated { Self.textsOnMain(app) }.map { "\($0.0)@\(Int($0.1.minY))" }.joined(separator: ",")
                if now == last { break }  // the foot of the screen
                last = now
                drag(app, by: -200)
            }
            app.terminate()
        }
        for key in heights.keys.sorted() {
            let d = heights[key]?["default"], x = heights[key]?["UICTContentSizeCategoryAccessibilityXXXL"]
            let verdict = (d != nil && x != nil) ? (x! > d! + 1 ? "grows" : "does NOT grow") : "seen at one size only"
            print("AUDIT-FOOTER-SUM [Voice dark] '\(key)' default \(d.map { "\(Int($0))" } ?? "-") XXXL \(x.map { "\(Int($0))" } ?? "-"): \(verdict)")
        }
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

    // The lead's step 2 after probe 47627209142: at the largest size the ready notice and the Setup card spanned
    // 2117 pt (notice top -642 to Hide 1475). The default path to Home with her mind landing (fakehost, as
    // EasySetupUITests walks it), then Home's span from one snapshot: the notice's top to Hide, and Home's first
    // text to its last element. Evidence: prints AUDIT-HOME-SPAN; fails only if Home or the notice never shows.
    func testHomeSpanWithTheReadyNoticeAtTheLargestSize() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaResetOnboarding", "-AmikaSeedMindDownload", "fakehost",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        reachAndTap(app, "onboardingNext")
        // Her look's step (first-run brief), offered only while no pack is kept on the simulator: Later.
        let later = app.buttons["onboardingLookLater"].firstMatch
        let agree = app.buttons["onboardingAgree"].firstMatch
        let started = Date()
        while !later.exists, !agree.exists, Date().timeIntervalSince(started) < 600 {  // R-97200
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        if later.exists { reachAndTap(app, "onboardingLookLater") }
        for id in ["onboardingAgree", "onboardingMindDownload", "onboardingAllow", "onboardingAllow",
                   "onboardingNext", "onboardingAddMac", "onboardingMacNotNow", "onboardingNext",
                   "onboardingNext",  // the helpline country (easy setup)
                   "onboardingFinish"] {
            reachAndTap(app, id)
        }
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 600), "Home after onboarding")
        let notice = app.descendants(matching: .any).matching(identifier: "mindReadyNoticeHome").firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 600), "her mind's ready notice on Home")
        AuditRules.waitStill(app)
        let span = MainActor.assumeIsolated { Self.homeSpanOnMain(app) }
        let noticeToHide = span.hide.map { "\(Int(($0 - span.notice).rounded())) pt (\(Int(span.notice)) to \(Int($0)))" } ?? "Hide not found"
        print("AUDIT-HOME-SPAN (accessibilityXXXL) notice to Hide \(noticeToHide); Home \(Int((span.last - span.first).rounded())) pt (\(Int(span.first)) to \(Int(span.last))); screen \(Int(app.windows.firstMatch.frame.height)) pt; notice \(span.noticeHeight) pt tall")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "home-span-xxxl"
        shot.lifetime = .keepAlways
        add(shot)
    }

    // The lead's bar for the Lite line (after nightly 49032989540): at accessibilityXXXL the line and its Download no
    // taller than a third of the window. Starts in the Lite state (-AmikaStartState lite, set before the first scene;
    // Compile 49060850008 walked the first run here instead, and left that state to the tests after it). Then the
    // line's size on Home, on Settings' root and on Pair (since Compile 49060850008's 35%: on Home only at this size),
    // and Pair's text-clipped audit (D-416: whether the unnamed "Text clipped" comes back).
    // Prints AUDIT-LITE-LINE and AUDIT-PAIR-CLIPPED; fails if a screen is never reached, if Home's line grows past the
    // accepted 35% (LiteLineReport.homeShareAtXXXL), or if the line shows on Settings' root or Pair at this size.
    func testLiteLineAndPairAtTheLargestSize() {
        resetToPlainAfterwards()
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaStartState", "lite",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 600), "Home after onboarding")
        XCTAssertTrue(app.staticTexts["liteBannerLine"].firstMatch.waitForExistence(timeout: 600), "the Lite line on Home")
        AuditRules.waitStill(app)
        let home = LiteLineReport.log(app, screen: "Home XXXL")
        XCTAssertLessThanOrEqual(home ?? 1, LiteLineReport.homeShareAtXXXL,
                                 "the Lite line on Home at accessibilityXXXL: 308 pt of 874 (35%) accepted, no taller")
        SettingsNav.root(in: app)
        AuditRules.waitStill(app)
        XCTAssertNil(LiteLineReport.log(app, screen: "Settings root XXXL"), "the Lite line is on Home only at this size")
        SettingsNav.open(.bridge, in: app)
        let pair = app.buttons["pairBridgeButton"].firstMatch
        guard Reach.element(pair, in: app) else {
            XCTFail("Pair Bridge not reached in Settings > Bridge & Pairing at accessibilityXXXL with the Lite line up")
            return
        }
        pair.tap()
        _ = app.staticTexts["bonjourHelp"].waitForExistence(timeout: 600)  // shown once discovery gives up (F-ci-113)
        AuditRules.waitStill(app)
        XCTAssertNil(LiteLineReport.log(app, screen: "Pair XXXL"), "the Lite line is on Home only at this size")
        let line = Reach.frame(of: app.staticTexts["liteBannerLine"].firstMatch) ?? .zero
        let count = Counter()
        do {
            try app.performAccessibilityAudit(for: .textClipped) { issue in
                let element = issue.element
                let frame = element?.frame ?? .zero
                let place = element == nil ? "no element" : frame.intersects(line) ? "inside the Lite line" : "outside the Lite line"
                print("AUDIT-PAIR-CLIPPED [Pair XXXL] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(frame) | \(place) (line \(line))")
                count.value += 1
                return true  // evidence only
            }
        } catch {
            print("AUDIT-PAIR-CLIPPED [Pair XXXL] the audit did not run: \(error)")
        }
        print("AUDIT-PAIR-CLIPPED [Pair XXXL] \(count.value) issue(s) with the Lite line at \(line)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "pair-xxxl-lite-line"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Scrolls until the button can be tapped (a margin drag, then a plain swipe, in turn), then taps it.
    private func reachAndTap(_ app: XCUIApplication, _ id: String) {
        let button = app.buttons[id].firstMatch
        _ = button.waitForExistence(timeout: 600)
        for i in 0..<14 where !(button.exists && button.isHittable) {
            if i % 2 == 0 { drag(app, by: -300) } else { app.swipeUp() }
        }
        XCTAssertTrue(button.exists && button.isHittable, "\(id) is not reachable")
        button.tap()
    }

    @MainActor
    private static func homeSpanOnMain(_ app: XCUIApplication) -> (first: CGFloat, last: CGFloat, notice: CGFloat, noticeHeight: Int, hide: CGFloat?) {
        guard let root = try? app.snapshot() else { return (0, 0, 0, 0, nil) }
        var first = CGFloat.greatestFiniteMagnitude, last = -CGFloat.greatestFiniteMagnitude
        var notice = CGFloat.greatestFiniteMagnitude, noticeBottom = -CGFloat.greatestFiniteMagnitude
        var hide: CGFloat?
        var stack = [root]
        while let node = stack.popLast() {
            let f = node.frame
            let bar = node.elementType == .tabBar || node.elementType == .navigationBar
            if !f.isEmpty, !bar, node.elementType == .staticText || node.elementType == .button {
                first = min(first, f.minY)
                last = max(last, f.maxY)
            }
            if node.identifier == "mindReadyNoticeHome", !f.isEmpty {
                notice = min(notice, f.minY)
                noticeBottom = max(noticeBottom, f.maxY)
            }
            if node.identifier == "setupCardHide", !f.isEmpty { hide = f.maxY }
            if !bar { stack.append(contentsOf: node.children) }
        }
        return (first, last, notice, Int((noticeBottom - notice).rounded()), hide)
    }
}
