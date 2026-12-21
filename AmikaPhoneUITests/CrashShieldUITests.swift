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
        app.descendants(matching: .any)["crashCardReview"].firstMatch.tap()
        let text = app.descendants(matching: .any)["crashCardReportText"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 60), "the report must be shown before it is sent")
        XCTAssertTrue(text.label.contains("No messages, names, places"), "the report says what it holds")
        shot(app, "crash-shield-card")
        app.buttons["crashCardNotNow"].tap()
        XCTAssertTrue(summary.waitForNonExistence(timeout: 60), "Not now closes the card")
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
