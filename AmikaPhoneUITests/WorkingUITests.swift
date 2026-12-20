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
                XCTAssertEqual(tone.label, "\(line.item.title): \(line.tone.word)", "\(state) \(id)")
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

    /// Apple's audit on the screen: every line amber (the longest), and all green, at both sizes, light and dark.
    func testTheScreenPassesTheAuditAtEverySizeLightAndDark() throws {
        let runs: [(state: String, size: String?, scheme: String?)] = [
            ("amber", nil, nil), ("amber", Self.largest, nil), ("amber", nil, "dark"), ("amber", Self.largest, "dark"),
            ("green", nil, nil), ("green", Self.largest, "dark"),
        ]
        for run in runs {
            let app = launch(["-AmikaUITestWorking", run.state], size: run.size, scheme: run.scheme)
            openFromSettings(app)
            XCTAssertTrue(element(app, "workingSummary").waitForExistence(timeout: Self.limit))
            let name = "\(run.state)-\(run.size == nil ? "default" : "ax")-\(run.scheme ?? "light")"
            shot(app, name)
            try audit(app, name, tabBar: AuditRules.tabBarFrame(app))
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
    private func toDefaults(_ app: XCUIApplication) {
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

    private func audit(_ app: XCUIApplication, _ screen: String, tabBar: CGRect) throws {
        AuditRules.settle(app)
        try AuditRules.steadyAudit(app, prefix: "AUDIT-WORKING", screen: screen, tabBar: tabBar, in: self,
                                   evidence: "working-\(screen)", failNow: false).failures
            .forEach { XCTFail("\(screen): \($0)") }
    }
}
