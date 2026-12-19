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

    /// docs/briefs/live-3d.md, something for the person to see: 7.5 s of the 3D placeholder on Home, idling, then
    /// saying a short line from 3.5 s (`-AmikaLive3DSay`: the mouth from the system voice's plan, silent), as numbered
    /// frames of her square. Compile prints "clip-" attachments into its log in order (compile.yml); each name holds
    /// the frame's time since the first, so the clip can be timed. The simulator's capture rate sets how many frames
    /// there are (printed as LIVE3D-CLIP); device: not measured.
    func testRecordsHerIdlingThenTalkingAsFrames() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-amika.look3D.enabled", "YES",
                               "-AmikaHour", "14", "-AmikaLive3DSay", "Hi! I'm right here, and I'm listening to you.",
                               "-AmikaLive3DSayAt", "3.5"]
        app.launch()
        let stage = app.descendants(matching: .any)["amikaLive3D"].firstMatch
        XCTAssertTrue(stage.waitForExistence(timeout: 600), "no 3D stage on Home")
        let started = Date()
        var status = (stage.value as? String) ?? ""
        while status == "loading" && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.1)
            status = (stage.value as? String) ?? ""
        }
        XCTAssertEqual(status, "ready", "the 3D stage did not load")
        guard status == "ready" else { return }
        let idleLabel = stage.label
        var labels: [String] = []
        let first = Date()
        var k = 0
        while Date().timeIntervalSince(first) < 7.5 && k < 80 {
            let t = Date().timeIntervalSince(first)
            let shot = XCTAttachment(screenshot: stage.screenshot())
            shot.name = String(format: "clip-live3d-%03d-t%05.2f", k, t)
            shot.lifetime = .keepAlways
            add(shot)
            labels.append(stage.label)
            k += 1
        }
        let talked = labels.contains { $0 != idleLabel }
        print("LIVE3D-CLIP \(k) frames over \(String(format: "%.2f", Date().timeIntervalSince(first))) s on the simulator; talked \(talked)")
        XCTAssertGreaterThanOrEqual(k, 6, "too few frames for a clip")
        XCTAssertTrue(talked, "she never read as talking: the line did not reach the 3D stage")
    }

    static func frames(_ summary: String) -> Int {
        Int(summary.split(separator: " ").dropFirst().first ?? "") ?? 0
    }
}
