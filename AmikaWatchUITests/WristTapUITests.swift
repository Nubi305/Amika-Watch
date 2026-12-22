// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// watch-alive step 2 (review-64): her line on the Watch's long look, drawn as her face and her words. A follow-up
/// shows its own words; the check-in after a flagged turn shows only its fixed line, though the body says otherwise
/// (R-2200). The notification itself cannot be posted from a UI test: `-AmikaUITestWristTap` shows the same view.
final class WristTapUITests: XCTestCase {
    private static let checkInLine = "Thinking of you. I'm here whenever you want to talk."

    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestWristTap"] + extra
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 600))
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-WATCH [\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    func testHerLineWithHerFace() throws {
        let app = launch(["-AmikaUITestWristTapKind", "follow_up"])
        let line = app.staticTexts["wristTapLine"]
        XCTAssertTrue(line.waitForExistence(timeout: 600), "her line is not on the long look")
        XCTAssertEqual(line.label, "How did the interview go?")
        XCTAssertTrue(app.descendants(matching: .any)["amikaFace"].firstMatch.waitForExistence(timeout: 600),
                      "her face is not on the long look")
        screenshot(app, "wrist-tap")
        try audit(app, "wrist-tap")
    }

    func testTheCheckInShowsOnlyItsFixedLine() throws {
        let app = launch(["-AmikaUITestWristTapKind", "check_in"])
        let line = app.staticTexts["wristTapLine"]
        XCTAssertTrue(line.waitForExistence(timeout: 600), "the check-in is not on the long look")
        XCTAssertEqual(line.label, Self.checkInLine, "the check-in showed words other than its fixed line")
        screenshot(app, "wrist-tap-check-in")
        try audit(app, "wrist-tap-check-in")
    }
}
