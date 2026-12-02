// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The design pass on the Watch (docs/DESIGN.md, spec 19.5: 40 mm-class and Ultra). CI runs this on both sizes;
/// screenshot names carry the screen width in points so the two runs can be told apart.
/// One launch, like TalkUITests: relaunching the watchOS simulator app between tests was flaky on CI.
final class DesignUITests: XCTestCase {
    /// Apple's accessibility audit (XCUIApplication.performAccessibilityAudit, watchOS 10+) on each screen.
    /// Every issue is printed with its element so the CI log says what to fix.
    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-WATCH [\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    func testEveryWatchScreen() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let width = Int(app.windows.firstMatch.frame.width)
        func shot(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "watch\(width)-\(name)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        XCTAssertTrue(app.buttons["Talk, double-tap to talk to Amika"].firstMatch.waitForExistence(timeout: 10))
        shot("home-top")
        try audit(app, "home")
        app.swipeUp()
        shot("home-bottom")

        let digest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Digest'")).firstMatch
        XCTAssertTrue(digest.waitForExistence(timeout: 10), "missing Digest button")
        digest.tap()
        shot("digest")
        try audit(app, "digest")
        app.navigationBars.buttons.firstMatch.tap()

        for (label, name) in [("Look, double-tap to let Amika see", "look"), ("Settings", "settings")] {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 10), "missing \(label)")
            button.tap()
            shot(name)
            try audit(app, name)
            app.navigationBars.buttons.firstMatch.tap()
        }

        app.buttons["Talk, double-tap to talk to Amika"].firstMatch.tap()
        XCTAssertTrue(app.buttons["talkButton"].waitForExistence(timeout: 10))
        shot("talk")
        try audit(app, "talk")
    }
}
