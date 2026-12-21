// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// One launch only: relaunching the watchOS simulator app was flaky on CI (see TalkUITests).
import XCTest

/// Resilience on the Watch (docs/SPEC_STATUS.md 2.9), seeded by launch arguments (WatchResilience.seedForUITest): the
/// crash question, then the reachability banner in the spec's words for an iPhone that is far away (the Watch online
/// by its own cellular). What a real Watch reports is a device check (not measured here).
final class ResilienceUITests: XCTestCase {
    func testCrashPromptThenIPhoneFarBanner() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestCrashed", "-AmikaUITestIPhoneFar"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        // crash-shield step 7: the question names where the report goes (the iPhone).
        let dismiss = app.buttons["Not now"].firstMatch
        XCTAssertTrue(dismiss.waitForExistence(timeout: 60), "no crash question")
        XCTAssertTrue(app.staticTexts["Amika closed unexpectedly. Send a report?"].exists)
        XCTAssertTrue(app.buttons["Send to iPhone"].exists)
        let prompt = XCTAttachment(screenshot: app.screenshot())
        prompt.name = "watch-resilience-crash-prompt"
        prompt.lifetime = .keepAlways
        add(prompt)
        dismiss.tap()
        let banner = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "iPhone far - Amika offline")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 10), "spec 17.5: iPhone far - Amika offline")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-resilience-iphone-far"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
