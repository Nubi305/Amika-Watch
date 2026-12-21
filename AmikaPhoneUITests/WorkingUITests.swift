// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// docs/briefs/first-run.md step 7: "Is she working?". Made-up states only (-AmikaUITestWorking green | amber |
// firstMinute, AmikaCore WorkingInputs.uiTest): no device read, nothing private. Each line's words and tone match
// AmikaCore WorkingCheck's, every amber line shows its fix, the link from setup's last step opens the same screen,
// and Apple's audit runs at the default and the largest size, light and dark. Every wait polls for its event,
// bounded at 600 s (R-97200).
import XCTest
import AmikaCore

final class WorkingUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"
    private static let limit: TimeInterval = 600

    override func setUp() {
        continueAfterFailure = true  // every line of every state is reported
    }

    /// Each made-up state: the summary, then every line's tone, state, fix and button, as AmikaCore says them.
    func testEachStateShowsEveryLineGreenOrAmberWithItsFix() throws {
        for state in ["green", "amber", "firstMinute"] {
            let inputs = try XCTUnwrap(WorkingInputs.uiTest(state))
            let lines = WorkingCheck.lines(inputs)
            let app = launch(["-AmikaUITestWorking", state])
            openFromSettings(app)
            let summary = element(app, "workingSummary")
            XCTAssertTrue(summary.waitForExistence(timeout: Self.limit), "\(state): the summary")
            XCTAssertEqual(summary.label, WorkingCheck.summary(lines), state)
            XCTAssertEqual(element(app, "workingAnswer").label, WorkingCheck.answerLine(inputs), state)
            shot(app, "\(state)-top")
            for line in lines {
                let id = line.item.identifier
                let tone = element(app, "\(id).tone")
                XCTAssertTrue(Reach.element(tone, in: app), "\(state): no \(line.item.title) line")
                XCTAssertEqual(tone.label, "\(line.item.title): \(line.word)", "\(state) \(id)")
                XCTAssertEqual(element(app, "\(id).state").label, line.state, "\(state) \(id)")
                let fix = element(app, "\(id).fix")
                if let words = line.fix {
                    XCTAssertTrue(Reach.element(fix, in: app), "\(state) \(id): the fix shows")
                    XCTAssertEqual(fix.label, words, "\(state) \(id)")
                } else {
                    XCTAssertFalse(fix.exists, "\(state) \(id): green has no fix")
                }
                let button = app.buttons["\(id).action"].firstMatch
                if let action = line.action {
                    XCTAssertTrue(Reach.element(button, in: app), "\(state) \(id): its button")
                    XCTAssertEqual(button.label, action.title, "\(state) \(id)")
                } else {
                    XCTAssertFalse(button.exists, "\(state) \(id): no button")
                }
            }
            shot(app, "\(state)-end")
            app.terminate()
        }
    }

    /// The four looks: default and largest size, light and dark.
    private static let looks: [(size: String?, scheme: String?)] = [(nil, nil), (largest, nil), (nil, "dark"), (largest, "dark")]
    private static func lookName(_ look: (size: String?, scheme: String?)) -> String {
        "\(look.size == nil ? "default" : "ax")-\(look.scheme ?? "light")"
    }

    /// Apple's audit on the screen: every line amber (the longest), and all green, in all four looks (review-56). The
    /// whole screen's audit did not complete in time (code -56, Compiles 50628380047 and 50636694102), so the rows are
    /// audited in two halves, each its own test (the lead's ruling): the screen shows only that half's rows
    /// (`-AmikaUITestWorkingRows`, AmikaCore WorkingRowsHalf), audited at the top and, where the half's last row is not
    /// on screen there, again with it in view. Each audit waits for the content to hold still first.
    func testTheTopRowsPassTheAuditAtEverySizeLightAndDark() throws {
        try auditHalf(.top)
    }

    func testTheLowerRowsPassTheAuditAtEverySizeLightAndDark() throws {
        try auditHalf(.lower)
    }

    private func auditHalf(_ half: WorkingRowsHalf) throws {
        for state in ["amber", "green"] {
            let rows = half.rows(WorkingCheck.lines(try XCTUnwrap(WorkingInputs.uiTest(state))))
            for look in Self.looks {
                let app = launch(["-AmikaUITestWorking", state, "-AmikaUITestWorkingRows", half.rawValue],
                                 size: look.size, scheme: look.scheme)
                openFromSettings(app)
                XCTAssertTrue(element(app, "workingSummary").waitForExistence(timeout: Self.limit))
                let name = "\(state)-\(half.rawValue)-\(Self.lookName(look))"
                shot(app, name)
                try audit(app, name, tabBar: AuditRules.tabBarFrame(app))
                guard let lastRow = rows.last else { XCTFail("\(name): no rows"); continue }
                let last = element(app, "\(lastRow.item.identifier).state")
                if !Reach.inBand(last, app) {
                    // Short held drags down the list, each waiting for stillness: at the largest size a half is several
                    // screens, and Reach.element's search missed it there (Compile 50668553187).
                    for _ in 0..<40 where !Reach.inBand(last, app) {
                        Reach.drag(app, up: true)
                        AuditRules.waitStill(app)
                    }
                    XCTAssertTrue(Reach.inBand(last, app), "\(name): the half's last line")
                    shot(app, "\(name)-lower")
                    try audit(app, "\(name)-lower", tabBar: AuditRules.tabBarFrame(app))
                }
                app.terminate()
            }
        }
    }

    /// Setup's sheet and the Watch step's install ways (a made-up Watch with Amika not installed), audited in all four
    /// looks (review-56).
    func testTheSetupSheetAndTheWatchStepPassTheAuditInEveryLook() throws {
        for look in Self.looks {
            let name = Self.lookName(look)
            let app = launch(["-AmikaResetOnboarding", "-AmikaUITestWorking", "firstMinute", "-AmikaUITestWatchNoApp"],
                             size: look.size, scheme: look.scheme)
            toDefaults(app) {
                let way = self.element(app, "onboardingWatchWay.0")
                XCTAssertTrue(way.waitForExistence(timeout: Self.limit), "\(name): the Watch step's install ways")
                XCTAssertEqual(way.label, SetupWatchInstall.ways[0], "TestFlight first")
                self.shot(app, "watch-step-\(name)")
                try? self.audit(app, "watch-step-\(name)", tabBar: .zero)
            }
            tap(app, "onboardingWorking")
            XCTAssertTrue(element(app, "workingSummary").waitForExistence(timeout: Self.limit), "\(name): the sheet")
            shot(app, "setup-sheet-\(name)")
            try audit(app, "setup-sheet-\(name)", tabBar: .zero)
            app.terminate()
        }
    }

    /// Setup's last step links to the same screen, in a sheet; Done closes it and Finish still lands on Home.
    func testSetupsLastStepLinksToTheScreen() throws {
        let app = launch(["-AmikaResetOnboarding", "-AmikaUITestWorking", "firstMinute"])
        toDefaults(app)
        tap(app, "onboardingWorking")
        let summary = element(app, "workingSummary")
        XCTAssertTrue(summary.waitForExistence(timeout: Self.limit), "the link opens Is she working?")
        let lines = WorkingCheck.lines(try XCTUnwrap(WorkingInputs.uiTest("firstMinute")))
        XCTAssertEqual(summary.label, WorkingCheck.summary(lines))
        XCTAssertEqual(element(app, "working.mind.state").label, "Downloading: 30%")
        shot(app, "setup-sheet")
        try audit(app, "setup-sheet-default-light", tabBar: .zero)
        tap(app, "workingDone")
        XCTAssertTrue(poll { !summary.exists }, "Done closes it")
        tap(app, "onboardingFinish")
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: Self.limit), "Finish lands on Home")
    }

    // MARK: - Helpers

    private func launch(_ extra: [String], size: String? = nil, scheme: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + extra
            + (size.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? [])
            + (scheme.map { ["-AmikaScheme", $0] } ?? [])
        addUIInterruptionMonitor(withDescription: "system alert") { alert in
            for label in ["Don\u{2019}t Allow", "Don't Allow", "Not Now", "OK"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app.launch()
        return app
    }

    /// Settings > Is she working? (the row under Setup).
    private func openFromSettings(_ app: XCUIApplication) {
        SettingsNav.root(in: app)
        let row = app.buttons["settingsWorking"].firstMatch
        XCTAssertTrue(Reach.element(row, in: app), "Settings has the Is she working? row")
        row.tap()
        XCTAssertTrue(app.navigationBars[WorkingCheck.title].waitForExistence(timeout: Self.limit), "the screen opens")
    }

    /// The first run to its last step: Later on her look (when offered) and her mind, just the iPhone, no country.
    /// `atWatch` runs on the Watch step, before Next.
    private func toDefaults(_ app: XCUIApplication, atWatch: () -> Void = {}) {
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        let look = title(app, "Her look"), next = title(app, "Before we start")
        XCTAssertTrue(poll { look.exists || next.exists }, "her look's step or the disclaimer")
        if look.exists { tap(app, "onboardingLookLater") }
        waitForTitle(app, "Before we start")
        tap(app, "onboardingAgree")
        waitForTitle(app, "Her mind")
        tap(app, "onboardingMindLater")
        waitForTitle(app, "Notifications")
        tap(app, "onboardingAllow")
        waitForTitle(app, "Microphone")
        tap(app, "onboardingAllow")
        waitForTitle(app, "Your Apple Watch")
        atWatch()
        tap(app, "onboardingNext")
        waitForTitle(app, "Your Mac (optional)")
        tap(app, "onboardingJustPhone")
        waitForTitle(app, "Try her out")
        tap(app, "onboardingNext")
        waitForTitle(app, "Your helpline country")
        tap(app, "onboardingSkip")
        waitForTitle(app, "Pick your defaults")
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func title(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "identifier == 'onboardingTitle' AND label == %@", text)).firstMatch
    }

    private func tap(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: Self.limit), "no \(id)", file: file, line: line)
        for _ in 0..<12 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    private func waitForTitle(_ app: XCUIApplication, _ text: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(title(app, text).waitForExistence(timeout: Self.limit), "the step '\(text)' did not show", file: file, line: line)
    }

    /// Polls for a condition, every half second, bounded at 600 s (R-97200).
    private func poll(_ condition: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < Self.limit {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        return condition()
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "working-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Moves the content so no line is cut by the top bar or sits in the last `edge` points above the tab bar, where
    /// iOS 26's scroll edge effect fades it (Compile 50668553187, once the halves let the audit finish: workingAnswer
    /// at y 155...219 under a top bar ending at 186, and a row's state at y 770...790 over a tab bar at 791). A line is
    /// moved wholly past the edge, up first, and down when the list is at its end; at most four short held drags.
    private func clearEdges(_ app: XCUIApplication, _ screen: String) {
        let edge: CGFloat = 24
        // A held drag loses about 10 points to the touch slop before the list moves, so a drag of a few points moved
        // nothing and the direction flipped back and forth (Compile 50691296362: drag -9, 112, -9, 112, the line never
        // cleared). Every drag is at least `least` long and carries the slop on top of what it needs.
        let slop: CGFloat = 12
        let least: CGFloat = 32
        var up = true
        for _ in 0..<8 {
            let band = Reach.band(app)
            let frames = app.scrollViews.firstMatch.staticTexts.allElementsBoundByIndex.compactMap { Reach.frame(of: $0) }
            let cutAtTop = frames.filter { $0.minY < band.top - 1 && $0.maxY > band.top + 1 }.max { $0.maxY < $1.maxY }
            let fadedAtBottom = frames.filter { $0.maxY > band.bottom - edge && $0.minY < band.bottom - 1 }.min { $0.minY < $1.minY }
            guard let line = cutAtTop ?? fadedAtBottom else { return }
            let atTop = cutAtTop != nil
            // Up: the line goes wholly under the top bar, or wholly above the faded band. Down: wholly below the top
            // bar, or wholly under the tab bar (the audit's own rule for a line there, D-25).
            let need: CGFloat = up
                ? (atTop ? line.maxY - band.top + 6 : line.maxY - (band.bottom - edge) + 6)
                : (atTop ? band.top - line.minY + 6 : band.bottom - line.minY + 6)
            let dy = (up ? -1 : 1) * max(need + slop, least)
            print("AUDIT-WORKING-EDGE [\(screen)] line at y \(Int(line.minY))...\(Int(line.maxY)), band \(Int(band.top))...\(Int(band.bottom)): drag \(Int(dy))")
            let before = AuditRules.frames(app)
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: dy > 0 ? 0.35 : 0.7))
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: dy)),
                        withVelocity: .slow, thenHoldForDuration: 0.5)
            AuditRules.waitStill(app)
            if !AuditRules.movement(from: before, to: AuditRules.frames(app)).moved { up.toggle() }  // at the list's end
        }
    }

    /// Waits until the content holds still (two reads of every label's frame half a second apart agree), then audits.
    /// Bounded at 600 s (R-97200); the audit's own steadiness is printed with each run (AUDIT-STEADY).
    private func audit(_ app: XCUIApplication, _ screen: String, tabBar: CGRect) throws {
        AuditRules.settle(app)
        if !tabBar.isEmpty { clearEdges(app, screen) }
        var before = AuditRules.frames(app)
        let still = poll {
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            let after = AuditRules.frames(app)
            defer { before = after }
            return !AuditRules.movement(from: before, to: after).moved
        }
        XCTAssertTrue(still, "\(screen): the content never held still")
        // Apple's audit can stop with "Audit failed to complete in time" (code -56; Compiles 50621431459 and 50628380047,
        // at different places on this long screen): it measured nothing. It then runs again in two shorter halves,
        // contrast alone and every other type, and every failure of either fails the test; a timeout there fails too.
        var outcome: AuditRules.Outcome
        do {
            outcome = try AuditRules.steadyAudit(app, prefix: "AUDIT-WORKING", screen: screen, tabBar: tabBar, in: self,
                                                 evidence: "working-\(screen)", failNow: false)
        } catch let error as NSError where error.domain == "com.apple.xcode.xctest.accessibilityAudit" && error.code == -56 {
            print("AUDIT-WORKING-RETRY [\(screen)] the audit did not complete in time; contrast, then the other types")
            let contrast = try AuditRules.steadyAudit(app, for: .contrast, prefix: "AUDIT-WORKING", screen: screen,
                                                      tabBar: tabBar, in: self, evidence: "working-\(screen)-contrast", failNow: false)
            let rest = try AuditRules.steadyAudit(app, for: XCUIAccessibilityAuditType.all.subtracting(.contrast),
                                                  prefix: "AUDIT-WORKING", screen: screen, tabBar: tabBar, in: self,
                                                  evidence: "working-\(screen)-rest", failNow: false)
            outcome = rest
            outcome.failures = contrast.failures + rest.failures
            if contrast.steadiness == .moving { outcome.steadiness = .moving }
        }
        print("AUDIT-WORKING-STEADY [\(screen)] \(outcome.steadiness.rawValue), \(outcome.failures.count) failure(s)")
        outcome.failures.forEach { XCTFail("\(screen): \($0)") }
    }
}
