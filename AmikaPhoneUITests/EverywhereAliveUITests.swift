// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// everywhere step 5 (docs/briefs/everywhere.md): Home with her full body, idle, on the hosted simulator: she is never
/// frozen (frames keep coming), and while only her breath, sway and blinks move she draws about 20 frames a second,
/// not 60 (AmikaCore AlivePace). Printed as HOME-IDLE-FPS. The hour is fixed (R-024). Real energy (mA, thermal) on an
/// iPhone 17 Pro Max: not measured here.
final class EverywhereAliveUITests: XCTestCase {
    func testHomeIdleIsAliveAtALowerFrameRate() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-amika.fullBody.enabled", "YES", "-AmikaHour", "14",
                               "-AmikaBodyFrameProbe"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["amikaFace"].firstMatch.waitForExistence(timeout: 60), "no body")
        let probe = app.staticTexts["bodyFrameProbe"].firstMatch
        XCTAssertTrue(probe.waitForExistence(timeout: 60), "no frame probe")
        // Poll until 10 s of frames are in, bounded at 600 s (lint_test_waits); then read the last 5 s three times.
        let started = Date()
        while AliveBodyUITests.frames(probe.label) < 200 && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
        }
        var rates: [Double] = []
        for _ in 0..<3 {
            Thread.sleep(forTimeInterval: 5)
            rates.append(AliveBodyUITests.number(after: "fps", in: probe.label) ?? 0)
        }
        print("HOME-IDLE-FPS simulator \(rates.map { String(format: "%.1f", $0) }.joined(separator: " ")) (was 60 before step 5; device: not measured)")
        // never frozen
        XCTAssertTrue(rates.allSatisfy { $0 > 5 }, "her body froze: \(rates)")
        // fewer frames while still (an idle fidget may lift one window toward 60)
        XCTAssertLessThan(rates.min() ?? 60, 40, "idle stayed at the full rate: \(rates)")
    }
}
