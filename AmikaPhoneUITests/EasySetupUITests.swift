// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest
import AmikaCore

/// Easy setup (docs/briefs/easy-setup.md): a fresh install with no Mac and a fake model host
/// (`-AmikaSeedMindDownload fakehost`, AmikaPhone/Onboarding/FakeModelHost.swift) walks the default path to Home
/// without opening Settings. The host's log shows no request before the Download tap and one after; her mind's
/// progress line is on a later step; "Her mind is ready" shows when the fake download ends; the Setup card's Watch
/// row says the simulator's real state (printed: no Watch is faked here). The new screens pass Apple's accessibility
/// audit at the default and the largest text size, light and dark, with the shared AuditRules (unchanged, D-210).
final class EasySetupUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"

    /// Mac or Bridge wording, which a person who never paired a Mac must not read (the lead's gap check, 7 (a)).
    private static func speaksOfAMac(_ text: String) -> Bool {
        ["Mac", "Bridge", "PC is on"].contains { text.contains($0) }
    }
    /// The default path's Continue-style taps (AmikaCore EasySetupTests: tapsToFirstReply 8, tapsToHome 11; Health
    /// and Camera are asked at first use).
    private static let tapsToFirstReply = 8
    private static let tapsToHome = 11  // the helpline country screen added one, after the first reply

    private var taps = 0
    /// The section titles each audited group began with, by screen (the lead's condition on (b): Settings > Setup's
    /// later groups at the largest size are skipped only while Home audits the same sections in the same run).
    private var auditedTitles: [String: [String]] = [:]

    override func setUp() {
        continueAfterFailure = false
        taps = 0
        launched = nil
        sheetCover = nil
    }

    /// The app this test launched, ended by this test (the nightly 49441321361: "Failed to terminate" came at the next
    /// test's launch, after a test that ran out of budget, and that next test then took 1322 s). Ending it here puts a
    /// slow or failed terminate on the test that left the app running, with its time printed. A process that will not
    /// end can't be killed from inside the test; the next test's launch then fails by name rather than hanging.
    private var launched: XCUIApplication?

    override func tearDown() {
        if let app = launched {
            launched = nil
            let started = Date()
            let state: UInt = app.state.rawValue
            if app.state != .notRunning { app.terminate() }
            let ended: Bool = app.wait(for: .notRunning, timeout: 60)
            print("AUDIT-EASYSETUP-TIME [teardown] state \(state), terminated \(ended) after \(String(format: "%.1f", Date().timeIntervalSince(started))) s")
        }
        super.tearDown()
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaResetOnboarding", "-AmikaSeedMindDownload", "fakehost"] + arguments
        app.launch()
        launched = app
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "easy-setup-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Contrast first, on its own, then every other check (as CrisisUITests), each through AuditRules.steadyAudit:
    /// one audit of every type moved Home 419 pt between the evidence shot and the contrast samples (run 47629769364),
    /// and in run 47635913604 only the other checks moved it. steadyAudit reads every frame before and after, scrolls
    /// back and audits again when the content moved, and fails what is left by name (AUDIT-STEADY lines); no rule is
    /// widened, and a named contrast failure prints its measured ratio beside it (AUDIT-MEASURED, D-416).
    /// `measuredOn56`: where Apple's contrast audit has not completed at the largest size (the lead's call): a contrast
    /// pass that ends in -56 is replaced by the pixel measure of these elements (measureInstead), which fails the test
    /// under 4.5:1; a contrast pass that completes is used as it is, and the other pass always runs.
    /// `restore`: run after every pass (the nightly 49032989540: Home's 'other' pass scrolled the page 527 pt and left
    /// the notice's OK under the tab bar), so the next pass and the caller's tap start from the placed position.
    private func audit(_ app: XCUIApplication, _ screen: String, contrast: Bool = true,
                       measuredOn56: (why: String, elements: () -> [XCUIElement])? = nil,
                       restore: (() -> Void)? = nil, barEdge: Double? = nil) throws {
        let passes: [(String, XCUIAccessibilityAuditType)] = [("contrast", .contrast), ("other", XCUIAccessibilityAuditType.all.subtracting(.contrast))]
        // `barEdge`: Home's Show all sheet at the largest size only (the lead, after Compile 49082925229). A contrast
        // failure on an element crossing the navigation bar's lower edge is set aside, by geometry (AuditBarEdge),
        // with its measured ratio and frame; every other issue goes to the shared rules as before.
        func judge(_ screenPass: String, _ tabBar: CGRect) -> (@Sendable (XCUIAccessibilityAuditIssue) -> String?)? {
            guard let edge = barEdge else { return nil }
            return { issue in
                if issue.auditType == .contrast, let element = issue.element, element.exists {
                    let f: CGRect = element.frame
                    if AuditBarEdge.crosses(top: Double(f.minY), bottom: Double(f.maxY), edge: edge) {
                        let ratio: String = AuditRules.measure(element).map { String(format: "%.2f:1", $0.ratio) } ?? "not measured"
                        print("AUDIT-IGNORED (crosses the navigation bar's lower edge at y \(edge): the system bar's fade over its top, the Settings decision (b) limit; measured \(ratio)) AUDIT-EASYSETUP [\(screenPass)] frame=\(f)")
                        return nil
                    }
                }
                _ = AuditRules.handle(issue, prefix: "AUDIT-EASYSETUP", screen: screenPass, tabBar: tabBar)
                return nil
            }
        }
        for (pass, types) in passes where contrast || pass != "contrast" {
            // Up to two retries when the audit itself runs out of time: "Audit failed to complete in time" (code -56)
            // is the audit not finishing, not an issue on the screen, like PairingUITests' -902 retry. Onboarding's
            // -56 passed on a retry (F-ci-93); here it came twice in a row with no wait between (probe 47680948323, the
            // notice's contrast pass at both largest sizes, 0 failures each time, 24 then 22 labels). So each retry
            // first lets the screen settle, and each -56 lists what was on screen and how long the audit ran.
            var attempt: Int = 0
            let passStarted = Date()
            var measuredSeconds: Double = 0
            while true {
                let started = Date()
                let suffix: String = attempt == 0 ? "" : "-retry\(attempt)"
                let evidence: String = "easy-setup-\(screen)-\(pass)\(suffix)"
                do {
                    try AuditRules.steadyAudit(app, for: types, prefix: "AUDIT-EASYSETUP", screen: "\(screen)-\(pass)",
                                               tabBar: auditTabBar(app), in: self, evidence: evidence,
                                               judge: judge("\(screen)-\(pass)", auditTabBar(app)))
                    break
                } catch let error as NSError where error.domain == "com.apple.xcode.xctest.accessibilityAudit" && error.code == -56
                            && pass == "contrast" && measuredOn56 != nil {
                    let seconds: Int = Int(Date().timeIntervalSince(started).rounded())
                    print("AUDIT-EASYSETUP-RETRY [\(screen)-\(pass)] -56 after \(seconds) s: measured instead")
                    let measureStarted = Date()
                    measureInstead(app, screen, measuredOn56!.elements(), why: measuredOn56!.why)
                    measuredSeconds = Date().timeIntervalSince(measureStarted)
                    break
                } catch let error as NSError where error.domain == "com.apple.xcode.xctest.accessibilityAudit" && error.code == -56 && attempt < 2 {
                    attempt += 1
                    let seconds: Int = Int(Date().timeIntervalSince(started).rounded())
                    print("AUDIT-EASYSETUP-RETRY [\(screen)-\(pass)] -56 after \(seconds) s, retry \(attempt) of 2: \(error.localizedDescription)")
                    add(AuditRules.onScreen(app, prefix: "EASYSETUP", screen: "\(screen)-\(pass)-timeout\(attempt)"))
                    AuditRules.settle(app)
                    waitStill(app, [])
                }
            }
            let auditSeconds: Double = Date().timeIntervalSince(passStarted) - measuredSeconds
            let restoreStarted = Date()
            restore?()
            print("AUDIT-EASYSETUP-STEP [\(screen)-\(pass)] s: audit \(String(format: "%.1f", auditSeconds)) (\(attempt) retries), "
                  + "pixel measure \(String(format: "%.1f", measuredSeconds)), restore \(String(format: "%.1f", Date().timeIntervalSince(restoreStarted)))")
            try withinBudget("\(screen)-\(pass)")
        }
    }

    /// A deadline the audit tests check between steps (the nightly 49032989540: one test took 623 s and, on its retry,
    /// 2157 s, every step 3 to 5 times slower than the first try, no one step hanging; the step's 115-minute limit then
    /// ended every test after it). xcodebuild runs with no test timeouts, so executionTimeAllowance alone does nothing;
    /// this fails the test by name with where the time went. Passing runs: 963 s (LargestLight, Compile 47744152816),
    /// 745 s (LargestDark, the nightly).
    /// 900 s fails a whole audit test (the lead's line for splitting it, 15 minutes), 600 s is its target. The largest
    /// size runs in two parts (the lead, after Compile 49059247519: 863 s for the whole Light test), each failing past
    /// 600 s with a 500 s target. Printed with each step.
    private static let auditBudget: TimeInterval = 900
    private var budget: (fail: TimeInterval, target: TimeInterval) = (900, 600)
    private var budgetStarted: Date = Date()
    private var budgetSteps: [String] = []
    private struct OutOfTime: Error, CustomStringConvertible { let description: String }

    private func withinBudget(_ step: String) throws {
        let seconds: Int = Int(Date().timeIntervalSince(budgetStarted).rounded())
        budgetSteps.append("\(step) \(seconds)")
        print("AUDIT-EASYSETUP-TIME [\(step)] at \(seconds) s (target \(Int(budget.target)), budget \(Int(budget.fail)))")
        guard Double(seconds) > budget.fail else { return }
        let why = "past the \(Int(budget.fail)) s budget at \(step): steps (s from start) \(budgetSteps.joined(separator: ", "))"
        XCTFail(why)
        throw OutOfTime(description: why)
    }

    /// Scrolls the control into reach, then taps it; `counts`: one of the default path's taps.
    private func tap(_ app: XCUIApplication, _ id: String, counts: Bool = true,
                     file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id].firstMatch
        _ = button.waitForExistence(timeout: 10)
        for i in 0..<14 where !(button.exists && button.isHittable) { scrollUp(app, i) }
        XCTAssertTrue(button.exists && button.isHittable, "\(id) is not reachable", file: file, line: line)
        button.tap()
        if counts { taps += 1 }
    }

    /// The lead's no-Mac walk: with no Mac set up, no screen names the Bridge, and the Mac only where the design offers
    /// it as optional (the Mac step, the Setup card's row, its Add button). Two filtered queries, no whole-tree read.
    private static let optionalMacLabels: Set<String> = [
        "Your Mac (optional)", "Mac (optional)", "Add my Mac", "Just my iPhone and Watch",
        "Amika works with just your iPhone and Watch. A Mac can add a bigger brain and your mail, now or later.",
        // The Digest's and Camera's made-up demos offer the Mac (DemoMode.digestNote, DemoMode.lookLine,
        // LookWithMe.needsMac; the same set the AmikaCore no-Mac test allows). Compile 49017790121 saw the Digest's.
        "Made-up messages, to show how it works. Add your Mac in Settings to see yours.",
        "Made up: I can't see yet. Add your Mac in Settings, Setup and ask me to look.",
        "I can't see yet: looking needs your Mac. Add it in Settings, Setup, then Look and I'll tell you what I see.",
    ]
    /// The demo badge and its note can read as one element: "Demo, <note>". Only that exact prefix is taken off.
    private static func allowed(_ label: String) -> Bool {
        optionalMacLabels.contains(label)
            || (label.hasPrefix("Demo, ") && optionalMacLabels.contains(String(label.dropFirst("Demo, ".count))))
    }
    private func assertNoMacWords(_ app: XCUIApplication, _ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        // A new predicate per query: one NSPredicate sent to two queries is a data race to Swift 6 (Compile 47766809809).
        func names() -> NSPredicate { NSPredicate(format: "label CONTAINS 'Bridge' OR label CONTAINS 'Mac'") }
        let found: [String] = (app.staticTexts.matching(names()).allElementsBoundByIndex
            + app.buttons.matching(names()).allElementsBoundByIndex).map { $0.label }
        let wrong: [String] = found.filter { !Self.allowed($0) }
        print("AUDIT-EASYSETUP-NOMAC [\(screen)] Mac or Bridge labels: \(found), not allowed: \(wrong)")
        XCTAssertTrue(wrong.isEmpty, "\(screen) names a Mac or the Bridge with no Mac set up: \(wrong)", file: file, line: line)
    }

    private func waitForTitle(_ app: XCUIApplication, _ title: String, file: StaticString = #filePath, line: UInt = #line) {
        let step = app.staticTexts.matching(NSPredicate(format: "identifier == 'onboardingTitle' AND label == %@", title)).firstMatch
        let shown = step.waitForExistence(timeout: 10)
        XCTAssertTrue(shown, "the step '\(title)' did not show", file: file, line: line)
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Scrolls down until the element is on screen (Home's cards sit below her face).
    /// One page scroll, dragged at the screen's right margin: a swipe at the centre can land on a text field that
    /// scrolls itself (the Bridge address grows to three lines), and at the largest size the page then never moves.
    /// Every other try is a plain swipe (run 47595983857: at the largest size in light mode the margin drag alone never
    /// reached onboardingAgree, though it did in dark mode).
    private func scrollUp(_ app: XCUIApplication, _ attempt: Int = 0) {
        if attempt % 2 == 1 { app.swipeUp(); return }
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.75))
        from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.3)))
    }

    /// The top of the safe area on the probe's iPhone Pro Max simulators (the clock sits at y 22-42, run 9a41a0d).
    private static let topSafe: CGFloat = 62

    /// Where an audited element is judged on the palette: below the top safe area plus the edge band, above the tab
    /// bar's top less the edge band (lead, probe 47610355484; D-210: placed, no rule widened).
    private func clearZone(_ app: XCUIApplication) -> (top: CGFloat, bottom: CGFloat) {
        let window = app.windows.firstMatch.frame
        let floor = zoneFloor(window: window, tabBar: AuditRules.tabBarFrame(app))
        return (window.minY + Self.topSafe + AuditRules.bottomEdgeBand, floor.bottom)
    }

    /// A large sheet over the tab bar, set only after the same run found the tab bar not hittable under it (the lead's
    /// ruling (b), after Compile 49596890056), with the top of any bar found at the sheet's bottom edge.
    private struct SheetCover { let bottomBarTop: CGFloat? }
    private var sheetCover: SheetCover?

    /// The screen's floor and the zone's bottom (AuditZone): the tab bar's top less the band; inside a sheet that covers
    /// the tab bar, the sheet's own floor.
    private func zoneFloor(window: CGRect, tabBar: CGRect) -> (floor: CGFloat, bottom: CGFloat) {
        let z = AuditZone.bottom(windowBottom: Double(window.maxY), tabBarTop: tabBar.isEmpty ? nil : Double(tabBar.minY),
                                 band: Double(AuditRules.bottomEdgeBand), sheetCoversTabBar: sheetCover != nil,
                                 sheetBottomBarTop: sheetCover?.bottomBarTop.map { Double($0) })
        return (CGFloat(z.floor), CGFloat(z.bottom))
    }

    /// The tab bar the audit's rules judge against: none while a sheet covers it, so what sits over the covered bar is
    /// judged like the rest of the sheet (handle sets aside contrast past a bar's top).
    private func auditTabBar(_ app: XCUIApplication) -> CGRect {
        sheetCover == nil ? AuditRules.tabBarFrame(app) : .zero
    }

    /// Frames at rest, the tab bar's with them: identical reads every 0.5 s for `quiet` seconds, polled up to `timeout`
    /// (bounded), else a failure with the frames. Run 9697a95 moved every element by 25 pt about 5 s after the page was
    /// shown (32 pt in run 9a41a0d), the greeting far above the card too: the scroll offset, not a row, which a 0.5 s
    /// check cannot see. Suspected: the tab bar (.onScrollDown) growing back after our drags; the bar's frame is printed.
    /// The rest needed right after this test's own slow drag (released after a 0.3 s hold): 4 identical reads 0.5 s
    /// apart. Compile 49059247519 (light, XXXL): no frame changed during any 6 s wait (no "moved" line in the whole
    /// run), and the 6 s quiet per drag was most of each placement (44 s of 58 s for the notice). A first wait, after a
    /// reveal or an audit, keeps the 6 s quiet (the 25-32 pt shift about 5 s after a page was shown, run 9697a95).
    private static let quietAfterDrag: TimeInterval = 2

    private func waitStill(_ app: XCUIApplication, _ elements: [XCUIElement], quiet: TimeInterval = 6,
                           timeout: TimeInterval = 20, keys known: [(id: String, label: String)]? = nil) {
        // First run has no tab bar: reading a missing element's frame fails the test (probe 47693731443, the
        // mind step's -56 retry), so the bar is watched only when it is there.
        // Each read is one snapshot of the tree (the lead, after Compile 49059247519), not a frame query per watched
        // element: the elements are found in it by identifier, else by label, the first in tree order as firstMatch
        // finds them, and the tab bar by its type. Their keys are read once, or passed in by a placement that read them
        // (the nightly 49441321361: each key is two element queries, seconds each on that runner, on every call).
        let keys: [(id: String, label: String)] = known ?? elements.map { ($0.identifier, $0.label) }
        func read() -> [CGRect] {
            let tree: [SnapNode] = snapshotNodes(app)
            let found: [CGRect] = keys.map { key in
                tree.first { key.id.isEmpty ? $0.label == key.label : $0.identifier == key.id }?.frame ?? .zero
            }
            return found + [tree.first { $0.type == XCUIElement.ElementType.tabBar.rawValue }?.frame ?? .zero]
        }
        var last = read()
        var stillSince = Date()
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            _ = XCTWaiter().wait(for: [XCTestExpectation(description: "a frame read 0.5 s on")], timeout: 0.5)
            let now = read()
            if now != last {
                print("AUDIT-EASYSETUP-PLACE moved: \(last) -> \(now)")
                last = now
                stillSince = Date()
            } else if Date().timeIntervalSince(stillSince) >= quiet {
                return
            }
        }
        XCTFail("still moving after \(Int(timeout)) s: \(last)")
    }

    /// One slow drag held before release (so it doesn't fling), moving the content by `shift` (> 0: down), at most 300.
    /// The first ~10 pt of a drag go to the scroll view's touch slop: run 47668832631 asked 107.3 pt and moved 97.3,
    /// and drags of 4.7 and 10 pt moved nothing. So the drag is longer than `shift` by that slop.
    /// `window`: the window's frame when the caller has just read it (one query fewer each).
    private func drag(_ app: XCUIApplication, by shift: CGFloat, window known: CGRect? = nil) {
        guard abs(shift) >= 0.5 else { return }
        let slop: CGFloat = shift > 0 ? 10 : -10
        let step: CGFloat = max(-300, min(300, shift + slop))
        let window: CGRect = known ?? app.windows.firstMatch.frame
        let x: CGFloat = window.maxX - 12
        let y0: CGFloat = window.midY - step / 2
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: x, dy: y0)).press(
            forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: x, dy: y0 + step)),
            withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// No text or button next to the group may sit across an edge of the clear zone. Above: Apple's audit failed
    /// contrast on Home's notice 'OK' at y -27 (run 47647807041, measured 20.30:1, the page still) when the screen's
    /// top edge clipped it. Below: it failed 'Hide' at y 739...791 (run 47668832631, measured 16.84:1, the page still),
    /// wholly between the zone's bottom and the tab bar, in the bar's edge band. The element just above the group is
    /// moved wholly inside the zone or wholly off screen; the one just below, wholly inside the zone or wholly under
    /// the tab bar; the smaller move that keeps the group in the zone is taken. Every element is still audited
    /// wherever it is wholly on screen and above the tab bar (the lead, after run 47647807041). Not an ignore.
    /// Returns whether the page ended at rest (false only when its last move was not followed by a wait).
    /// `still`: the caller has just waited for rest, so the first round reads at once.
    @discardableResult
    private func clearTheEdges(_ app: XCUIApplication, _ span: Span, _ name: String, still: Bool = false) -> Bool {
        for round in 0..<4 {
            if round > 0 {
                timed("still") { waitStill(app, [span.first], quiet: Self.quietAfterDrag, keys: [span.firstKey]) }
            } else if !still {
                timed("still") { waitStill(app, [span.first], keys: [span.firstKey]) }
            }
            // The window, the tab bar and the group's two ends from one snapshot (the nightly 49441321361).
            let now = readSpan(app, span)
            let zone = now.zone
            let window: CGRect = now.window
            let floor: CGFloat = now.floor
            let groupTop: CGFloat = now.top
            let groupEnd: CGFloat = now.end
            // One snapshot of the tree, not a frame query per element: Compile 49050320424 (light, XXXL, the notice up)
            // spent about 150 s per placement here, where each element's frame was its own query.
            let frames: [CGRect] = timed("snapshot") { textAndButtonFrames(app) }
            var cut: CGRect?    // the lowest one across the screen's top edge, above the group
            var band: CGRect?   // the union of those below the group, between the zone's bottom and the tab bar
            for f in frames {
                let above: Bool = f.maxY <= groupTop + 0.5 && f.minY < window.minY && f.maxY > window.minY
                if above, f.maxY > (cut?.maxY ?? -CGFloat.infinity) { cut = f }
                let afterGroup: Bool = f.minY >= groupEnd - 0.5
                let inBand: Bool = f.maxY > zone.bottom && f.minY < floor
                let notUnderBar: Bool = f.maxY <= floor + 1  // handle ignores what reaches past floor + 1 (D-25)
                if afterGroup, inBand, notUnderBar {
                    if let u = band { band = u.union(f) } else { band = f }
                }
            }
            // Candidate moves (> 0: the content down), each kept only when the group stays in the zone.
            var shifts: [CGFloat] = []
            let what: String
            if let f = cut {
                what = "the element at \(f) cut by the top edge, moved wholly into the zone / off screen"
                let into: CGFloat = zone.top - f.minY
                let off: CGFloat = window.minY - f.maxY - 2
                shifts = [into, off]
            } else if let f = band {
                what = "the texts at \(f) in the band above the tab bar, moved wholly into the zone / under the bar"
                let into: CGFloat = zone.bottom - f.maxY - 2
                let under: CGFloat = floor - f.minY + 2
                shifts = [into, under]
            } else {
                return true
            }
            var best: CGFloat?
            for shift in shifts {
                let top: CGFloat = groupTop + shift
                let bottom: CGFloat = groupEnd + shift
                let keeps: Bool = top >= zone.top && bottom <= zone.bottom
                if keeps, abs(shift) < abs(best ?? CGFloat.infinity) { best = shift }
            }
            guard let shift = best else {
                print("AUDIT-EASYSETUP-PLACE [\(name)] \(what): neither keeps the group \(groupTop)...\(groupEnd) in the zone")
                return true
            }
            print("AUDIT-EASYSETUP-PLACE [\(name)] \(what): shift \(shift)")
            timed("drag") { drag(app, by: shift, window: window) }
        }
        return false
    }

    /// Every text's and button's frame (height > 0) from one snapshot of the app. snapshot() is main-actor isolated
    /// and its result not Sendable (CI run 47259536886, DynamicTypeUITests): only frames come out.
    private func textAndButtonFrames(_ app: XCUIApplication) -> [CGRect] {
        MainActor.assumeIsolated { Self.textAndButtonFramesOnMain(app) }
    }

    @MainActor
    private static func textAndButtonFramesOnMain(_ app: XCUIApplication) -> [CGRect] {
        guard let root = try? app.snapshot() else { return [] }
        var frames: [CGRect] = []
        var stack = [root]
        while let node = stack.popLast() {
            if node.elementType == .staticText || node.elementType == .button, node.frame.height > 0 {
                frames.append(node.frame)
            }
            stack.append(contentsOf: node.children)
        }
        return frames
    }

    /// One element of a snapshot, as plain values (snapshot() is main-actor isolated and not Sendable), in tree order.
    private struct SnapNode: Sendable {
        let type: UInt
        let label: String
        let identifier: String
        let frame: CGRect
    }

    private func snapshotNodes(_ app: XCUIApplication) -> [SnapNode] {
        MainActor.assumeIsolated { Self.snapshotNodesOnMain(app) }
    }

    @MainActor
    private static func snapshotNodesOnMain(_ app: XCUIApplication) -> [SnapNode] {
        guard let root = try? app.snapshot() else { return [] }
        var out: [SnapNode] = []
        var stack = [root]
        while let node = stack.popLast() {
            out.append(SnapNode(type: node.elementType.rawValue, label: node.label, identifier: node.identifier, frame: node.frame))
            stack.append(contentsOf: node.children.reversed())  // tree order, as a query walks it
        }
        return out
    }

    /// The texts and buttons of one snapshot (height > 0), in tree order.
    private func textAndButtonNodes(_ app: XCUIApplication) -> [SnapNode] {
        let kinds: Set<UInt> = [XCUIElement.ElementType.staticText.rawValue, XCUIElement.ElementType.button.rawValue]
        return snapshotNodes(app).filter { kinds.contains($0.type) && $0.frame.height > 0 }
    }

    /// The element for one snapshot node: the k-th of its type with its label, k counted in tree order. Checked against
    /// the snapshot's frame; when they differ (the tree changed, or the order is not the query's), the old way: every
    /// text and button read, the one at that frame taken, and said.
    private func element(for node: SnapNode, in nodes: [SnapNode], _ app: XCUIApplication) -> XCUIElement {
        let type = XCUIElement.ElementType(rawValue: node.type) ?? .any
        let same: [SnapNode] = nodes.filter { $0.type == node.type && $0.label == node.label }
        let k: Int = same.firstIndex { $0.frame == node.frame } ?? 0
        let built = app.descendants(matching: type).matching(NSPredicate(format: "label == %@", node.label)).element(boundBy: k)
        let f: CGRect = built.exists ? built.frame : .zero
        if abs(f.minY - node.frame.minY) <= 1, abs(f.minX - node.frame.minX) <= 1 { return built }
        print("AUDIT-EASYSETUP-PLACE '\(node.label)' at \(node.frame) built at \(f): found by frame instead")
        let all: [XCUIElement] = app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
        return all.first { $0.frame == node.frame } ?? built
    }

    /// Seconds per part of the placement in progress (still, snapshot, drag), printed by place() as a TIMING line.
    private var placeTiming: [String: TimeInterval] = [:]
    private func timed<T>(_ part: String, _ body: () -> T) -> T {
        let started = Date()
        let result = body()
        placeTiming[part, default: 0] += Date().timeIntervalSince(started)
        return result
    }

    /// What a placement watches: its two elements and their keys, read once per placement (identifier, label and
    /// type: three queries each), and whether the span ends at the last one's top.
    private struct Span {
        let first: XCUIElement
        let last: XCUIElement
        let firstKey: (id: String, label: String)
        let lastKey: (id: String, label: String)
        let types: (first: UInt, last: UInt)
        let upToLastsTop: Bool
    }

    private func makeSpan(_ first: XCUIElement, _ last: XCUIElement, upToLastsTop: Bool) -> Span {
        timed("query") {
            Span(first: first, last: last, firstKey: (first.identifier, first.label), lastKey: (last.identifier, last.label),
                 types: (first.elementType.rawValue, last.elementType.rawValue), upToLastsTop: upToLastsTop)
        }
    }

    /// One read of what a placement needs, from one snapshot: the window, the tab bar, the span's top and end, and the
    /// clear zone (as clearZone works it out). The nightly 49441321361 (light, XXXL): a placement took 110 s with 10 s of
    /// drags, 0.5 s of snapshots and 49 s of rest; the rest was frame queries, seconds each on that runner, and a
    /// clearZone was three of them. An element is taken from the snapshot only where its identifier (else its label)
    /// and its type match one node alone; otherwise its own frame query, timed as "query".
    private struct Read {
        let window: CGRect
        let tabBar: CGRect
        let floor: CGFloat  // what the bottom band sits above: the tab bar's top, or the sheet's floor
        let top: CGFloat
        let end: CGFloat
        let zone: (top: CGFloat, bottom: CGFloat)
    }

    private func readSpan(_ app: XCUIApplication, _ span: Span) -> Read {
        let nodes: [SnapNode] = timed("snapshot") { snapshotNodes(app) }
        let windowType: UInt = XCUIElement.ElementType.window.rawValue
        let barType: UInt = XCUIElement.ElementType.tabBar.rawValue
        let window: CGRect = nodes.first { $0.type == windowType }?.frame ?? timed("query") { app.windows.firstMatch.frame }
        let bar: CGRect = nodes.first { $0.type == barType }?.frame ?? .zero
        func frame(_ key: (id: String, label: String), _ type: UInt, _ element: XCUIElement) -> CGRect {
            let matches: [SnapNode] = nodes.filter { node in
                node.type == type && (key.id.isEmpty ? node.label == key.label : node.identifier == key.id)
            }
            if matches.count == 1, !(key.id.isEmpty && key.label.isEmpty) { return matches[0].frame }
            return timed("query") { element.frame }
        }
        let first: CGRect = frame(span.firstKey, span.types.first, span.first)
        let last: CGRect = frame(span.lastKey, span.types.last, span.last)
        let floor = zoneFloor(window: window, tabBar: bar)
        let zone = (top: window.minY + Self.topSafe + AuditRules.bottomEdgeBand, bottom: floor.bottom)
        return Read(window: window, tabBar: bar, floor: floor.floor, top: first.minY,
                    end: span.upToLastsTop ? last.minY : last.maxY, zone: zone)
    }

    /// Scrolls by the exact difference (a slow drag held before release, so it doesn't fling) until `first`'s top and
    /// `last`'s bottom lie in the clear zone, centring the span; then waits for rest and asserts it, printing the numbers.
    private func place(_ app: XCUIApplication, _ first: XCUIElement, _ last: XCUIElement, _ name: String,
                       upToLastsTop: Bool = false) {
        // Up to three rounds: a short drag of the edges' move can land as a fling (probe 47737368071, light: a -15 pt
        // move took the page about 150 pt and the group out of the zone), so the span is centred again after it.
        let started = Date()
        placeTiming = [:]
        let span = makeSpan(first, last, upToLastsTop: upToLastsTop)
        let keys = [span.firstKey, span.lastKey]
        var dragged = false  // whether this placement has moved the page yet
        for round in 0..<3 {
            var still = false
            for _ in 0..<6 {
                timed("still") { waitStill(app, [first, last], quiet: dragged ? Self.quietAfterDrag : 6, keys: keys) }
                still = true
                let now = readSpan(app, span)
                if now.top >= now.zone.top, now.end <= now.zone.bottom { break }
                let shift = (now.zone.top + now.zone.bottom) / 2 - (now.top + now.end) / 2  // > 0 moves the content down
                timed("drag") { drag(app, by: shift, window: now.window) }
                still = false
                dragged = true
            }
            // A wait only after a move: each waitStill is 6 s of rest at least, and three per placement were the floor.
            if !still { timed("still") { waitStill(app, [first, last], quiet: Self.quietAfterDrag, keys: keys) } }
            if !clearTheEdges(app, span, name, still: true) {
                timed("still") { waitStill(app, [first, last], quiet: Self.quietAfterDrag, keys: keys) }
            }
            dragged = true  // the edges' round may have moved it; any later wait follows a drag
            let now = readSpan(app, span)
            if now.top >= now.zone.top, now.end <= now.zone.bottom { break }
            print("AUDIT-EASYSETUP-PLACE [\(name)] round \(round + 1): \(now.top)...\(now.end) left the zone after the edges' move: placed again")
        }
        let now = readSpan(app, span)
        let parts: String = placeTiming.keys.sorted().map { String(format: "%@ %.1f s", $0, placeTiming[$0] ?? 0) }.joined(separator: ", ")
        print(String(format: "AUDIT-EASYSETUP-TIMING [%@] place %.1f s (target 20): ", name, Date().timeIntervalSince(started)) + parts)
        print("AUDIT-EASYSETUP-PLACE [\(name)] span \(now.top)...\(now.end) in zone \(now.zone.top)...\(now.zone.bottom), tab bar \(now.tabBar)")
        XCTAssertTrue(now.top >= now.zone.top && now.end <= now.zone.bottom,
                      "\(name): \(now.top)...\(now.end) not in \(now.zone.top)...\(now.zone.bottom)")
    }

    /// place() again only when the element has left the clear zone: a full place() reads every text's frame and waits
    /// for rest three times, 25 s at best and 2.5 min on a slow runner even when nothing moved (Compile 49050320424,
    /// light: the restores pushed the two largest audits past the probe's 31-minute stop). At rest, one snapshot read.
    private func placeIfMoved(_ app: XCUIApplication, _ element: XCUIElement, _ name: String) {
        let started = Date()
        placeTiming = [:]
        let span = makeSpan(element, element, upToLastsTop: false)
        // A page still scrolling after the audit is not read as placed.
        timed("still") { waitStill(app, [element], keys: [span.firstKey]) }
        let now = readSpan(app, span)
        if now.top >= now.zone.top, now.end <= now.zone.bottom {
            let parts: String = placeTiming.keys.sorted().map { String(format: "%@ %.1f s", $0, placeTiming[$0] ?? 0) }.joined(separator: ", ")
            print(String(format: "AUDIT-EASYSETUP-TIMING [%@] restore %.1f s (target 20): still placed, ", name, Date().timeIntervalSince(started)) + parts)
            print("AUDIT-EASYSETUP-PLACE [\(name)] still placed: \(now.top)...\(now.end) in zone \(now.zone.top)...\(now.zone.bottom)")
            return
        }
        print("AUDIT-EASYSETUP-PLACE [\(name)] moved to \(now.top)...\(now.end), out of zone \(now.zone.top)...\(now.zone.bottom): placed again")
        place(app, element, element, name)
    }

    /// Audits from `anchors[0]` through `end` in consecutive groups that each fit the clear zone, each cut at an
    /// anchor's top (a section's start), the last ending at `end`'s bottom; one group when it all fits.
    /// Where Apple's contrast audit does not complete (-56) at the largest size (the lead's call, probes 47686809951 and
    /// 47693731443): a tool that does not finish, not a finding waived. Each text and button is measured from this
    /// screen's own pixels instead (ContrastMeter, 4.5:1, as AuditRules does for element-less issues) and its tokens in
    /// AmikaCore; the caller still runs every other audit check.
    private func measureInstead(_ app: XCUIApplication, _ screen: String, _ elements: [XCUIElement], why: String) {
        print("AUDIT-IGNORED (Apple's contrast audit does not complete on this screen at this size: \(why)) AUDIT-EASYSETUP [\(screen)-contrast]")
        for element in elements where element.exists {
            let f: CGRect = element.frame
            guard let m = AuditRules.measure(element) else {
                XCTFail("\(screen): '\(element.label)' at \(f) could not be measured")
                continue
            }
            let line: String = String(format: "%.2f:1 over %d line(s), text L=%.3f on L=%.3f", m.ratio, m.lines, m.text, m.background)
            print("AUDIT-MEASURED AUDIT-EASYSETUP [\(screen)-contrast] \(line): '\(element.label)' at \(f)")
            XCTAssertGreaterThanOrEqual(m.ratio, ContrastMeter.required, "\(screen): '\(element.label)' \(line)")
        }
    }

    /// The frames of the navigation bars' own texts and buttons (a back button, the inline title): fixed, not content.
    private static func barFrames(_ app: XCUIApplication) -> [CGRect] {
        let bars = app.navigationBars.allElementsBoundByIndex
        return bars.flatMap { bar in
            (bar.buttons.allElementsBoundByIndex + bar.staticTexts.allElementsBoundByIndex).map { $0.frame }
        }
    }

    /// The texts and buttons wholly inside the clear zone, which is what the audit judges.
    private func inZone(_ app: XCUIApplication) -> [XCUIElement] {
        let zone = clearZone(app)
        let all: [XCUIElement] = app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
        return all.filter { e in
            guard e.exists, !e.label.isEmpty else { return false }
            let f: CGRect = e.frame
            return f.width > 0 && f.minY >= zone.top - 0.5 && f.maxY <= zone.bottom + 0.5
        }
    }

    private func auditInGroups(_ app: XCUIApplication, _ anchors: [XCUIElement], through end: XCUIElement,
                               _ name: String, measuredContrast: String? = nil,
                               firstGroupOnly: String? = nil, barEdge: Double? = nil) throws -> [[String]] {
        guard !anchors.isEmpty else { XCTFail("\(name): nothing to audit"); return [] }
        waitStill(app, anchors + [end])
        let zone = clearZone(app)
        // Groups are sized with 24 pt to spare: a drag lands within a few points (run 453d68d: a group sized to the
        // zone exactly ended 2.3 pt below it).
        let room = zone.bottom - zone.top - 24
        // A section taller than the zone (run a0c82a4: the notice to the card's header, 816 pt at the largest size)
        // is cut again at the top of the text or button inside it that reaches furthest while still fitting.
        var anchors = anchors
        var index = 0
        while index < anchors.count {
            let top = anchors[index].frame.minY
            let next = index + 1 < anchors.count ? anchors[index + 1].frame.minY : end.frame.maxY
            if next - top > room {
                let cutTree: [SnapNode] = textAndButtonNodes(app)
                let inside: [SnapNode] = cutTree
                    .filter { $0.frame.minY > top + 1 && $0.frame.minY < next - 1 }
                    .sorted { $0.frame.minY < $1.frame.minY }
                if let cut = inside.last(where: { $0.frame.minY - top <= room }) ?? inside.first {
                    anchors.insert(element(for: cut, in: cutTree, app), at: index + 1)
                }
            }
            index += 1
        }
        var edges: [CGFloat] = anchors.map { $0.frame.minY } + [end.frame.maxY]  // section i: edges[i] ..< edges[i + 1]
        // A group's lead-in: a text or button that, with the group's top at the zone's top, would sit across the top
        // of the screen (the top bars' height above it). Run 4ab6a2c0: Home's notice 'OK' ended 95 pt above group 2's
        // first anchor, too close to move wholly off screen, and the audit failed it at y -27 (measured 20.30:1). The
        // group starts at it instead, so it is wholly in the zone; again from there while one crosses. Only one that
        // crosses that line counts: run 47668832631 counted every text ending in the band, climbed from 304 to 89 at
        // the default size, and gave two groups the same start.
        // The navigation bar's own back button and title never scroll, so they can't lead a group: probe 47698889678
        // led Settings > Setup's first group from the back button at y 62, which no drag moves into the zone.
        let fixed: [CGRect] = Self.barFrames(app)
        // One snapshot for the frames; an element is built only for a node that is used (a lead-in or a cut).
        let tree: [SnapNode] = textAndButtonNodes(app)
        let nodes: [SnapNode] = tree.filter { !fixed.contains($0.frame) }
        let frames: [CGRect] = nodes.map { $0.frame }
        func elementAt(_ k: Int) -> XCUIElement { element(for: nodes[k], in: tree, app) }
        let band: CGFloat = zone.top - app.windows.firstMatch.frame.minY
        func leadIn(_ anchor: XCUIElement) -> (element: XCUIElement, top: CGFloat) {
            var lead: (element: XCUIElement, top: CGFloat) = (anchor, anchor.frame.minY)
            for _ in 0..<6 {
                let top: CGFloat = lead.top
                let line: CGFloat = top - band  // the screen's top edge with `top` at the zone's top
                var found: Int?
                for (k, f) in frames.enumerated() where f.minY < line - 0.5 && f.maxY > line + 0.5 && f.maxY <= top + 0.5 {
                    let best: CGFloat = found.map { frames[$0].minY } ?? CGFloat.infinity
                    if f.minY < best { found = k }
                }
                guard let k = found else { break }
                lead = (elementAt(k), frames[k].minY)
            }
            return lead
        }
        var groups: [(from: Int, to: Int, lead: XCUIElement)] = []
        var start = 0
        while start < anchors.count {
            var lead = leadIn(anchors[start])
            if edges[start + 1] - lead.top > room, lead.top < edges[start] {
                // The lead-in and the first section don't fit together (run 28292a17: Home's 'OK' above group 2):
                // cut that section again inside, at the furthest text or button that fits after the lead-in.
                let low: CGFloat = edges[start] + 1, high: CGFloat = edges[start + 1] - 1, leadTop: CGFloat = lead.top
                var cut: Int?
                for (k, f) in frames.enumerated() where f.minY > low && f.minY < high && f.minY - leadTop <= room {
                    let best: CGFloat = cut.map { frames[$0].minY } ?? -CGFloat.infinity
                    if f.minY > best { cut = k }
                }
                if let k = cut {
                    anchors.insert(elementAt(k), at: start + 1)
                    edges.insert(frames[k].minY, at: start + 1)
                } else {
                    lead = (anchors[start], edges[start])  // no room for a lead-in
                }
            }
            var to = start + 1
            while to < anchors.count, edges[to + 1] - lead.top <= room { to += 1 }
            groups.append((start, to, lead.element))
            start = to
        }
        print("AUDIT-EASYSETUP-PLACE [\(name)] sections at \(edges), zone \(zone.top)...\(zone.bottom), groups \(groups.map { ($0.from, $0.to, $0.lead.frame.minY) })")
        var skipped: [[String]] = []
        for (n, group) in groups.enumerated() {
            let screen = groups.count == 1 ? name : "\(name)-\(n + 1)"
            let titles: [String] = anchors[group.from..<group.to].map { $0.label }
            if n > 0, let why = firstGroupOnly {
                // The lead's decision (b), probe 47703472564: named, never a wildcard; AuditRules untouched (D-210).
                print("AUDIT-IGNORED (not audited at this size: \(why)) AUDIT-EASYSETUP [\(screen)] group \(n + 1) of \(groups.count), sections \(titles)")
                skipped.append(titles)
                continue
            }
            auditedTitles[screen] = titles
            let last = group.to < anchors.count ? anchors[group.to] : end
            place(app, group.lead, last, screen, upToLastsTop: group.to < anchors.count)
            shot(app, screen)
            var measured: (why: String, elements: () -> [XCUIElement])? = nil
            if let why = measuredContrast { measured = (why: why, elements: { self.inZone(app) }) }
            try audit(app, screen, measuredOn56: measured, barEdge: barEdge)
            print("AUDIT-EASYSETUP-PLACE [\(screen)] after the audit: first \(anchors[group.from].frame), tab bar \(AuditRules.tabBarFrame(app))")
        }
        return skipped
    }

    /// The copy of button `id` that can be tapped now (a sheet's, not Home's behind it), scrolling up to find it.
    private func inSheet(_ app: XCUIApplication, _ id: String) -> XCUIElement? {
        let matches = app.buttons.matching(identifier: id)
        _ = matches.firstMatch.waitForExistence(timeout: 10)
        for i in 0..<10 {
            if let hit = matches.allElementsBoundByIndex.first(where: { $0.exists && $0.isHittable }) { return hit }
            scrollUp(app, i)
        }
        return nil
    }

    private func waitGone(_ target: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: target)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    private func reveal(_ app: XCUIApplication, _ target: XCUIElement) -> Bool {
        _ = target.waitForExistence(timeout: 10)
        for i in 0..<10 where !(target.exists && target.isHittable) { scrollUp(app, i) }
        return target.exists
    }

    /// The fake host's request count ("requests N"), waited for up to `timeout`.
    private func hostRequests(_ app: XCUIApplication, are count: Int, timeout: TimeInterval = 10) -> Bool {
        let log = element(app, "fakeModelHostLog")
        let wanted = NSPredicate(format: "value == %@", "requests \(count)")
        let met = expectation(for: wanted, evaluatedWith: log)
        return XCTWaiter.wait(for: [met], timeout: timeout) == .completed
    }

    /// Every line the Watch row can say, from AmikaCore SetupStatus (the app's one source of truth).
    private static let watchLines: Set<String> = {
        var lines = Set<String>()
        let hellos: [SetupHello.State] = [.idle, .waiting(id: "a", since: Date()), .answered(at: Date()), .timedOut, .appMissing]
        for bits in 0..<32 {
            let link = WatchLink(supported: bits & 1 != 0, activated: bits & 2 != 0, paired: bits & 4 != 0,
                                 appInstalled: bits & 8 != 0, reachable: bits & 16 != 0)
            for hello in hellos {
                let status = SetupStatus(SetupInputs(mind: .ready, watch: link, hello: hello), now: Date())
                if let line = status.row(.watch)?.line { lines.insert(line) }
            }
        }
        return lines
    }()

    // MARK: - The default path: no Mac, no Settings

    func testTheDefaultPathReachesHomeWithNoMacAndNoSettings() {
        let app = launch([])

        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        waitForTitle(app, "Before we start")
        tap(app, "onboardingAgree")

        // Her mind: size and licence first, nothing requested before the tap (D-290).
        waitForTitle(app, "Her mind")
        let ask = app.staticTexts["onboardingMindAsk"].firstMatch
        XCTAssertTrue(ask.waitForExistence(timeout: 10), "size and licence")
        XCTAssertTrue(ask.label.contains("GB") && ask.label.contains("Wi-Fi unless you allow cellular"), ask.label)
        XCTAssertTrue(labelled(app, "Licence:").exists, "the licence")
        XCTAssertFalse(app.buttons["onboardingDemo"].exists, "no Demo Mode on her mind's step: Later is the way on")
        XCTAssertTrue(hostRequests(app, are: 0, timeout: 3), "the fake host was sent a request before the Download tap")
        shot(app, "mind")
        tap(app, "onboardingMindDownload")
        XCTAssertTrue(hostRequests(app, are: 1), "the Download tap sends one request to the fake host")

        // A later step shows her mind's progress line.
        waitForTitle(app, "Notifications")
        // The fake host is quick: the line may already have turned into "ready" by the time it is read.
        let progress = element(app, "mindProgressLine")
        XCTAssertTrue(progress.waitForExistence(timeout: 10) || element(app, "mindReadyNotice").exists,
                      "her mind's progress line is on the next step")
        let shownLine = progress.exists ? progress.label : "(ready: \(element(app, "mindReadyNotice").exists))"
        print("EASY-SETUP progress on Notifications: '\(shownLine)'")
        shot(app, "progress-line")
        tap(app, "onboardingAllow")
        waitForTitle(app, "Microphone")
        tap(app, "onboardingAllow")

        // Health and Camera are asked at first use; mail lives on the Mac. Your Apple Watch: one line, never blocks.
        XCTAssertFalse(labelled(app, "Demo").exists, "no Demo once her mind is chosen")
        waitForTitle(app, "Your Apple Watch")
        let watchState = app.staticTexts["onboardingWatchState"].firstMatch
        XCTAssertTrue(watchState.waitForExistence(timeout: 10))
        print("EASY-SETUP watch step: '\(watchState.label)'")
        XCTAssertTrue(Self.watchLines.contains(watchState.label), "a SetupStatus line: '\(watchState.label)'")
        XCTAssertNotEqual(watchState.label, "Connected.", "the simulator has no Watch app to answer the hello")
        tap(app, "onboardingNext")

        waitForTitle(app, "Your Mac (optional)")
        XCTAssertFalse(labelled(app, "Bridge").exists, "the default path says 'your Mac', never 'Bridge'")
        tap(app, "onboardingJustPhone")

        // Try her: the real path (her mind or Lite), labelled, not Demo Mode.
        waitForTitle(app, "Try her out")
        tap(app, "onboardingTry-talk")
        XCTAssertEqual(taps, Self.tapsToFirstReply, "Continue-style taps to her first reply")
        let reply = app.staticTexts["onboardingTryResult-talk"].firstMatch
        XCTAssertTrue(reply.waitForExistence(timeout: 70), "Say hi gives a reply")
        print("EASY-SETUP first reply: '\(reply.label)'")
        XCTAssertTrue(reply.label.hasPrefix("Her mind:") || reply.label.hasPrefix("Lite:"), "labelled: '\(reply.label)'")
        XCTAssertFalse(reply.label.hasPrefix("Demo"), "not Demo Mode once her mind is chosen")
        XCTAssertFalse(Self.speaksOfAMac(reply.label), "no Mac wording with no Mac paired: '\(reply.label)'")
        shot(app, "try")
        tap(app, "onboardingNext")

        // The helpline country (the lead's gap check, 7 (c)): the row opens on the unset choice, named from the region,
        // and Continue untouched saves nothing (review round 41-1), so the card keeps following the region.
        waitForTitle(app, "Your helpline country")
        let countryValue = element(app, "onboardingCrisisCountryValue")
        XCTAssertTrue(countryValue.waitForExistence(timeout: 5), "the country the card shows now")
        XCTAssertTrue(countryValue.label.hasSuffix("(from your region)") || countryValue.label == "Any country (your region isn't in the list)",
                      "the unset row, not a saved country: '\(countryValue.label)'")
        tap(app, "onboardingNext")

        waitForTitle(app, "Pick your defaults")
        // Counted here, where the host's log is read reliably (on Home, run 47595983857 could not confirm "requests 1").
        XCTAssertTrue(hostRequests(app, are: 1), "one request in all, through Say hi: '\(element(app, "fakeModelHostLog").value ?? "none")'")
        tap(app, "onboardingFinish")
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 10), "Finish lands on Home")
        XCTAssertEqual(taps, Self.tapsToHome, "Continue-style taps to Home")
        XCTAssertFalse(labelled(app, "Demo Mode - Connect Bridge").exists, "not Demo Mode once her mind is chosen")

        // "Her mind is ready" (the fake download ends about three seconds after the tap).
        let ready = element(app, "mindReadyNoticeHome")
        XCTAssertTrue(reveal(app, ready) || labelled(app, "Her mind is ready").exists, "Her mind is ready shows on Home")
        shot(app, "home-ready")

        // The Setup card's Watch row: the simulator's real state.
        let watchRow = app.staticTexts["setupLine-watch"].firstMatch
        XCTAssertTrue(reveal(app, watchRow), "the Setup card is on Home while the Watch is not done")
        print("EASY-SETUP setup card watch row: '\(watchRow.label)'")
        XCTAssertTrue(Self.watchLines.contains(watchRow.label), "a SetupStatus line: '\(watchRow.label)'")
        XCTAssertNotEqual(watchRow.label, "Connected.")
        let mindRow = app.staticTexts["setupLine-mind"].firstMatch
        XCTAssertTrue(reveal(app, mindRow))
        XCTAssertEqual(mindRow.label, "Ready, on this iPhone.")
        shot(app, "home-setup-card")
        let onHome = element(app, "fakeModelHostLog")
        print("EASY-SETUP host log on Home: exists \(onHome.exists), '\(onHome.value ?? "none")'")
        XCTAssertFalse((onHome.value as? String).map { $0 != "requests 1" } ?? false, "one request in all: '\(onHome.value ?? "")'")
        print("EASY-SETUP taps: \(Self.tapsToFirstReply) to the first reply, \(taps) to Home; Settings not opened")
    }

    /// Later: no request at all, and the progress line is absent (nothing chosen) until the Setup card's Download.
    func testLaterRequestsNothingAndTheSetupCardOffersTheDownload() {
        let app = launch([])
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        tap(app, "onboardingAgree")
        waitForTitle(app, "Her mind")
        tap(app, "onboardingMindLater")
        waitForTitle(app, "Notifications")
        XCTAssertFalse(element(app, "mindProgressLine").exists)
        tap(app, "onboardingDemo", counts: false)
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 10))
        XCTAssertTrue(hostRequests(app, are: 0, timeout: 2), "Later sends nothing")
        let action = app.buttons["setupAction-mind"].firstMatch
        XCTAssertTrue(reveal(app, action), "the Setup card offers her mind")
        action.tap()
        XCTAssertTrue(app.buttons["setupSheetDone"].waitForExistence(timeout: 10), "her mind's card opens")
        app.buttons["setupSheetDone"].tap()
        XCTAssertTrue(hostRequests(app, are: 0, timeout: 2), "opening her mind's card requests nothing")
    }

    /// Review E1: Later, then finished with no Mac, is live on Lite, not Demo Mode: one Lite line with Download, and
    /// nothing on the tabs says Demo, Bridge or Connect.
    func testLaterWithNoMacIsLiveOnLiteNotDemo() {
        let app = launch([])
        waitForTitle(app, "Meet Amika on your wrist")
        assertNoMacWords(app, "welcome")
        tap(app, "onboardingNext")
        waitForTitle(app, "Before we start")
        assertNoMacWords(app, "disclaimer")
        tap(app, "onboardingAgree")
        waitForTitle(app, "Her mind")
        assertNoMacWords(app, "mind")
        tap(app, "onboardingMindLater")
        waitForTitle(app, "Notifications")
        assertNoMacWords(app, "notifications")
        tap(app, "onboardingAllow")
        waitForTitle(app, "Microphone")
        assertNoMacWords(app, "microphone")
        tap(app, "onboardingAllow")
        waitForTitle(app, "Your Apple Watch")
        assertNoMacWords(app, "watch")
        tap(app, "onboardingNext")
        waitForTitle(app, "Your Mac (optional)")
        assertNoMacWords(app, "mac")
        tap(app, "onboardingJustPhone")
        waitForTitle(app, "Try her out")
        assertNoMacWords(app, "try")
        // The lead's gap check, problem 7 (a): with no Mac and her mind not downloaded, Say hi never reads "Lite:
        // Bridge offline - Check Mac is on": a real reply, labelled, or a plain line about her mind.
        tap(app, "onboardingTry-talk", counts: false)
        let reply = app.staticTexts["onboardingTryResult-talk"].firstMatch
        XCTAssertTrue(reply.waitForExistence(timeout: 70), "Say hi gives a line")
        print("EASY-SETUP first reply after Later: '\(reply.label)'")
        XCTAssertFalse(Self.speaksOfAMac(reply.label), "no Mac wording with no Mac paired: '\(reply.label)'")
        tap(app, "onboardingNext")
        // The helpline country can be skipped (7 (c)): the card keeps its stated default.
        waitForTitle(app, "Your helpline country")
        assertNoMacWords(app, "helpline country")
        tap(app, "onboardingSkip", counts: false)
        waitForTitle(app, "Pick your defaults")
        assertNoMacWords(app, "defaults")
        tap(app, "onboardingFinish")
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 10), "Finish lands on Home")

        let line = element(app, "liteBannerLine")
        XCTAssertTrue(line.waitForExistence(timeout: 10), "the Lite line")
        XCTAssertEqual(line.label, "Lite for now. Download her mind to hear her properly.")
        XCTAssertTrue(app.buttons["liteBannerDownload"].exists, "with Download")
        for tab in ["Amika", "Chat", "Digest", "Camera", "Settings"] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(element(app, "liteBannerLine").waitForExistence(timeout: 5), "the Lite line on \(tab)")
            XCTAssertFalse(element(app, "demoModeBanner").exists, "no Demo Mode banner on \(tab)")
            for word in ["Demo Mode", "Connect Bridge", "Connect the Bridge"] {
                XCTAssertFalse(labelled(app, word).exists, "'\(word)' on \(tab)")
            }
            assertNoMacWords(app, "\(tab) tab")
        }
        shot(app, "later-lite")
        app.buttons["liteBannerDownload"].tap()
        XCTAssertTrue(app.buttons["liteBannerDone"].waitForExistence(timeout: 10), "Download opens her mind's card")
        app.buttons["liteBannerDone"].tap()
        XCTAssertTrue(hostRequests(app, are: 0, timeout: 2), "opening her mind's card requests nothing")

        // Settings' root with no Mac paired (phone-ship's finding): the Mac group reads as the first run's Mac step,
        // and neither it nor its screen says Bridge, or that a Bridge is offline.
        SettingsNav.root(in: app)
        let macGroup = app.buttons[SettingsNav.Group.bridge.identifier].firstMatch
        XCTAssertTrue(macGroup.waitForExistence(timeout: 5), "the Mac group on Settings' root")
        XCTAssertEqual(macGroup.label, "Your Mac (optional)")
        XCTAssertFalse(labelled(app, "Bridge").exists, "no Bridge on Settings' root with no Mac")
        shot(app, "settings-root-no-mac")
        SettingsNav.open(.bridge, in: app)
        XCTAssertTrue(app.navigationBars.staticTexts["Your Mac (optional)"].firstMatch.waitForExistence(timeout: 5)
                      || app.navigationBars["Your Mac (optional)"].exists, "the Mac group's screen title")
        XCTAssertTrue(labelled(app, "Not added. Amika works without it.").exists, "the Setup card's own Mac line")
        XCTAssertFalse(labelled(app, "Bridge offline").exists, "no Bridge offline with no Mac")
    }

    /// The free-space check: short of room, Download waits and says how much to free.
    func testTooLittleSpaceSaysHowMuchToFree() throws {
        let app = launch(["-AmikaUITestLowSpace"])
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        tap(app, "onboardingAgree")
        waitForTitle(app, "Her mind")
        XCTAssertTrue(element(app, "onboardingMindSpace").waitForExistence(timeout: 10), "the space line")
        XCTAssertTrue(labelled(app, "Her mind needs").exists)
        XCTAssertFalse(app.buttons["onboardingMindDownload"].isEnabled, "Download waits for room")
        shot(app, "low-space")
        try audit(app, "low-space")
    }

    /// The memory check (the lead's gap check 7 (b)): under her mind's measured peak, a plain warning with what she
    /// does without it; Download stays open (the phone's own footprint is not measured) and Later still goes on.
    func testTooLittleMemoryWarnsAndSaysWhatSheDoesWithoutIt() throws {
        let app = launch(["-AmikaUITestLowMemory"])
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        tap(app, "onboardingAgree")
        waitForTitle(app, "Her mind")
        XCTAssertTrue(element(app, "onboardingMindMemory").waitForExistence(timeout: 10), "the memory line")
        XCTAssertTrue(labelled(app, "of memory while she thinks").exists)
        XCTAssertTrue(labelled(app, "Amika still answers as Lite").exists)
        XCTAssertTrue(app.buttons["onboardingMindDownload"].isEnabled, "a warning, not a block")
        shot(app, "low-memory")
        try audit(app, "low-memory")
        tap(app, "onboardingMindLater", counts: false)
        waitForTitle(app, "Notifications")
    }

    /// With no reading (the simulator, like any device where os_proc_available_memory is 0) it says so.
    func testNoMemoryReadingSaysNotMeasured() {
        let app = launch([])
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        tap(app, "onboardingAgree")
        waitForTitle(app, "Her mind")
        XCTAssertTrue(element(app, "onboardingMindMemory").waitForExistence(timeout: 10), "the memory line")
        XCTAssertTrue(labelled(app, "not measured on this iPhone").exists)
        XCTAssertTrue(app.buttons["onboardingMindDownload"].isEnabled)
    }

    // MARK: - The audits: each new screen at default and largest size, light and dark

    /// At the largest text size Home's Setup card is short: the row the user is on and Show all, which opens the whole
    /// card (the lead's D-425 follow-up: about 2100 pt for the whole card there). Later leaves her mind's row first.
    func testHomesSetupCardIsShortAtTheLargestSize() {
        let app = launch(["-UIPreferredContentSizeCategoryName", Self.largest])
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        tap(app, "onboardingAgree")
        waitForTitle(app, "Her mind")
        tap(app, "onboardingMindLater")
        waitForTitle(app, "Notifications")
        tap(app, "onboardingDemo", counts: false)
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 10))
        let showAll = app.buttons["setupCardShowAll"].firstMatch
        XCTAssertTrue(reveal(app, showAll), "Show all on Home's short card")
        XCTAssertTrue(app.staticTexts["setupLine-mind"].firstMatch.exists, "her mind's row: the one the user is on")
        XCTAssertFalse(app.staticTexts["setupLine-watch"].firstMatch.exists, "one row on Home")
        XCTAssertFalse(app.staticTexts["setupLine-mac"].firstMatch.exists, "one row on Home")
        place(app, showAll, showAll, "xxxl-show-all")
        showAll.tap()
        XCTAssertTrue(app.buttons["setupSheetDone"].waitForExistence(timeout: 10), "Show all opens the whole card")
        for id in ["setupLine-mind", "setupLine-watch", "setupLine-mac"] {
            XCTAssertTrue(app.staticTexts[id].firstMatch.waitForExistence(timeout: 5), "\(id) in Show all")
        }
        // A row's action inside Show all swaps the sheet for its own (review, 453d68d: not checked until now). SwiftUI's
        // sheet(item:): when the item changes while a sheet is up, that sheet is dismissed and the new one presented.
        // Her mind's Download first (its card, nothing requested), then, from Show all again, Add my Mac.
        // Home's own short card has the same row behind the sheet (run 47632254030: firstMatch was Home's Download,
        // not hittable under Show all), so the copy that can be tapped is the sheet's.
        guard let mindAction = inSheet(app, "setupAction-mind") else { return XCTFail("her mind's action inside Show all") }
        mindAction.tap()
        // Her card's first row: at this size its Download button is below the fold of a lazy Form, so it is not in the
        // element tree at all (run 47635913604: waitForExistence on mindDownloadStart timed out).
        let mindCard = element(app, "mindDownloadStatus")
        XCTAssertTrue(mindCard.waitForExistence(timeout: 10), "her mind's card replaces Show all")
        app.buttons["setupSheetDone"].firstMatch.tap()
        XCTAssertTrue(waitGone(mindCard), "her mind's card closed")
        XCTAssertFalse(app.staticTexts["setupLine-watch"].firstMatch.exists, "Show all's sheet not left open: one row on Home")
        XCTAssertTrue(hostRequests(app, are: 0, timeout: 2), "opening her mind's card from Show all requests nothing")
        XCTAssertTrue(reveal(app, showAll))
        place(app, showAll, showAll, "xxxl-show-all-again")
        showAll.tap()
        XCTAssertTrue(app.staticTexts["setupLine-mac"].firstMatch.waitForExistence(timeout: 10), "Show all again")
        guard let addMac = inSheet(app, "setupAction-mac") else { return XCTFail("Add my Mac inside Show all") }
        addMac.tap()
        XCTAssertTrue(app.staticTexts["macCommand"].firstMatch.waitForExistence(timeout: 10), "the Mac's sheet replaces Show all")
        app.buttons["setupSheetDone"].firstMatch.tap()
        XCTAssertTrue(showAll.waitForExistence(timeout: 5), "back on Home")
        XCTAssertTrue(waitGone(app.staticTexts["macCommand"].firstMatch), "the Mac's sheet closed")
        XCTAssertFalse(app.staticTexts["setupLine-watch"].firstMatch.exists, "Show all's sheet not left open: one row on Home")
    }

    // Home's Show all sheet at the largest size, its Mac section (the lead's Task #4). Nothing audited it there: Home's
    // short card shows only the row the user is on, and Settings > Setup audits only its first group at this size (the
    // navigation bar's fade over the text above every later group, decision (b)). The sheet is the same card, so its
    // Mac section, from 'Mac (optional)' to Add my Mac, is placed and audited with no new rule, and measured.
    func testShowAllsMacSectionPassesTheAuditAtTheLargestSizeLight() throws { try auditShowAllsMac(scheme: "light") }
    func testShowAllsMacSectionPassesTheAuditAtTheLargestSizeDark() throws { try auditShowAllsMac(scheme: "dark") }

    private func auditShowAllsMac(scheme: String) throws {
        budgetStarted = Date()
        budgetSteps = []
        budget = (600, 500)
        executionTimeAllowance = budget.fail + 60
        let tag = "\(scheme)-xxxl-show-all-mac"
        let app = launch(["-AmikaScheme", scheme, "-UIPreferredContentSizeCategoryName", Self.largest])
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        tap(app, "onboardingAgree")
        waitForTitle(app, "Her mind")
        tap(app, "onboardingMindLater")
        waitForTitle(app, "Notifications")
        tap(app, "onboardingDemo", counts: false)
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 10))
        try withinBudget("\(tag)-home")
        let showAll = app.buttons["setupCardShowAll"].firstMatch
        XCTAssertTrue(reveal(app, showAll), "Show all on Home's short card")
        // Home's short card has no Mac row, so the Mac section's texts and Add my Mac below are the sheet's own.
        XCTAssertFalse(app.staticTexts["setupLine-mac"].firstMatch.exists, "one row on Home")
        place(app, showAll, showAll, "\(tag)-show-all")
        showAll.tap()
        XCTAssertTrue(app.buttons["setupSheetDone"].waitForExistence(timeout: 10), "Show all opens the whole card")
        let title = app.staticTexts["Mac (optional)"].firstMatch
        let line = app.staticTexts["setupLine-mac"].firstMatch
        let addMac = app.buttons["setupAction-mac"].firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 10), "the Mac's row in Show all")
        try withinBudget("\(tag)-sheet")
        // The sheet's own floor (the lead's ruling (b), after Compile 49596890056: the section ended at y 804, the end
        // of the sheet's content, against a zone judged by Home's tab bar behind the sheet). Each condition asserted
        // here and printed: (1) the tab bar is not hittable under the sheet; (2) no bar at the sheet's bottom edge,
        // else its band applies again. Only while this sheet is up; every other screen keeps the tab bar's band.
        let sheetWindow: CGRect = app.windows.firstMatch.frame
        let tabBarElement = app.tabBars.firstMatch
        let tabBarHittable: Bool = tabBarElement.exists && tabBarElement.isHittable
        let bottomBars: [CGRect] = app.toolbars.allElementsBoundByIndex
            .filter { $0.exists && $0.isHittable }.map { $0.frame }
            .filter { $0.height > 0 && $0.maxY >= sheetWindow.maxY - AuditRules.bottomEdgeBand - AuditZone.homeIndicator }
        print("AUDIT-EASYSETUP-MEASURE [\(tag)] sheet floor: tab bar \(AuditRules.tabBarFrame(app)) hittable \(tabBarHittable); bars at the sheet's bottom edge \(bottomBars); window \(sheetWindow)")
        XCTAssertFalse(tabBarHittable, "Home's tab bar is covered while Show all is up: \(AuditRules.tabBarFrame(app))")
        XCTAssertTrue(bottomBars.isEmpty, "nothing at the Show all sheet's bottom edge: \(bottomBars)")
        if !tabBarHittable { sheetCover = SheetCover(bottomBarTop: bottomBars.map { $0.minY }.min()) }
        defer { sheetCover = nil }
        print("AUDIT-EASYSETUP-MEASURE [\(tag)] zone \(clearZone(app)) inside the sheet")
        // The measure first, so it prints whatever the audit finds (Compile 49082925229 stopped at the audit and printed
        // none): the section placed, each part's frame against the sheet's window and the clear zone.
        place(app, title, addMac, "\(tag)-measure")
        let window: CGRect = app.windows.firstMatch.frame
        let zone = clearZone(app)
        let parts: [(String, CGRect)] = [("title", title.frame), ("line", line.frame), ("Add my Mac", addMac.frame)]
        for (name, f) in parts {
            let inside: Bool = f.minX >= window.minX - 0.5 && f.maxX <= window.maxX + 0.5
                && f.minY >= zone.top - 0.5 && f.maxY <= zone.bottom + 0.5
            print("AUDIT-EASYSETUP-MEASURE [\(tag)] \(name) at \(f), height \(f.height), clipped \(!inside), window \(window), zone \(zone.top)...\(zone.bottom)")
        }
        let height: CGFloat = addMac.frame.maxY - title.frame.minY
        print("AUDIT-EASYSETUP-MEASURE [\(tag)] section \(title.frame.minY)...\(addMac.frame.maxY): \(height) pt against a \(zone.bottom - zone.top) pt zone; line '\(line.label)'")
        for (name, f) in parts {
            XCTAssertTrue(f.minX >= window.minX - 0.5 && f.maxX <= window.maxX + 0.5, "\(name) inside the sheet's width: \(f), window \(window)")
            XCTAssertTrue(f.minY >= zone.top - 0.5 && f.maxY <= zone.bottom + 0.5, "\(name) in the clear zone: \(f), zone \(zone.top)...\(zone.bottom)")
        }
        XCTAssertLessThanOrEqual(title.frame.maxY, line.frame.minY + 0.5, "the title ends above the line: \(title.frame), \(line.frame)")
        XCTAssertLessThanOrEqual(line.frame.maxY, addMac.frame.minY + 0.5, "the line ends above Add my Mac: \(line.frame), \(addMac.frame)")
        XCTAssertGreaterThanOrEqual(addMac.frame.height, 44, "Add my Mac at least 44 pt tall: \(addMac.frame)")
        XCTAssertTrue(addMac.isHittable, "Add my Mac can be tapped: \(addMac.frame)")
        try withinBudget("\(tag)-measured")
        // The sheet's navigation bar (the one holding Done): its lower edge is where the lead's one exception applies.
        // Compile 49082925229: the Watch row's title 'Apple Watch' at y 31...157 crossed it (about y 130) and failed
        // contrast on the blurred part, 3.27:1 light, 4.92:1 dark; no placement clears it (decision (b)).
        let done: CGRect = app.buttons["setupSheetDone"].firstMatch.frame
        let sheetBar: CGRect? = app.navigationBars.allElementsBoundByIndex.map { $0.frame }
            .first { $0.contains(CGPoint(x: done.midX, y: done.midY)) }
        guard let sheetBar else { return XCTFail("the Show all sheet's navigation bar, around Done at \(done)") }
        print("AUDIT-EASYSETUP-MEASURE [\(tag)] the sheet's navigation bar at \(sheetBar), lower edge y \(sheetBar.maxY)")
        // The same card as Settings > Setup, whose contrast audit did not complete at this size (-56): measured in its
        // place by the existing mechanism, held to 4.5:1, a completed pass used as it is (SetupCardContrastTests).
        _ = try auditInGroups(app, [title], through: addMac, tag,
                              measuredContrast: "-56 on the Setup card at this size (probe 47693731443); measured below and in SetupCardContrastTests",
                              barEdge: Double(sheetBar.maxY))
        try withinBudget("\(tag)-audited")
        placeIfMoved(app, addMac, "\(tag)-add-mac")
        XCTAssertTrue(addMac.isHittable, "Add my Mac can be tapped after the audit: \(addMac.frame)")
        addMac.tap()
        sheetCover = nil  // Show all is gone; the Mac's sheet is not measured here
        XCTAssertTrue(app.staticTexts["macCommand"].firstMatch.waitForExistence(timeout: 10), "the Mac's sheet replaces Show all")
        try withinBudget("\(tag)-done")
    }

    func testNewScreensPassTheAuditLight() throws { try auditNewScreens(scheme: "light", largest: false) }
    func testNewScreensPassTheAuditDark() throws { try auditNewScreens(scheme: "dark", largest: false) }
    // The largest size in three parts (the lead, after Compile 49059247519: 863 s for the whole Light test against a
    // 900 s budget, then after the nightly 49441321361: the notice part 627 s, target 300 s each): first run's screens;
    // Home and her mind's ready notice; then Home's Setup card and Settings > Setup. Each later part is reached by the
    // same taps with the earlier screens not audited and the notice closed as a person would. The Setup part stays
    // whole: Settings > Setup's second group is skipped at this size only while Home audits it in the same run.
    func testNewScreensPassTheAuditLargestLightFirstRun() throws { try auditNewScreens(scheme: "light", largest: true, part: .firstRun) }
    func testNewScreensPassTheAuditLargestDarkFirstRun() throws { try auditNewScreens(scheme: "dark", largest: true, part: .firstRun) }
    func testNewScreensPassTheAuditLargestLightNotice() throws { try auditNewScreens(scheme: "light", largest: true, part: .notice) }
    func testNewScreensPassTheAuditLargestLightSetup() throws { try auditNewScreens(scheme: "light", largest: true, part: .setup) }
    func testNewScreensPassTheAuditLargestDarkNotice() throws { try auditNewScreens(scheme: "dark", largest: true, part: .notice) }
    func testNewScreensPassTheAuditLargestDarkSetup() throws { try auditNewScreens(scheme: "dark", largest: true, part: .setup) }

    private enum AuditPart { case all, firstRun, notice, setup }

    private func auditNewScreens(scheme: String, largest: Bool, part: AuditPart = .all) throws {
        budgetStarted = Date()
        budgetSteps = []
        budget = part == .all ? (Self.auditBudget, 600) : (600, 300)
        executionTimeAllowance = budget.fail + 60  // used only where a run enables test timeouts
        var arguments = ["-AmikaScheme", scheme]
        if largest {
            // Apple's audit scrolls Home to its composer before it samples (F-ci-79; run 47632254030: after every audit
            // 'Message Amika' sat at y 500 and the Setup card 839 pt lower than at the evidence shot), so at this size
            // the card's groups were measured off screen. The composer is hidden here (HomeBisect, UI tests only);
            // PhoneHomeUITests audit it at this size.
            arguments += ["-UIPreferredContentSizeCategoryName", Self.largest, HomeBisect.argument, "composer"]
        }
        let app = launch(arguments)
        let tag = "\(scheme)\(largest ? "-xxxl" : "")" + (part == .all ? "" : "-\(part)")
        try withinBudget("\(tag)-launched")
        // Which part audits a screen; the others only tap through it.
        func audits(_ screen: String) -> Bool {
            switch part {
            case .all: return true
            case .firstRun: return !screen.hasPrefix("home") && !screen.hasPrefix("settings")
            case .notice: return screen == "home"
            case .setup: return screen.hasPrefix("settings")
            }
        }
        func check(_ screen: String) throws {
            // The budget at every screen, audited or tapped through (the nightly 49441321361: a slow simulator spent
            // 16 min tapping through to the Setup part with no step checked).
            try withinBudget("\(tag)-\(screen)-reached")
            guard audits(screen) else { return }
            let started = Date()
            app.swipeDown(); app.swipeDown()  // each screen audited from its top
            let swiped = Date()
            shot(app, "\(tag)-\(screen)")
            print("AUDIT-EASYSETUP-STEP [\(tag)-\(screen)] s: swipes \(String(format: "%.1f", swiped.timeIntervalSince(started))), "
                  + "shot \(String(format: "%.1f", Date().timeIntervalSince(swiped)))")
            try audit(app, "\(tag)-\(screen)")
        }

        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        tap(app, "onboardingAgree")
        waitForTitle(app, "Her mind")
        try check("mind")
        tap(app, "onboardingMindDownload")
        waitForTitle(app, "Notifications")
        _ = element(app, "mindProgressLine").waitForExistence(timeout: 5)
        try check("progress-line")
        tap(app, "onboardingAllow")
        tap(app, "onboardingAllow")
        waitForTitle(app, "Your Apple Watch")
        try check("watch")
        tap(app, "onboardingNext")
        waitForTitle(app, "Your Mac (optional)")
        try check("mac")
        tap(app, "onboardingAddMac")
        waitForTitle(app, "Connect your Mac")
        XCTAssertTrue(app.staticTexts["macCommand"].firstMatch.waitForExistence(timeout: 10), "the Mac's one line")
        try check("mac-add")
        tap(app, "onboardingMacNotNow")
        waitForTitle(app, "Try her out")
        tap(app, "onboardingNext")
        waitForTitle(app, "Your helpline country")
        try check("crisis-country")
        tap(app, "onboardingNext")
        waitForTitle(app, "Pick your defaults")
        tap(app, "onboardingFinish")
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 10))
        if part == .firstRun {
            try withinBudget("\(tag)-done")
            return
        }

        // Home from its top, as the Home suites audit it (run 42fa11c: with the card only just revealed, texts in the
        // scroll edge bands, 'Not added.' at y 765 above the bar and 'Talk' at y 74, were sampled against the fade
        // though each measured 7.5:1 or more).
        try check("home")
        // Then the notice and the Setup card in one position, from the notice's top to Hide, inside the clear zone and
        // at rest (run 9a41a0d: over-scrolled under the status bar, and still moving 32 pt when the audit began).
        let hide = app.buttons["setupCardHide"].firstMatch
        XCTAssertTrue(reveal(app, hide), "the Setup card on Home, with Hide")
        // Home's card is short at accessibility sizes (the row the user is on, Show all), so the notice to Hide is one
        // position at every size; the groups below are for Settings > Setup, where the whole card stays.
        // Her mind's ready notice first, on its own, then OK as a person would, then the card without it. At the
        // largest size the notice's title wraps to 249 pt and ends 109 pt above the card's next group (run edf07d2a,
        // AUDIT-EASYSETUP-PLACE lines), so with that group in the zone the notice sat across the top of the screen
        // whatever the scroll, and the audit failed its 'OK' at y -27 (measured 20.30:1).
        let notice = element(app, "mindReadyNoticeHome")
        if notice.exists {
            let noticeTexts: () -> [XCUIElement] = {
                [app.staticTexts.matching(identifier: "mindReadyNoticeHome").firstMatch,
                 app.buttons.matching(identifier: "mindReadyNoticeHome").firstMatch]
            }
            // The setup part closes the notice as a person would (placed, OK in reach, tapped) and does not audit it.
            if part == .all || part == .notice {
                place(app, notice, notice, "\(tag)-home-notice")
                shot(app, "\(tag)-home-notice")
                // At the largest size Apple's contrast audit did not complete on this notice (-56, 7 of 7 tries over probes
                // 47680948323 and 47686809951, 0 failures each time): the lead's call is the pixel measure in its place,
                // only when the pass ends in -56, held to 4.5:1, with its tokens in SetupReadyNoticeContrastTests.
                var noticeMeasured: (why: String, elements: () -> [XCUIElement])? = nil
                if largest {
                    noticeMeasured = (why: "-56 on 7 of 7 tries before; measured below and in SetupReadyNoticeContrastTests",
                                      elements: noticeTexts)
                }
                try audit(app, "\(tag)-home-notice", measuredOn56: noticeMeasured,
                          restore: { self.placeIfMoved(app, notice, "\(tag)-home-notice-again") })
            }
            // The id is on OK itself at accessibility sizes (one line) and on the whole banner otherwise. At the largest
            // size a static text carries the same id, so `notice` (any element) can be that text: OK is the id'd
            // button when there is one (probes 47703472564 and 47712267071, light: the notice stayed up and no OK
            // could be tapped again).
            let idButton = app.buttons.matching(identifier: "mindReadyNoticeHome").firstMatch
            let ok: XCUIElement = idButton.exists ? idButton
                : (notice.buttons["OK"].firstMatch.exists ? notice.buttons["OK"].firstMatch : app.buttons["OK"].firstMatch)
            // Placed again right before the tap, and OK must be in the zone and hittable, or the test fails here with
            // the frames (the nightly 49032989540 tapped OK at y 796, under the tab bar at 791: hittable false).
            placeIfMoved(app, notice, "\(tag)-home-notice-tap")
            // Each read once (every element query cost seconds on the nightly 49441321361's runner).
            let zone = clearZone(app)
            let okFrame: CGRect = ok.frame
            let okHittable: Bool = ok.exists && ok.isHittable
            let tabBar: CGRect = AuditRules.tabBarFrame(app)
            let reachable: Bool = okHittable && okFrame.minY >= zone.top && okFrame.maxY <= zone.bottom
            print("AUDIT-EASYSETUP-PLACE [\(tag)-home-notice] OK: type \(ok.elementType.rawValue) '\(ok.label)' at \(okFrame), hittable \(okHittable), zone \(zone.top)...\(zone.bottom), tab bar \(tabBar)")
            guard reachable else {
                XCTFail("OK on her mind's ready notice is not in reach before the tap: \(okFrame), notice \(notice.frame), zone \(zone.top)...\(zone.bottom), tab bar \(tabBar)")
                return
            }
            ok.tap()
            // Probe 47703472564 (light, a slow runner: 15 s per pixel measure against about 1 s before) left the
            // notice up after one tap. One more tap, said, then the same bounded wait.
            if !waitGone(notice, timeout: 10) {
                // Only the notice's text and button, one firstMatch each: a whole-tree query here timed out (probe
                // 47719847806, light: "Failed to resolve query: Timed out while evaluating UI query").
                for e in noticeTexts() where e.exists {
                    print("AUDIT-EASYSETUP-PLACE [\(tag)-home-notice] still up after 10 s: type \(e.elementType.rawValue) '\(e.label)' at \(e.frame), hittable \(e.isHittable)")
                }
                if ok.exists, ok.isHittable {
                    print("AUDIT-EASYSETUP-PLACE [\(tag)-home-notice] OK tapped again")
                    ok.tap()
                }
            }
            XCTAssertTrue(waitGone(notice, timeout: 10), "OK closes her mind's ready notice")
            try withinBudget("\(tag)-notice-closed")
            XCTAssertTrue(reveal(app, hide), "the Setup card on Home, with Hide, after the notice")
        }
        if part == .notice {
            try withinBudget("\(tag)-done")
            return
        }
        let anchors: [XCUIElement] = ["Setup", "Her mind", "Apple Watch", "Mac (optional)"]
            .map { app.staticTexts[$0].firstMatch }.filter { $0.exists }
        if largest {
            XCTAssertTrue(app.buttons["setupCardShowAll"].firstMatch.exists, "the short card at the largest size")
        }
        // At the largest size Apple's contrast audit did not complete on the card either (probe 47693731443, light:
        // -56 three times, 0 failures each time): measured instead, and in AmikaCore's SetupCardContrastTests.
        _ = try auditInGroups(app, anchors, through: hide, "\(tag)-home-setup",
                          measuredContrast: largest ? "-56 on 3 of 3 tries in probe 47693731443; measured below and in SetupCardContrastTests" : nil)

        try withinBudget("\(tag)-home-setup")
        SettingsNav.root(in: app)
        let row = app.buttons["settingsSetup"].firstMatch
        XCTAssertTrue(reveal(app, row), "Settings has Setup")
        row.tap()
        XCTAssertTrue(app.staticTexts["setupLine-mind"].firstMatch.waitForExistence(timeout: 10))
        try check("settings-setup")
        // The whole card, in groups that each fit (at the largest size about 2100 pt against a 563 pt zone, run
        // 1035cf2), each cut at a row's title; the last ends at Add my Mac.
        let titles = ["Her mind", "Apple Watch", "Mac (optional)"].map { app.staticTexts[$0].firstMatch }.filter { $0.exists }
        // At the largest size only the first group (the lead's decision (b), probe 47703472564): the text just above
        // any later group sits under the navigation bar's scroll-edge fade (rows about 16 pt apart against a 145 pt top
        // band), so no placement puts it in the zone. A known limit of the audit (D-416's list), not a pass of that
        // text. The sections Home shows are audited there at this size in this run (asserted below).
        let why = "\(scheme), accessibility XXXL, Settings > Setup: the text above this group stays under the navigation "
            + "bar's scroll-edge fade, which no placement clears; Home's card is audited at this size in this run, and the "
            + "whole card in Settings at the default size"
        let skipped = try auditInGroups(app, titles, through: app.buttons["setupAction-mac"].firstMatch,
                                        "\(tag)-settings-setup-card", firstGroupOnly: largest ? why : nil)
        if largest {
            let onHome: Set<String> = Set(auditedTitles.filter { $0.key.hasPrefix("\(tag)-home-setup") }.flatMap { $0.value })
            let cardTitles: Set<String> = ["Her mind", "Apple Watch", "Mac (optional)"]
            let skippedTitles: Set<String> = Set(skipped.flatMap { $0 }).intersection(cardTitles)
            let homeShows: Set<String> = Set(anchors.map { $0.label }).intersection(cardTitles)
            print("AUDIT-EASYSETUP-PLACE [\(tag)-settings-setup-card] skipped sections \(skippedTitles.sorted()); audited on Home \(onHome.sorted()); Home shows \(homeShows.sorted())")
            // The second group's section titles (its first skipped group) must each have been audited on Home.
            let second: Set<String> = Set(skipped.first ?? []).intersection(cardTitles)
            XCTAssertFalse(second.isEmpty, "Settings > Setup's second group starts at a section title")
            XCTAssertTrue(second.isSubset(of: onHome),
                          "Settings > Setup's second group is skipped at this size only while Home audits it: \(second.sorted()) vs Home \(onHome.sorted())")
        }
        let addMac = app.buttons["setupAction-mac"].firstMatch
        XCTAssertTrue(reveal(app, addMac), "Add my Mac on the Setup card")
        // Only a tap: Add my Mac must be clear of the tab bar (run 42fa11c: tapped under the bar, no sheet), not in the
        // audit zone. It ends the list, so at the largest size it can't scroll above 708 (probe 47712267071: 684...755).
        let bar: CGRect = AuditRules.tabBarFrame(app)
        for _ in 0..<4 where !bar.isEmpty && addMac.frame.maxY > bar.minY - 8 {
            drag(app, by: (bar.minY - 8) - addMac.frame.maxY)
            waitStill(app, [addMac])
        }
        print("AUDIT-EASYSETUP-PLACE [\(tag)-settings-add-mac] Add my Mac at \(addMac.frame), tab bar \(bar)")
        XCTAssertTrue(addMac.isHittable && (bar.isEmpty || addMac.frame.maxY <= bar.minY),
                      "Add my Mac clear of the tab bar: \(addMac.frame), bar \(bar)")
        addMac.tap()
        XCTAssertTrue(app.buttons["setupSheetDone"].waitForExistence(timeout: 10))
        try check("settings-add-mac")
    }
}
