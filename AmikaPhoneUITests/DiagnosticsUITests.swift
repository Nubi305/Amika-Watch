// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// device-truth: Settings > About > Developer > Debug Info shows the crash and hang reports MetricKit kept on this iPhone
/// (AmikaPhone/Services/DeviceDiagnostics.swift). Under UI tests MetricKit is never subscribed; -AmikaUITestDiagnostics
/// shows one made-up crash so the row's words can be read.
final class DiagnosticsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITestBridge", "-AmikaUITestResetCaches", "-amika.developerTools", "YES"] + extra
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func reach(_ app: XCUIApplication, _ target: XCUIElement, swipes: Int = 12) {
        for _ in 0..<swipes where !(target.exists && target.isHittable) { app.swipeUp() }
    }

    private func openDebugInfo(_ app: XCUIApplication) {
        SettingsNav.open(.about, in: app)
        let link = element(app, "debugInfoLink")
        reach(app, link, swipes: 16)
        XCTAssertTrue(link.waitForExistence(timeout: 5), "no Debug Info in Settings")
        link.tap()
        XCTAssertTrue(labelled(app, "Bridge version").waitForExistence(timeout: 10), "Debug Info did not open")
    }

    func testDebugInfoShowsACrashInPlainWords() {
        let app = launch(["-AmikaUITestDiagnostics"])
        openDebugInfo(app)
        let row = element(app, "diagnosticsRow")
        reach(app, row)
        XCTAssertTrue(row.waitForExistence(timeout: 10), "no diagnostics row on Debug Info")
        XCTAssertTrue(row.label.contains("Crash"), "row was '\(row.label)'")
        XCTAssertTrue(row.label.contains("bad memory access"), "row was '\(row.label)'")
        let share = element(app, "shareDiagnosticsButton")
        reach(app, share)
        XCTAssertTrue(share.exists, "no Share Diagnostics with a crash kept")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "debug-diagnostics"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testDebugInfoSaysNoneWhenNothingWasKept() {
        let app = launch()
        openDebugInfo(app)
        let row = element(app, "diagnosticsRow")
        reach(app, row)
        XCTAssertTrue(row.waitForExistence(timeout: 10), "no diagnostics row on Debug Info")
        XCTAssertTrue(row.label.contains("None on this iPhone"), "row was '\(row.label)'")
        XCTAssertFalse(element(app, "shareDiagnosticsButton").exists, "Share Diagnostics with nothing to share")
    }
}
