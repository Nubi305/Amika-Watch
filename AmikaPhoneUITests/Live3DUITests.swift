// Runs on the macOS CI runner (Compile's probe, ci.yml); not compiled in the Linux container.
import XCTest
import UIKit

/// docs/briefs/live-3d.md step 1, the spike: with a 3D model there, Home loads it (a made-up test VRM, `-AmikaLive3DModel`) through VRMKit into a
/// RealityKit RealityView and frames her full body. Prints LIVE3D-STATUS (the loader's own error, word for word, if it
/// fails), the simulator's frame intervals as LIVE3D-FRAME-TIME (device frame rate and heat: not measured), and keeps
/// a full-resolution screenshot. The hour is fixed (`-AmikaHour 14`, R-024).
final class Live3DUITests: XCTestCase {
    func testATestModelLoadsAndDrawsIn3DOnHome() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaLive3DModel", "humanoid",
                               "-AmikaHour", "14", "-AmikaLive3DProbe"]
        app.launch()
        SystemAlert.answer()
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
    /// offscreen (Live3DClip, `-AmikaLive3DClip`), 30 frames a second for 8 s, on a fixed clock: the script-made test rig
    /// (tuned springs) idling for 4 s, then saying a line (the mouth from the system voice's plan, silent). Each frame is
    /// her body beside her face at 2x. The frames go to the app's Documents/live3d-clip; Compile prints them
    /// (compile.yml). Prints LIVE3D-CLIP with the recorder's counts. Device: not measured.
    func testRecordsHerIdlingThenTalkingAsFrames() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaHour", "14",
                               "-AmikaLive3DModel", "rig", "-AmikaLive3DClip"]
        app.launch()
        SystemAlert.answer()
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
        // Round 4, item 1: her body visibly lives, measured on the pose stream (Live3DMotionMeasure). The numbers are
        // in the status (and Compile's LIVE3D-MOTION line).
        XCTAssertTrue(status.contains("bars met"), status)

        // Round 4, item 3: the recording leaves Home's own 3D look drawing. Home's stage is ready again and shows her:
        // more than 2% of its pixels differ from its own corner's colour. Polled, bounded at 600 s (lint_test_waits).
        let stage = app.descendants(matching: .any)["amikaLive3D"].firstMatch
        XCTAssertTrue(stage.waitForExistence(timeout: 600), "no 3D stage on Home after the recording")
        var stageStatus = (stage.value as? String) ?? ""
        var drawn = 0.0
        let after = Date()
        while Date().timeIntervalSince(after) < 600 {
            stageStatus = (stage.value as? String) ?? ""
            if stageStatus == "ready" {
                drawn = Self.drawnShare(stage.screenshot().image)
                if drawn > 0.02 { break }
            } else if stageStatus.hasPrefix("failed") {
                break
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        let home = XCTAttachment(screenshot: app.screenshot())
        home.name = "fullres-live3d-clip-home-after"
        home.lifetime = .keepAlways
        add(home)
        XCTAssertEqual(stageStatus, "ready", "Home's 3D stage after the recording")
        XCTAssertGreaterThan(drawn, 0.02, "Home's 3D stage drew nothing after the recording (\(drawn) of its pixels)")
    }

    /// The share of an image's pixels that differ from its top-left corner's colour by more than 0.12 in any channel:
    /// near 0 for an empty stage (its background alone), well above for one that draws her.
    static func drawnShare(_ image: UIImage) -> Double {
        guard let cg = image.cgImage else { return 0 }
        let w = cg.width, h = cg.height
        guard w > 0, h > 0 else { return 0 }
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let drew = px.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drew else { return 0 }
        let corner = (Int(px[0]), Int(px[1]), Int(px[2]))
        var differ = 0
        for i in stride(from: 0, to: px.count, by: 4) {
            if abs(Int(px[i]) - corner.0) > 30 || abs(Int(px[i + 1]) - corner.1) > 30 || abs(Int(px[i + 2]) - corner.2) > 30 {
                differ += 1
            }
        }
        return Double(differ) / Double(w * h)
    }

    /// "done 240 frames; talking 98; mouth open 61; written 240; motion …" as ["frames": 240, "talking": 98, …] (parts
    /// with no whole number at either end are skipped).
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
