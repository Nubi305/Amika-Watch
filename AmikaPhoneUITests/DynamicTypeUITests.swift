// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// D-46: instead of Apple's "partially unsupported" Dynamic Type warning, check the real thing. At the largest
/// accessibility text size each screen's key text exists and can be scrolled into reach, and Apple's
/// text-clipped audit finds nothing on the screen (no ignore rules for that one). The default size is checked for
/// reach too, and the key text's height at both sizes is logged as AUDIT-DT-SCALE.
final class DynamicTypeUITests: XCTestCase {
    /// Where a key text lives: a tab, Settings' root list, or a screen pushed from one of Settings' groups.
    private enum Route {
        case tab(String)
        case eyes  // app-pro step 2: Settings > Camera & Eyes, what the Camera tab held
        case settingsRoot
        case settingsPush(SettingsNav.Group, link: String)
    }

    private struct Key {
        let screen: String
        let route: Route
        /// false: the key text is reached and checked whole between the bars, with no audit of the scrolled screen.
        var auditKeyText = true
        let query: (XCUIApplication) -> XCUIElement  // not @MainActor: called from nonisolated test code (r2 B1)
    }

    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"

    /// The most one reach may take, drags and looks included (lead, run 47485494026: "a miss costs 90 s at most").
    /// A miss used to cost 8 to 25 minutes (runs 47172303568, 47457820967).
    static let reachBudget: TimeInterval = 90

    private var keys: [Key] { [
        // Bubbles and empty states combine their texts into one element, so match on part of the label.
        Key(screen: "Amika", route: .tab("Amika")) { DynamicTypeUITests.labelled($0, "Say Hi to Amika") },
        Key(screen: "Chat", route: .tab("Chat")) { DynamicTypeUITests.labelled($0, "Say Hi to Amika") },
        Key(screen: "Digest", route: .tab("Digest")) { $0.navigationBars.staticTexts["Digest"].firstMatch },
        Key(screen: "Camera", route: .eyes) { DynamicTypeUITests.labelled($0, "hasn't looked yet") },
        // Settings is a short root list of groups (SettingsGroupViews.swift). Its key text is the first row, so its
        // audit runs on the screen as it opens, every row in it (D-97201): scrolled at all at this size, a row drawn
        // blurred under the top bar's soft edge was read as clipped, in every scrolled state tried (probe runs
        // 47538123209, 47545200417, 47550242118), while the unscrolled state passed in every run.
        Key(screen: "Settings", route: .settingsRoot) { $0.buttons["settingsGroup.voice"].firstMatch },
        // Its last row, cut at the list's end as Settings opens: reached and checked whole between the bars.
        Key(screen: "Settings end", route: .settingsRoot, auditKeyText: false) { $0.buttons["settingsGroup.about"].firstMatch },
        Key(screen: "Lab", route: .settingsPush(.about, link: "labLink")) { $0.staticTexts["labHeadline"].firstMatch },
        // The licences' notices (THIRD_PARTY_NOTICES.md): a licence condition, audited like any screen (no ignores).
        Key(screen: "Licenses", route: .settingsPush(.about, link: "licensesLink")) { $0.staticTexts["licensesHeadline"].firstMatch },
        Key(screen: "Pair", route: .settingsPush(.bridge, link: "pairBridgeButton")) { $0.staticTexts["pairingInstructions"].firstMatch },
    ] }

    private static func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    override func setUp() {
        continueAfterFailure = true  // report every screen, not just the first that fails
    }

    /// One test per size, so a retry reruns only the size that failed (lead, run 47485494026).
    func testKeyTextsAtDefaultSize() {
        report(visit(contentSize: nil), size: "default")
    }

    /// At the largest size each screen also gets the text-clipped audit, which fails on any issue.
    func testKeyTextsAtAccessibilityXXXL() {
        report(visit(contentSize: Self.largest), size: "accessibilityXXXL")
    }

    /// The budget holds for a miss: a reach for an identifier no screen has gives up, false, within reachBudget, on
    /// the longest list the test reaches into (Settings > Bridge & Pairing at accessibilityXXXL).
    func testAReachForAMissingIdentifierGivesUpWithinTheBudget() {
        let app = launch(contentSize: Self.largest)
        SettingsNav.open(.bridge, in: app)
        let start = Date()
        let reached = scrollIntoReach(app, app.descendants(matching: .any)["noSuchIdentifierAnywhere"].firstMatch)
        let elapsed = Date().timeIntervalSince(start)
        print("AUDIT-DT-BUDGET missing identifier: reached=\(reached) elapsed=\(Int(elapsed)) s budget=\(Int(Self.reachBudget)) s")
        XCTAssertFalse(reached, "an identifier no screen has was reported reached")
        XCTAssertLessThanOrEqual(elapsed, Self.reachBudget, "a miss took \(Int(elapsed)) s, over the \(Int(Self.reachBudget)) s budget")
        app.terminate()
    }

    private func report(_ heights: [String: CGFloat], size: String) {
        for key in keys { print("AUDIT-DT-SCALE [\(key.screen)] \(size)=\(heights[key.screen] ?? 0)") }
    }

    private func launch(contentSize: String?) -> XCUIApplication {
        let app = XCUIApplication()
        // Reset caches: a chat saved by an earlier test replaced "Say Hi to Amika" on Amika and Chat (CI run
        // 47009983251, both sizes).
        // A named start (UITestStart): no first run saved, as these launches met before any test finished one (Compile
        // 49060850008: the Lite state an earlier test left behind put a 308 pt line above every tab here).
        // -AmikaUITestDigestTab: the plain start has no Mac, so no Digest tab (app-pro step 2); its screen is still judged here.
        app.launchArguments = ["-AmikaUITestResetCaches", "-AmikaStartState", "plain", "-AmikaUITestDigestTab"] + (contentSize.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? [])
        addUIInterruptionMonitor(withDescription: "Camera permission") { alert in
            for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app.launch()
        return app
    }

    /// Visits every screen; returns each key text's height once scrolled into reach (0 = not reachable).
    /// At the largest size it also runs the text-clipped audit on each screen and fails on any issue.
    private func visit(contentSize: String?) -> [String: CGFloat] {
        let sizeName = contentSize == nil ? "default size" : "accessibilityXXXL"
        let app = launch(contentSize: contentSize)
        var result: [String: CGFloat] = [:]
        for key in keys {
            let started = Date()
            switch key.route {
            case .tab(let name):
                XCTAssertTrue(tapTab(app, name), "\(key.screen): tab not reachable at \(sizeName)")
            case .eyes:
                Tabs.openEyes(in: app)
            case .settingsRoot:
                SettingsNav.root(in: app)
            case .settingsPush(let group, let link):
                SettingsNav.open(group, in: app)
                XCTAssertTrue(tapAfterScrolling(app, app.buttons[link].firstMatch),
                              "\(key.screen): \(link) not reachable in Settings > \(group.title) at \(sizeName)")
                answerSystemAlert(wait: 1)
            }
            if contentSize != nil && key.auditKeyText { auditClipped(app, screen: key.screen, at: "top") }
            let element = key.query(app)
            let reached = scrollIntoReach(app, element)
            XCTAssertTrue(reached, "\(key.screen): key text not reachable at \(sizeName)")
            if !reached { describeUnreached(app, screen: key.screen, size: sizeName) }
            result[key.screen] = reached ? element.frame.height : 0
            if contentSize != nil, reached, key.auditKeyText {
                clearBars(app, keeping: element, screen: key.screen)
                auditClipped(app, screen: key.screen, at: "key text")
            } else if contentSize != nil, reached {
                checkWhole(app, element, screen: key.screen)
            }
            print("AUDIT-DT-TIME [\(key.screen)] (\(sizeName)) \(Int(Date().timeIntervalSince(started))) s")
        }
        app.terminate()
        return result
    }

    /// Answers a system permission alert in front of the app, if one is up. The interruption monitor runs only when the
    /// test touches the app, and an audit doesn't: "“Amika” Would Like to Send You Notifications" (the hourly
    /// schedule's ask once first-run is skipped) stayed up and the audit failed with -902 "Invalid target app", twice
    /// (probe run 47531554516, Digest). `wait`: seconds to wait for an alert that may still be coming.
    @discardableResult
    private func answerSystemAlert(wait: TimeInterval = 0) -> String? {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        guard wait > 0 ? alert.waitForExistence(timeout: wait) : alert.exists else { return nil }
        let title = alert.label
        for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"] where alert.buttons[label].exists {
            alert.buttons[label].tap()
            print("AUDIT-DT-ALERT answered '\(label)' on '\(title)'")
            return title
        }
        return nil
    }

    /// Apple's text-clipped audit on what is on screen now; every issue fails (no AuditRules ignores here).
    private func auditClipped(_ app: XCUIApplication, screen: String, at place: String) {
        answerSystemAlert()
        AuditRules.settle(app, timeout: 5)
        LiteLineReport.log(app, screen: "DT \(screen) (\(place))")
        let clipped = Collected()  // a class, not a captured var: the handler closure is `sending` (Swift 6)
        func run() throws {
            try app.performAccessibilityAudit(for: .textClipped) { issue in
                let element = issue.element
                let line = "AUDIT-DT-CLIPPED [\(screen)] (\(place)) \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)"
                print(line)
                clipped.items.append(element?.label ?? issue.compactDescription)
                return true  // collected here so the failure message can name the screen and the text
            }
        }
        do {
            try run()
        } catch let error as NSError where error.domain == "com.apple.accessibilityAudit" && error.code == -902 {
            // "Invalid target app" (probe run 47522393927, on the first screen right after launch): the audit lost the
            // app. Say what was in front, bring the app back, and try once more; a second loss fails the test.
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let alerts = springboard.alerts.allElementsBoundByIndex.map { $0.label }
            print("AUDIT-DT-RETRY [\(screen)] (\(place)) -902: app state=\(app.state.rawValue) (4 = foreground) springboard alerts=\(alerts) | \(error.localizedDescription)")
            answerSystemAlert(wait: 2)
            if app.state != .runningForeground { app.activate() }
            AuditRules.settle(app, timeout: 5)
            do {
                try run()
            } catch {
                XCTFail("\(screen): text-clipped audit could not run at accessibilityXXXL, twice (state \(app.state.rawValue)): \(error)")
            }
        } catch {
            XCTFail("\(screen): text-clipped audit could not run at accessibilityXXXL: \(error)")
        }
        // Lead run 47514814572: Settings' root list, scrolled to its last row, gave one 'Text clipped' with no element
        // (label '', frame zero) and nothing else to read. Any clip now leaves what was on screen, frames and a
        // full-resolution shot, so the text can be named from the log (D-230's evidence, for this test).
        if !clipped.items.isEmpty { add(AuditRules.onScreen(app, prefix: "DT", screen: "\(screen)-\(place)")) }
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

    /// Scrolls until the element is on screen, within reachBudget. Lists build rows lazily, so a bottom row may not
    /// exist until scrolled to: scroll first, don't wait for existence first (as DesignUITests' theme picker).
    /// "Reached" = exists and its centre is inside the window (static texts and headers are often not hittable).
    /// Down the list first, then back up; each direction ends at the list's end, when a drag moves none of the loaded
    /// texts (loadedTexts). The stop it replaces compared the first cell and printed nothing, so whether it ever
    /// fired is not measured; a guess why it may not have: a SwiftUI Form shows no cell to compare.
    /// `towardTop`: look above first (the element is known to sit above where the list was left).
    private func scrollIntoReach(_ app: XCUIApplication, _ element: XCUIElement, towardTop: Bool = false) -> Bool {
        let deadline = Date().addingTimeInterval(Self.reachBudget - 10)  // the last drag and look fit in the 10 s left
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
        let top = listTop(app)
        for up in [!towardTop, towardTop] {
            var before = loadedTexts(app)
            while !visible() && Date() < deadline {
                scroll(app, up: up, top: top)
                let after = loadedTexts(app)
                if after.signature == before.signature {
                    print("AUDIT-DT-END (toward the \(up ? "bottom" : "top")) the list stopped moving: last loaded text '\(after.last)'")
                    break
                }
                before = after
            }
        }
        let reached = visible()
        if !reached && Date() >= deadline { print("AUDIT-DT-BUDGET gave up after \(Int(Self.reachBudget - 10)) s of drags") }
        return reached
    }

    /// Moves the list so no text is cut by the top bar's lower edge, preferring to move it down (the cut text comes out
    /// whole below the bar) while the key text stays in view, even if that cuts the key text's foot at the list's end.
    /// Evidence, Settings' root at accessibilityXXXL (one element-less 'Text clipped' when it fails):
    /// - its top state passes in every run, with 'About & Debug' cut at the list's end, about 6 pt above the tab bar;
    /// - it failed with a row cut by the top bar and About cut at its foot (run 47538123209), and with only 'Her Mind'
    ///   cut by the top bar and About whole, the list at its end (run 47545200417; both fullres shots in the logs).
    /// So the top bar's cut is the likelier cause, not the foot's: an inference from four states, not shown. Pair passed
    /// in run 47545200417 with a text cut by the top bar, but mostly hidden under it (143 to 360, bar at 298).
    /// Every drag adds 12 pt for touch slop (run 47538123209: 63 pt asked moved 53, and 10 pt did not move the list).
    private func clearBars(_ app: XCUIApplication, keeping key: XCUIElement, screen: String) {
        let bar = app.navigationBars.firstMatch
        guard bar.exists else { return }
        for _ in 0..<4 {
            let barBottom = bar.frame.maxY
            // Where the list's content is cut (shot, run 47538123209); the window's foot when the tab bar has minimised
            // (run 47545200417, Lab: tab bar frame zero, so the list's end read -8).
            let tabBar = AuditRules.tabBarFrame(app)
            let listEnd = (tabBar.isEmpty ? app.windows.firstMatch.frame.maxY : tabBar.minY) - 8
            let keyFrame = key.exists ? key.frame : .zero
            let texts = MainActor.assumeIsolated { Self.textFramesOnMain(app) }
            guard let cut = texts.first(where: { $0.frame.minY < barBottom - 1 && $0.frame.maxY > barBottom + 1 }) else { return }
            let down = barBottom - cut.frame.minY + 4  // the cut text comes out whole below the bar
            let up = -(cut.frame.maxY - barBottom + 4)  // or goes whole under it
            let dy: CGFloat
            if keyFrame.isEmpty || keyFrame.minY + down < listEnd - 40 {
                dy = down
            } else if keyFrame.minY + up > barBottom {
                dy = up
            } else {
                print("AUDIT-DT-STRADDLE [\(screen)] '\(cut.label)' frame=\(cut.frame) cut by the bar (\(Int(barBottom))), and no move keeps the key text in view")
                return
            }
            print("AUDIT-DT-STRADDLE [\(screen)] '\(cut.label)' frame=\(cut.frame) cut by the bar at \(Int(barBottom)): list moved \(Int(dy)) pt")
            let drag = dy + (dy < 0 ? -12 : 12)
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: barBottom + 150))
            start.press(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: 0, dy: drag)),
                        withVelocity: .slow, thenHoldForDuration: 0.5)
            AuditRules.settle(app, timeout: 3)
        }
    }

    /// The element's texts all whole between the top bar and the list's end, and inside the element: the list is
    /// dragged up until its foot clears the list's end (12 pt more for touch slop, run 47538123209).
    private func checkWhole(_ app: XCUIApplication, _ element: XCUIElement, screen: String) {
        let bar = app.navigationBars.firstMatch
        func listEnd() -> CGFloat {
            let tabBar = AuditRules.tabBarFrame(app)
            return (tabBar.isEmpty ? app.windows.firstMatch.frame.maxY : tabBar.minY) - 8
        }
        for _ in 0..<3 where element.exists && element.frame.maxY > listEnd() {
            let dy = element.frame.maxY - listEnd() + 4 + 12
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 8, dy: listEnd() - 40))
            start.press(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -dy)),
                        withVelocity: .slow, thenHoldForDuration: 0.5)
            AuditRules.settle(app, timeout: 3)
        }
        let top = bar.exists ? bar.frame.maxY : 0
        let row = element.frame
        let texts = element.staticTexts.allElementsBoundByIndex.map { ($0.label, $0.frame) }
        print("AUDIT-DT-WHOLE [\(screen)] row=\(row) bar=\(Int(top)) end=\(Int(listEnd())) texts=\(texts)")
        XCTAssertGreaterThanOrEqual(row.minY, top - 1, "\(screen): the row is under the top bar")
        XCTAssertLessThanOrEqual(row.maxY, listEnd() + 9, "\(screen): the row is cut at the list's end")
        XCTAssertFalse(texts.isEmpty, "\(screen): the row has no text")
        for (label, frame) in texts {
            XCTAssertTrue(row.insetBy(dx: -1, dy: -1).contains(frame), "\(screen): '\(label)' \(frame) runs outside its row \(row)")
        }
    }

    @MainActor
    private static func textFramesOnMain(_ app: XCUIApplication) -> [(label: String, frame: CGRect)] {
        guard let root = try? app.snapshot() else { return [] }
        var texts: [(label: String, frame: CGRect)] = []
        var stack = [root]
        while let node = stack.popLast() {
            if node.elementType == .staticText, !node.frame.isEmpty { texts.append((node.label, node.frame)) }
            stack.append(contentsOf: node.children.reversed())
        }
        return texts
    }

    /// Every static text the app has loaded now, label and frame, as one string, and the last one for the log. Taken
    /// from one snapshot of the app (one tree walk, as a single query would).
    private func loadedTexts(_ app: XCUIApplication) -> (signature: String, last: String) {
        // snapshot() is main-actor isolated and its result not Sendable (CI run 47259536886): only Strings come out.
        MainActor.assumeIsolated { Self.loadedTextsOnMain(app) }
    }

    @MainActor
    private static func loadedTextsOnMain(_ app: XCUIApplication) -> (signature: String, last: String) {
        guard let root = try? app.snapshot() else { return ("", "none") }
        var texts: [String] = []
        var stack = [root]
        while let node = stack.popLast() {
            if node.elementType == .staticText { texts.append("\(node.label)@\(node.frame)") }
            stack.append(contentsOf: node.children.reversed())
        }
        return (texts.joined(separator: "|"), texts.last ?? "none")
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
