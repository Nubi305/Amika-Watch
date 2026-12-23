// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// crash-shield (docs/briefs/crash-shield.md): the states a crash leaves are seeded into a fresh folder before launch
// (Shared/AppCrashShield.swift: -AmikaUITestShieldCrashed, -AmikaUITestSafeMode), so the real launch path finds them:
// the card at the next launch, and Safe Mode after two early bad endings, with crisis help still working (R-022).
import XCTest

final class CrashShieldUITests: XCTestCase {
    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + arguments
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The card after a bad ending: one line of what happened, the whole report on request (with no personal
    /// content), Send report and Not now; Not now closes it and the report stays in Crashes and Hangs.
    func testTheCardShowsTheReportBeforeAnythingIsSent() {
        let app = launch(["-AmikaUITestShieldCrashed"])
        let summary = app.descendants(matching: .any)["crashCardSummary"].firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 60), "no crash card after a run that died in front")
        XCTAssertTrue(app.buttons["crashCardSend"].exists || app.descendants(matching: .any)["crashCardSend"].exists)
        app.buttons["crashCardReview"].firstMatch.tap()
        let text = app.descendants(matching: .any)["crashCardReportText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 60), "the report must be shown before it is sent")
        XCTAssertTrue(text.label.contains("No messages, names, places"), "the report says what it holds")
        shot(app, "crash-shield-card")
        app.buttons["crashCardNotNow"].tap()
        XCTAssertTrue(summary.waitForNonExistence(timeout: 60), "Not now closes the card")
    }

    /// KSCrash (local-only, Shared/NativeCrashCatcher.swift): the app crashes on purpose (`-AmikaUITestForceCrash`,
    /// DEBUG builds only: an index past the end, a Swift runtime failure), then launches again on the same folder. The
    /// card's report says the cause in plain words and carries the crashed thread's stack, with no personal content.
    func testAForcedCrashShowsItsCauseAtTheNextLaunch() {
        let folder = "native-\(UUID().uuidString)"
        let crashing = XCUIApplication()
        crashing.launchArguments = ["-AmikaUITest", "-AmikaUITestShieldFolder", folder, "-AmikaUITestForceCrash"]
        crashing.launch()
        XCTAssertTrue(crashing.wait(for: .notRunning, timeout: 300), "the crash made on purpose did not end the app")
        let app = launch(["-AmikaUITestShieldFolder", folder])
        let summary = app.descendants(matching: .any)["crashCardSummary"].firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 60), "no crash card after the crash made on purpose")
        app.buttons["crashCardReview"].firstMatch.tap()
        let text = app.descendants(matching: .any)["crashCardReportText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 60), "the report must be shown before it is sent")
        // KSCrash's cause is read just after launch, off the main thread: polled for, not slept for (R-97200).
        let cause = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "(swift_runtime)"), object: text)
        let found = XCTWaiter().wait(for: [cause], timeout: 120) == .completed
        // Each line prefixed TEST: the probe's log keeps only such lines (ci.yml's grep), so the report is on record.
        for line in text.label.split(separator: "\n") { print("TEST NATIVE-CRASH-REPORT " + line) }
        XCTAssertTrue(found, "the report must say the cause KSCrash recorded")
        XCTAssertTrue(text.label.contains("Cause: a failed safety check in the code"), "the cause in plain words")
        XCTAssertTrue(text.label.contains("Stack (crashed thread, innermost first):"), "the crashed thread's stack")
        shot(app, "crash-shield-native-cause")
        // Fold the report again: a Form is lazy, and with the stack open the Not now row is off-screen and not in the
        // hierarchy at all (CI run 50866924079).
        app.buttons["crashCardReview"].firstMatch.tap()
        XCTAssertTrue(text.waitForNonExistence(timeout: 60), "See the report folds it again")
        let notNow = app.buttons["crashCardNotNow"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 60), "Not now is on the card")
        notNow.tap()
        XCTAssertTrue(summary.waitForNonExistence(timeout: 60), "Not now closes the card")
    }

    /// The freeze probe (AmikaPhone/Services/PhoneFreezeProbe.swift): the main thread is stopped for 3 s on purpose
    /// (`-AmikaUITestForceFreeze`, DEBUG builds only). Crashes and Hangs then has a report the person can send, which
    /// says how long and names the function that did it.
    func testAForcedFreezeIsNamedInAReport() {
        let app = launch(["-AmikaUITestForceFreeze"])
        SettingsNav.open(.about, in: app)
        let link = app.descendants(matching: .any).matching(identifier: "crashReportsLink").firstMatch
        for _ in 0..<16 where !(link.exists && link.isHittable) { app.swipeUp() }
        XCTAssertTrue(link.waitForExistence(timeout: 60), "no Crashes and Hangs in Settings > About")
        link.tap()
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'shieldReport-'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 120), "no report of a main thread stopped for 3 s")
        row.tap()
        let text = app.descendants(matching: .any)["shieldReportText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 60), "the report is not shown")
        for line in text.label.split(separator: "\n") { print("TEST FREEZE-REPORT " + line) }
        XCTAssertTrue(text.label.contains("freezeOnPurpose"), "the report must name what the main thread was doing")
        // Main turned in a run loop mode of its own for 3 s before that: it answered all the while, so it is no stop.
        XCTAssertFalse(text.label.contains("turnOnPurpose"), "a run loop in a mode of its own was read as a stop")
        // Nor counted without a name: it began 6 s after the launch's own time, the real stop 10 s after.
        let long = text.label.split(separator: "\n").filter { line in
            guard line.hasPrefix("Stopped "), !line.contains("the launch itself") else { return false }
            let words = line.split(separator: " ")
            guard words.count > 3, let seconds = Double(words[1]), let start = Double(words[3]) else { return false }
            return seconds >= 2.4 && seconds < 3.6 && start >= 5.5 && start < 9.5
        }
        XCTAssertTrue(long.isEmpty, "the loop's 3 s were counted as a stop: \(long)")
        // Its end was seen too, about 3 s after its start: the run loop's observers work (without them, one endless pass).
        let whole = text.label.split(separator: "\n").contains { line in
            guard line.hasPrefix("Stopped "), !line.contains("(") else { return false }
            guard let seconds = Double(line.split(separator: " ")[1]) else { return false }
            return seconds >= 3 && seconds < 8
        }
        XCTAssertTrue(whole, "no stop of about 3 s that ended")
        XCTAssertTrue(text.label.contains("Main thread stops of 0.25 s or more:"), "the report must count the stops")
        XCTAssertTrue(app.descendants(matching: .any)["shieldReportSend"].exists, "the report can be sent by a tap")
        shot(app, "crash-shield-freeze-report")
    }

    /// Safe Mode: the banner says what happened; the crisis card still shows in Chat; Try everything again leaves it.
    func testSafeModeKeepsCrisisHelpAndTryEverythingAgainLeavesIt() {
        let app = launch(["-AmikaUITestSafeMode", "-AmikaSeedCrisis", "-AmikaStartState", "plain"])
        let notNow = app.buttons["crashCardNotNow"]
        if notNow.waitForExistence(timeout: 60) { notNow.tap() }  // its card comes first: Safe Mode follows a bad ending
        let banner = app.descendants(matching: .any)["safeModeBanner"].firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 60), "no Safe Mode banner after two early bad endings")
        shot(app, "crash-shield-safe-mode-home")
        app.tabBars.buttons["Chat"].tap()
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 60), "the crisis card must work in Safe Mode (R-022)")
        shot(app, "crash-shield-safe-mode-crisis")
        app.buttons["safeModeTryAgain"].firstMatch.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: 60), "Try everything again leaves Safe Mode")
    }
}
