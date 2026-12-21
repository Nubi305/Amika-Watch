// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// First run on the iPhone (spec 16.2, 16.15, 19.3, 20.2; docs/briefs/onboarding.md): every step from a fresh install,
/// the way out to Demo Mode with its mock digest and mock reply, resuming, "Show setup again", and starting over after
/// Delete All. `-AmikaResetOnboarding` is the fresh install (first-run is off in the simulator without it, so every
/// other UI test launches straight into the app); `-AmikaUITest` answers the permission prompts without the system
/// alerts and keeps the Bridge test off the network (`-AmikaUITestBridgeOK`: the Bridge answers).
/// Apple's accessibility audit runs on every step with the shared AuditRules.
final class OnboardingUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + arguments
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "onboarding-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        AuditRules.settle(app, timeout: 5)
        // The audit's failure stopped the test where it was (continueAfterFailure is false here), so in run
        // 47437996197 nothing after it ran: no AUDIT-SYSTEM, no screenshot after. Continue through the audit and
        // what describes it; the failure still fails the test, and it stops right after.
        continueAfterFailure = true
        // The Bridge address field keeps its height through the audit's own text-size change: it grew 20 pt in lead
        // run 47537418155 and moved 'Test Connection' and 'Skip Setup' mid-audit, which then failed contrast.
        let field = app.textFields["onboardingBridgeURL"].firstMatch
        let fieldBefore = field.exists ? field.frame : nil
        let audited = Result { try AuditRules.steadyAudit(app, prefix: "AUDIT-ONBOARDING", screen: screen, tabBar: .zero,
                                                          in: self, evidence: "onboarding-\(screen)") }
        if let fieldBefore, field.exists {
            print("AUDIT-ONBOARDING [\(screen)] onboardingBridgeURL before=\(fieldBefore) after=\(field.frame)")
            XCTAssertEqual(field.frame.height, fieldBefore.height, accuracy: 1,
                           "the Bridge address field changed height during the audit of \(screen)")
            XCTAssertEqual(field.frame.minY, fieldBefore.minY, accuracy: 1,
                           "the Bridge address field moved during the audit of \(screen)")
        }
        continueAfterFailure = false
        _ = try audited.get()
    }

    /// At the largest text size: nothing clipped on this step (no ignore rules for this one).
    private func auditClipped(_ app: XCUIApplication, _ screen: String) {
        AuditRules.settle(app, timeout: 5)
        let clipped = Collected()
        do {
            try app.performAccessibilityAudit(for: .textClipped) { issue in
                print("AUDIT-ONBOARDING-CLIPPED [\(screen)] \(issue.compactDescription) | label='\(issue.element?.label ?? "")' id='\(issue.element?.identifier ?? "")' frame=\(issue.element?.frame ?? .zero)")
                clipped.items.append(issue.element?.label ?? issue.compactDescription)
                return true
            }
        } catch {
            XCTFail("\(screen): the text-clipped audit could not run: \(error)")
        }
        XCTAssertEqual(clipped.items, [], "\(screen): text clipped at the largest text size")
    }

    private final class Collected: @unchecked Sendable {  // only touched on the test's thread
        var items: [String] = []
    }

    /// Scrolls the control into reach, then taps it.
    private func tap(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id].firstMatch
        _ = button.waitForExistence(timeout: 10)
        for _ in 0..<14 where !(button.exists && button.isHittable) { app.swipeUp() }
        XCTAssertTrue(button.exists && button.isHittable, "\(id) is not reachable", file: file, line: line)
        button.tap()
    }

    private func waitForTitle(_ app: XCUIApplication, _ title: String, file: StaticString = #filePath, line: UInt = #line) {
        // The query is made outside the assertion and the predicate inline: a predicate held in a local and used inside
        // XCTAssertTrue's autoclosure is "sending 'predicate' risks causing data races" on Xcode 26.3 (Swift 6.2).
        let step = app.staticTexts.matching(NSPredicate(format: "identifier == 'onboardingTitle' AND label == %@", title)).firstMatch
        let shown = step.waitForExistence(timeout: 10)
        XCTAssertTrue(shown, "the step '\(title)' did not show", file: file, line: line)
    }

    /// Her look's step after the greeting, offered only while no pack is kept: a made-up pack left on the simulator by
    /// an earlier suite (-AmikaUITestFullBodyPack) rightly takes it away, so either step is waited for (R-97200).
    private func lookOffered(_ app: XCUIApplication) -> Bool {
        let look = app.staticTexts.matching(NSPredicate(format: "identifier == 'onboardingTitle' AND label == %@", "Her look")).firstMatch
        let next = app.staticTexts.matching(NSPredicate(format: "identifier == 'onboardingTitle' AND label == %@", "Before we start")).firstMatch
        let started = Date()
        while !look.exists, !next.exists, Date().timeIntervalSince(started) < 600 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        XCTAssertTrue(look.exists || next.exists, "her look's step or the disclaimer after the greeting")
        if !look.exists { print("ONBOARDING her look's step not offered (a pack is kept)") }
        return look.exists
    }

    private func passLook(_ app: XCUIApplication) {
        if lookOffered(app) { tap(app, "onboardingLookLater") }
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// Welcome, the disclaimer and her mind (Later: nothing downloads), then on to the first permission.
    private func passWelcome(_ app: XCUIApplication) {
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        passLook(app)
        waitForTitle(app, "Before we start")
        tap(app, "onboardingAgree")
        passMind(app)
        waitForTitle(app, "Notifications")
    }

    /// Her mind (docs/briefs/easy-setup.md): Later, or Continue when this build has no mind to offer.
    private func passMind(_ app: XCUIApplication) {
        waitForTitle(app, "Her mind")
        tap(app, app.buttons["onboardingMindLater"].waitForExistence(timeout: 5) ? "onboardingMindLater" : "onboardingNext")
    }

    private func skipToDemoMode(_ app: XCUIApplication) {
        passWelcome(app)
        tap(app, "onboardingDemo")
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 10), "Demo Mode must land in the app")
    }

    /// Every step in order, with what each must say. `check` runs on each step once it is on screen.
    private func walkWholeFlow(_ app: XCUIApplication, check: (String) throws -> Void) rethrows {
        waitForTitle(app, "Meet Amika on your wrist")
        XCTAssertTrue(labelled(app, "Hi, I'm Amika").exists, "her welcome line")
        XCTAssertFalse(app.buttons["onboardingDemo"].exists, "no Demo Mode skip before the disclaimer")
        try check("welcome")
        tap(app, "onboardingHearHer")
        tap(app, "onboardingNext")

        // First-run brief: with no pack kept, her look's step, with the stand-in and both ways on.
        if lookOffered(app) {
            XCTAssertTrue(labelled(app, "This is the stand-in look").exists, "it says the look shown is the stand-in")
            XCTAssertTrue(app.buttons["onboardingLookAdd"].exists && app.buttons["onboardingLookLater"].exists)
            try check("look")
            tap(app, "onboardingLookLater")
        }

        waitForTitle(app, "Before we start")
        XCTAssertTrue(labelled(app, "Amika is an AI companion, not a medical professional.").exists)
        XCTAssertTrue(labelled(app, "not for children").exists)
        try check("disclaimer")
        tap(app, "onboardingAgree")

        waitForTitle(app, "Her mind")
        try check("mind")
        passMind(app)

        waitForTitle(app, "Notifications")
        XCTAssertTrue(labelled(app, "So Amika can tap you every hour").exists)
        XCTAssertFalse(app.buttons["onboardingSkip"].exists, "notifications has no Skip (spec 16.2)")
        try check("notifications")
        tap(app, "onboardingAllow")

        waitForTitle(app, "Microphone")
        XCTAssertTrue(labelled(app, "Audio is processed and deleted, never stored").exists, "spec 20.3")
        try check("microphone")
        tap(app, "onboardingAllow")

        // docs/briefs/easy-setup.md: Health and Camera are asked at first use; the Watch, then the Mac (optional);
        // mail is asked only on the Mac's path.
        waitForTitle(app, "Your Apple Watch")
        try check("watch")
        tap(app, "onboardingNext")

        waitForTitle(app, "Your Mac (optional)")
        try check("mac")
        tap(app, "onboardingAddMac")

        waitForTitle(app, "Connect your Mac")
        XCTAssertTrue(labelled(app, "find devices on your local network").exists, "local network, asked in context")
        XCTAssertFalse(app.buttons["onboardingNext"].exists, "Continue needs a passing test")
        // CI run 47230154742 (and 47019368397 before the settle grew): the audit reported "Contrast failed" on Test
        // Connection here although the screenshot shows it enabled at full colour. The step had just slid in: wait
        // for the button to be enabled and to stop moving before the audit, and print its state.
        // Enabled is waited for; hittable is not: at the largest text size the button is below the fold (CI run
        // 47246593839 timed out here in testEveryStepWorksAtTheLargestTextSize), and the audit is of the screen as
        // it opens. Only when it is on screen is its frame watched until it stops moving.
        let test = app.buttons["onboardingTest"]
        let ready = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: test)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed, "Test Connection is not enabled on the Bridge step")
        var last = test.frame
        for _ in 0..<12 where test.isHittable {
            Thread.sleep(forTimeInterval: 0.25)
            if test.frame == last { break }
            last = test.frame
        }
        print("AUDIT-ONBOARDING [bridge] onboardingTest enabled=\(test.isEnabled) frame=\(test.frame)")
        try check("bridge")
        tap(app, "onboardingTest")
        XCTAssertTrue(labelled(app, "Connected").waitForExistence(timeout: 10))
        tap(app, "onboardingNext")

        waitForTitle(app, "Gmail / Outlook")
        try check("mail")
        tap(app, "onboardingAllow")

        waitForTitle(app, "Try her out")
        tap(app, "onboardingTry-talk")
        // Easy setup: with no Bridge answering in the app (UI tests), Say hi is the real path on this iPhone, labelled.
        let reply = app.staticTexts["onboardingTryResult-talk"].firstMatch
        XCTAssertTrue(reply.waitForExistence(timeout: 70), "Say hi gives a reply")
        XCTAssertTrue(reply.label.hasPrefix("Her mind:") || reply.label.hasPrefix("Lite:"), "labelled: '\(reply.label)'")
        tap(app, "onboardingTry-digest")
        XCTAssertTrue(labelled(app, "Sarah Lee").waitForExistence(timeout: 10), "the mock digest")
        try check("try")
        tap(app, "onboardingNext")

        // The helpline country (easy setup, the lead's gap check 7 (c)).
        waitForTitle(app, "Your helpline country")
        try check("crisis-country")
        tap(app, "onboardingNext")

        waitForTitle(app, "Pick your defaults")
        try check("defaults")
        tap(app, "onboardingFinish")
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 10), "Finish must land on Home")
    }

    func testAFreshInstallWalksEveryStepAndEveryStepPassesTheAudit() throws {
        let app = launch(["-AmikaResetOnboarding", "-AmikaUITestBridgeOK"])
        try walkWholeFlow(app) { step in
            shot(app, step)
            try audit(app, step)
        }
        // Finished: the next launch goes straight to the app.
        app.terminate()
        let again = launch(["-AmikaOnboarding"])
        XCTAssertTrue(again.tabBars.buttons["Amika"].waitForExistence(timeout: 10))
        XCTAssertFalse(again.staticTexts["onboardingTitle"].exists)
    }

    /// hig-audit finding 4 (App Review 5.1.1): the privacy policy is one tap from the first-run disclaimer. It opens
    /// the bundled PRIVACY.md (its first section heading on screen), passes the audit, and Done goes back to the
    /// disclaimer with the terms and "I understand" as they were.
    func testTheDisclaimerOpensThePrivacyPolicy() throws {
        let app = launch(["-AmikaResetOnboarding", "-AmikaUITestBridgeOK"])
        waitForTitle(app, "Meet Amika on your wrist")
        tap(app, "onboardingNext")
        passLook(app)
        waitForTitle(app, "Before we start")
        XCTAssertTrue(labelled(app, "Amika is an AI. She is not a human").exists, "the AI disclosure stays (TECH-11)")
        tap(app, "onboardingPrivacy")
        let headline = app.staticTexts["privacyHeadline"].firstMatch
        XCTAssertTrue(headline.waitForExistence(timeout: 600), "the privacy policy's screen")
        let section = app.staticTexts.matching(NSPredicate(format: "label == %@", "What leaves your iPhone")).firstMatch
        XCTAssertTrue(section.waitForExistence(timeout: 600), "PRIVACY.md's first section, from the bundle")
        XCTAssertFalse(labelled(app, "not in this build").exists, "the bundled file was found")
        shot(app, "privacy-policy")
        try audit(app, "privacy-policy")
        tap(app, "privacyDone")
        waitForTitle(app, "Before we start")
        XCTAssertTrue(app.buttons["onboardingAgree"].waitForExistence(timeout: 600), "back on the disclaimer")
    }

    /// docs/briefs/wrist.md part 2: the last step asks to put Amika on the watch face, says why (her hourly and her face
    /// on the wrist) and how, and passes the audit. `-AmikaUITestWatchFace` stands in for a paired Watch with the app.
    func testTheWatchFaceStepAsksWithWhyAndPassesTheAudit() throws {
        let app = launch(["-AmikaResetOnboarding", "-AmikaUITestBridgeOK", "-AmikaUITestWatchFace"])
        try walkWholeFlow(app) { step in
            guard step == "defaults" else { return }
            let card = app.staticTexts["onboardingWatchFace"].firstMatch
            for _ in 0..<14 where !(card.exists && card.isHittable) { app.swipeUp() }
            XCTAssertTrue(card.waitForExistence(timeout: 10), "the watch-face step is on Pick your defaults")
            XCTAssertEqual(card.label, "Put Amika on your watch face")
            XCTAssertTrue(labelled(app, "her hourly comes from your wrist").exists, "the why: her hourly")
            XCTAssertTrue(labelled(app, "see her face every time you raise your wrist").exists, "the why: her face")
            XCTAssertTrue(labelled(app, "Choose Amika.").exists, "the how")
            shot(app, "watch-face")
            try audit(app, "watch-face")
        }
    }

    func testEveryStepWorksAtTheLargestTextSize() {
        let app = launch(["-AmikaResetOnboarding", "-AmikaUITestBridgeOK", "-UIPreferredContentSizeCategoryName", Self.largest])
        walkWholeFlow(app) { step in
            shot(app, "xxxl-\(step)")
            auditClipped(app, step)
        }
    }

    func testAFailedBridgeTestSaysWhyAndHowToFix() throws {
        let app = launch(["-AmikaResetOnboarding"])
        passWelcome(app)
        tap(app, "onboardingAllow")  // notifications
        tap(app, "onboardingAllow")  // microphone (the Watch asks); Health and Camera are asked at first use
        waitForTitle(app, "Your Apple Watch")
        tap(app, "onboardingNext")
        waitForTitle(app, "Your Mac (optional)")
        tap(app, "onboardingAddMac")
        waitForTitle(app, "Connect your Mac")
        tap(app, "onboardingTest")
        XCTAssertTrue(labelled(app, "Bridge offline - Check Mac is on").waitForExistence(timeout: 10), "the exact error")
        XCTAssertTrue(labelled(app, "Mac asleep?").exists, "how to fix")
        XCTAssertFalse(app.buttons["onboardingNext"].exists)
        // Test Connection is disabled (dimmed) while the test runs; the error shows before it is enabled again, and
        // the audit measured the dimmed button, "Contrast failed" (CI run 47208824525; the screenshot, taken
        // later, shows it at full colour). Audit once it is enabled.
        let test = app.buttons["onboardingTest"]
        let enabled = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: test)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 10), .completed, "Test Connection stays disabled after the test")
        shot(app, "bridge-failed")
        try audit(app, "bridge-failed")
        tap(app, "onboardingDemo")
        XCTAssertTrue(app.tabBars.buttons["Amika"].waitForExistence(timeout: 10))
    }

    func testDemoModeShowsTheMockDigestAndAMockReply() throws {
        // An empty Chat: Say hi in another test's onboarding is a real turn now, and Chat keeps turns across launches.
        let app = launch(["-AmikaResetOnboarding", "-AmikaUITestResetCaches"])
        skipToDemoMode(app)
        XCTAssertTrue(labelled(app, "Demo Mode - Connect Bridge in Settings").waitForExistence(timeout: 10))

        app.tabBars.buttons["Digest"].tap()
        XCTAssertTrue(labelled(app, "Made-up messages").waitForExistence(timeout: 10), "the mock digest is labelled Demo")
        XCTAssertTrue(labelled(app, "Sarah Lee").exists && labelled(app, "Mike Chen").exists && labelled(app, "Ana Ruiz").exists)
        XCTAssertFalse(labelled(app, "Couldn't load messages").exists, "Demo Mode is not an error")
        shot(app, "demo-digest")
        try audit(app, "demo-digest")

        app.tabBars.buttons["Chat"].tap()
        tap(app, "demoSayHi")
        XCTAssertTrue(labelled(app, "You: Hi Amika").waitForExistence(timeout: 10))
        XCTAssertTrue(labelled(app, "Amika: This is Demo Mode").exists, "the mock reply")
        shot(app, "demo-chat")
        try audit(app, "demo-chat")
    }

    func testFirstRunResumesWhereItStopped() {
        let app = launch(["-AmikaResetOnboarding"])
        passWelcome(app)
        tap(app, "onboardingAllow")
        waitForTitle(app, "Microphone")
        app.terminate()
        let again = launch(["-AmikaOnboarding"])
        waitForTitle(again, "Microphone")
    }

    func testShowSetupAgainAndStartingOverAfterDeleteAll() {
        let app = launch(["-AmikaResetOnboarding", "-AmikaUITestDeleteBusy"])
        skipToDemoMode(app)

        SettingsNav.open(.about, in: app)
        tap(app, "showSetupAgain")
        waitForTitle(app, "Meet Amika on your wrist")
        skipToDemoMode(app)

        // Delete All (the busy Bridge stand-in, then forced): the result stays readable; leaving Settings starts over.
        SettingsNav.open(.privacy, in: app)
        tap(app, "deleteAllButton")
        let alert = app.alerts["Delete All My Amika Data?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        let field = alert.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        field.tap()
        field.typeText("DELETE")
        alert.buttons["Delete"].tap()
        // The wipe waits for this iPhone's uploads (up to 20 s) before the outcome and its button show; tap()'s own
        // 10 s wait then swiped past it (CI run 47009983251: "deleteAllForceButton is not reachable").
        _ = app.buttons["deleteAllForceButton"].firstMatch.waitForExistence(timeout: 30)
        tap(app, "deleteAllForceButton")
        let warning = app.alerts["Delete anyway?"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        warning.buttons["Delete anyway"].tap()
        XCTAssertTrue(app.staticTexts["All Amika data deleted"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["onboardingTitle"].exists, "first-run must not cover the result")
        // Settings was scrolled down to Delete All, so the tab bar is minimized to the current tab
        // (.tabBarMinimizeBehavior(.onScrollDown)); scroll back up as a user would (lead run 47019368397).
        let home = app.tabBars.buttons["Amika"]
        for _ in 0..<6 where !(home.exists && home.isHittable) { app.swipeDown() }
        home.tap()
        waitForTitle(app, "Meet Amika on your wrist")
    }
}
