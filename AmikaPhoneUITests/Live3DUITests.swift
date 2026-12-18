// Runs on the macOS CI runner (Compile's probe, ci.yml); not compiled in the Linux container.
import XCTest

/// docs/briefs/live-3d.md step 1, the spike: with the 3D look on, Home loads the placeholder VRM through VRMKit into a
/// RealityKit RealityView and frames her full body. Prints LIVE3D-STATUS (the loader's own error, word for word, if it
/// fails), the simulator's frame intervals as LIVE3D-FRAME-TIME (device frame rate and heat: not measured), and keeps
/// a full-resolution screenshot. The hour is fixed (`-AmikaHour 14`, R-024).
final class Live3DUITests: XCTestCase {
    func testHerPlaceholderLoadsAndDrawsIn3DOnHome() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-amika.look3D.enabled", "YES",
                               "-AmikaHour", "14", "-AmikaLive3DProbe"]
        app.launch()
        let stage = app.descendants(matching: .any)["amikaLive3D"].firstMatch
        XCTAssertTrue(stage.waitForExistence(timeout: 600), "no 3D stage on Home")
        // Poll until the stage has loaded or failed, bounded at 600 s (lint_test_waits).
        let started = Date()
        var status = (stage.value as? String) ?? ""
        while status == "loading" && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
            status = (stage.value as? String) ?? ""
        }
        print("LIVE3D-STATUS \(status)")
        let probe = app.staticTexts["live3DFrameProbe"].firstMatch
        if status == "ready", probe.waitForExistence(timeout: 600) {
            // 300 frames: 5 s at 60 fps.
            var summary = probe.label
            while Self.frames(summary) < 300 && Date().timeIntervalSince(started) < 600 {
                Thread.sleep(forTimeInterval: 0.5)
                summary = probe.label
            }
            print("LIVE3D-FRAME-TIME simulator \(summary) (device: not measured)")
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "fullres-live3d-home"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertEqual(status, "ready", "the 3D stage did not load")
    }

    static func frames(_ summary: String) -> Int {
        Int(summary.split(separator: " ").dropFirst().first ?? "") ?? 0
    }
}
