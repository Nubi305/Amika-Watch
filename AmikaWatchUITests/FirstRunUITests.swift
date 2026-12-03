// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The Watch's first run and Demo Mode (spec 16.2, 16.15; docs/briefs/onboarding.md). One launch, like the other
/// Watch UI tests. `-AmikaResetOnboarding` is the fresh install; `-AmikaUITest` answers the two prompts without the
/// system alerts and keeps the voice silent; `-AmikaDemoMode` puts the Watch in Demo Mode (no iPhone in CI).
final class FirstRunUITests: XCTestCase {
    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-WATCH [\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    private func tap(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id].firstMatch
        _ = button.waitForExistence(timeout: 15)
        // The Digital Crown first: on Home the Demo Mode row is now under her face (her whole face is on the first
        // screen), and a swipe from mid-screen starts on her hold area, which took the touch before hold-to-talk became
        // a simultaneous gesture (CI run 47008121945). The crown never touches her. Swipes stay as the fallback.
        for _ in 0..<6 where !(button.exists && button.isHittable) { XCUIDevice.shared.rotateDigitalCrown(delta: 0.5) }
        for _ in 0..<4 where !(button.exists && button.isHittable) { app.swipeUp() }
        XCTAssertTrue(button.exists && button.isHittable, "\(id) is not reachable", file: file, line: line)
        button.tap()
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func testFirstRunThenDemoMode() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaResetOnboarding", "-AmikaDemoMode"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 90))
        func shot(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "watch-firstrun-\(name)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        XCTAssertTrue(labelled(app, "Hi, I'm Amika.").waitForExistence(timeout: 30), "the welcome")
        XCTAssertTrue(app.staticTexts["Meet Amika on your wrist"].exists)
        shot("welcome")
        try audit(app, "firstrun-welcome")
        tap(app, "firstRunHear")
        tap(app, "firstRunNext")

        XCTAssertTrue(labelled(app, "Amika is an AI companion, not a medical professional.").waitForExistence(timeout: 10))
        shot("disclaimer")
        try audit(app, "firstrun-disclaimer")
        tap(app, "firstRunAgree")

        XCTAssertTrue(app.staticTexts["So Amika can tap you every hour"].waitForExistence(timeout: 10))
        shot("notifications")
        try audit(app, "firstrun-notifications")
        tap(app, "firstRunAllow")

        XCTAssertTrue(app.staticTexts["So she can hear you"].waitForExistence(timeout: 10))
        let recording = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'processed and deleted, never stored'")).firstMatch
        XCTAssertTrue(recording.exists, "spec 20.3")
        shot("microphone")
        try audit(app, "firstrun-microphone")
        tap(app, "firstRunNotNow")

        // Home, with the way into Demo Mode.
        XCTAssertTrue(app.buttons["Talk, double-tap to talk to Amika"].firstMatch.waitForExistence(timeout: 15), "first run must end on Home")
        tap(app, "demoModeRow")
        XCTAssertTrue(app.buttons["demoHear"].waitForExistence(timeout: 10))
        shot("demo")
        try audit(app, "demo")
        tap(app, "demoHear")
        // Her line is a new List row under the button. A watchOS List builds rows lazily, so a row below the screen's
        // edge may not be in the accessibility tree until it is scrolled to: look first, then turn the Crown.
        let line = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'This is Demo Mode'")).firstMatch
        var heard = line.waitForExistence(timeout: 5)
        for _ in 0..<6 where !heard {
            XCUIDevice.shared.rotateDigitalCrown(delta: 0.5)
            heard = line.waitForExistence(timeout: 2)
        }
        if !heard { shot("demo-no-line") }
        XCTAssertTrue(heard, "her canned line")
        let sarah = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Sarah Lee'")).firstMatch
        for _ in 0..<6 where !sarah.exists { XCUIDevice.shared.rotateDigitalCrown(delta: 0.5) }
        for _ in 0..<8 where !sarah.exists { app.swipeUp() }
        XCTAssertTrue(sarah.exists, "the mock digest")
        shot("demo-digest")
    }
}
