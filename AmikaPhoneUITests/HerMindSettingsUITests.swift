// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// Settings > Her Mind on an iPhone with no Mac paired and her mind here (-AmikaStartState mindReady, made up): no line
// about turns waiting for a Mac, and every choice of the picker whole (Apple's clipped-text audit), at the default and
// the largest size. Every wait is bounded at 600 s (R-97200).
import XCTest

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
}
