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

    /// docs/briefs/live-3d.md round 3, item 3, something for the person to see: the app records its own 3D look
    /// offscreen (Live3DClip, `-AmikaLive3DClip`), 30 frames a second for 8 s, on a fixed clock: the VRoid sample
    /// (tuned springs) idling for 4 s, then saying a line (the mouth from the system voice's plan, silent). Each frame is
    /// her body beside her face at 2x. The frames go to the app's Documents/live3d-clip; Compile prints them
    /// (compile.yml). Prints LIVE3D-CLIP with the recorder's counts. Device: not measured.
    func testRecordsHerIdlingThenTalkingAsFrames() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-amika.look3D.enabled", "YES",
                               "-AmikaHour", "14", "-AmikaLive3DModel", "twist", "-AmikaLive3DClip"]
        app.launch()
        let clip = app.staticTexts["live3DClip"].firstMatch
        XCTAssertTrue(clip.waitForExistence(timeout: 600), "no clip recorder on Home")
        // Poll until it has finished or failed, bounded at 600 s (lint_test_waits).
        let started = Date()
        var status = clip.label
        while !(status.hasPrefix("done") || status.hasPrefix("failed")) && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
            status = clip.label
        }
        print("LIVE3D-CLIP \(status) (recorded in \(String(format: "%.1f", Date().timeIntervalSince(started))) s on the simulator)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "fullres-live3d-clip-home"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(status.hasPrefix("done"), status)
        let counts = Self.counts(status)
        XCTAssertEqual(counts["written"], 240, "every frame written")
        XCTAssertGreaterThan(counts["talking"] ?? 0, 0, "she never talked in the clip")
        XCTAssertGreaterThan(counts["mouth open"] ?? 0, 0, "her mouth never opened in the clip")
    }

    /// "done 240 frames; talking 98; mouth open 61; written 240" as ["frames": 240, "talking": 98, …].
    static func counts(_ status: String) -> [String: Int] {
        var out: [String: Int] = [:]
        for part in status.replacingOccurrences(of: "done ", with: "").split(separator: ";") {
            let words = part.split(separator: " ")
            if let first = words.first, let n = Int(first) { out[words.dropFirst().joined(separator: " ")] = n }
            else if let last = words.last, let n = Int(last) { out[words.dropLast().joined(separator: " ")] = n }
        }
        return out
    }

    static func frames(_ summary: String) -> Int {
        Int(summary.split(separator: " ").dropFirst().first ?? "") ?? 0
    }
}
