// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Easy setup (docs/briefs/easy-setup.md): the Watch's Home shows one line from the iPhone's setup stage, sent in the
/// application context. No iPhone is paired in CI, so `-AmikaUITestSetupStage finish|mind|ready` stands in for the
/// stage the iPhone sends (AmikaWatch/Views/WatchSetupLineView.swift); the words are AmikaCore SetupWatchLine. One
/// launch per test, each its own context; the line is checked, shown in a screenshot, and audited.
final class WatchSetupLineUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func showLine(_ stage: String) -> (XCUIApplication, XCUIElement) {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestSetupStage", stage]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 90))
        let line = app.staticTexts["watchSetupLine"].firstMatch
        _ = line.waitForExistence(timeout: 30)
        for _ in 0..<6 where !(line.exists && line.isHittable) { XCUIDevice.shared.rotateDigitalCrown(delta: 0.5) }
        XCTAssertTrue(line.exists, "the setup line is on the Watch's Home (\(stage))")
        print("WATCH-SETUP-LINE [\(stage)] '\(line.label)'")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-setup-line-\(stage)"
        shot.lifetime = .keepAlways
        add(shot)
        return (app, line)
    }

    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-WATCH [\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    func testFinishSetupOnYourIPhone() throws {
        let (app, line) = showLine("finish")
        XCTAssertEqual(line.label, "Finish setup on your iPhone")
        try audit(app, "setup-line-finish")
    }

    func testHerMindIsDownloadingOnYourIPhone() throws {
        let (app, line) = showLine("mind")
        XCTAssertEqual(line.label, "Her mind is downloading on your iPhone: 43%")
        XCTAssertFalse(app.descendants(matching: .any)["demoModeRow"].exists, "no Demo Mode row while her mind is on its way")
        try audit(app, "setup-line-mind")
    }

    func testReady() throws {
        let (app, line) = showLine("ready")
        XCTAssertEqual(line.label, "Ready")
        try audit(app, "setup-line-ready")
    }
}
