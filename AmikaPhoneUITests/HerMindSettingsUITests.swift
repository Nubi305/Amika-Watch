// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// Settings > Her Mind on an iPhone with no Mac paired and her mind here (-AmikaStartState mindReady, made up): no line
// about turns waiting for a Mac, and every choice of the picker whole (Apple's clipped-text audit), at the default and
// the largest size. Every wait is bounded at 600 s (R-97200).
import XCTest
import AmikaCore

final class HerMindSettingsUITests: XCTestCase {
    func testWithNoMacNothingWaitsForOneAndThePickerIsWhole() throws {
        continueAfterFailure = true
        for size in [nil, "UICTContentSizeCategoryAccessibilityXXXL"] as [String?] {
            let name = size == nil ? "default" : "ax"
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaUITest", "-AmikaStartState", "mindReady"]
                + (size.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? [])
            app.launch()
            XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 600), "\(name): the app opens")
            SettingsNav.open(.mind, in: app)
            let line = app.staticTexts["brainSettingLine"].firstMatch
            XCTAssertTrue(Reach.element(line, in: app), "\(name): the line under the picker")
            XCTAssertEqual(line.label, "This iPhone answers.", name)
            for choice in ["Auto", "Mac", "iPhone"] {
                let whole = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", choice)).firstMatch
                XCTAssertTrue(whole.exists, "\(name): the choice \(choice)")
            }
            XCTAssertFalse(app.descendants(matching: .any)["brainTurnsWaiting"].exists, "\(name): nothing waits for a Mac")
            XCTAssertFalse(app.staticTexts["Turns waiting for your Mac"].exists, "\(name): nothing waits for a Mac")
            try AuditRules.steadyAudit(app, for: .textClipped, prefix: "AUDIT-HER-MIND", screen: "her-mind-\(name)",
                                       tabBar: AuditRules.tabBarFrame(app), in: self)
            app.terminate()
        }
    }

    /// Setup's step 3 with her mind already here: one sentence, that she is, and Next.
    func testSetupSaysOnlyThatHerMindIsHere() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaResetOnboarding", "-AmikaSeedMindDownload", "ready"]
        app.launch()
        let words = app.staticTexts["onboardingMindAsk"].firstMatch
        XCTAssertTrue(app.buttons["onboardingNext"].firstMatch.waitForExistence(timeout: 600), "the first step")
        let started = Date()
        // Meet Amika, her look (when offered), the disclaimer: on to her mind's step, whichever are shown.
        while !words.exists, Date().timeIntervalSince(started) < 600 {
            for id in ["onboardingLookLater", "onboardingAgree", "onboardingNext"] {
                let button = app.buttons[id].firstMatch
                if !words.exists, button.exists, button.isHittable { button.tap(); break }
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        XCTAssertTrue(words.exists, "her mind's step")
        XCTAssertEqual(words.label, MindDownloadText.ready)
        for id in ["mindReadyNotice", "mindProgressLine"] {
            XCTAssertFalse(app.descendants(matching: .any)[id].exists, "\(id): a second line about the same thing")
        }
        XCTAssertFalse(app.staticTexts[OnboardingText.mindChosen].exists, "nothing is on its way")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "setup-mind-here"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
