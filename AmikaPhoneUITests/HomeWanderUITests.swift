// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// She wanders Home (docs/briefs/alive-phone.md, step 1; D-27810): her frames change soon after the app opens, she
/// walks out along her band and comes back home, and Reduce Motion, Low Power and a hot phone cut the walk. Art is the
/// placeholder glow or the app's made-up stand-in pack (`-AmikaUITestFullBodyPack`), never her private pack (D-009). The
/// hour is fixed (R-024). `-AmikaWander` lets her wander under `-AmikaUITest` (other tests keep her at rest).
final class HomeWanderUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = [], pack: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaWander", "-AmikaPetState", "idle", "-amika.fullBody.enabled", "YES",
                               "-AmikaHour", "14"] + (pack ? ["-AmikaUITestFullBodyPack"] : []) + extra
        app.launch()
        return app
    }

    private func probe(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["homeWanderProbe"].firstMatch
    }

    /// The probe's text: "<phase> <x>".
    private func reading(_ probe: XCUIElement) -> (phase: String, x: Double) {
        let parts = probe.label.split(separator: " ")
        return (parts.first.map(String.init) ?? "", parts.count > 1 ? Double(parts[1]) ?? 0 : 0)
    }

    func testHerFramesChangeWithinTenSecondsOfOpening() throws {
        let app = launch()
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 60), "no figure on Home")
        let opened = Date()
        let first = face.screenshot().pngRepresentation
        // Poll until a picture of her differs, bounded at 600 s; the brief's bar is 10 s from opening.
        var changedAt: Date?
        while changedAt == nil && Date().timeIntervalSince(opened) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
            if face.screenshot().pngRepresentation != first { changedAt = Date() }
        }
        let after = changedAt.map { $0.timeIntervalSince(opened) } ?? .infinity
        print("HOME-WANDER frames changed after \(String(format: "%.1f", after)) s")
        XCTAssertLessThanOrEqual(after, 10, "her picture did not change within 10 s of Home appearing")
    }

    func testSheWalksOutAndComesBackHome() throws {
        for pack in [false, true] {
            let app = launch(pack: pack)
            let face = app.descendants(matching: .any)["amikaFace"].firstMatch
            let probe = probe(app)
            XCTAssertTrue(face.waitForExistence(timeout: 60), "no figure on Home")
            XCTAssertTrue(probe.waitForExistence(timeout: 60), "no wander probe")
            // Home is where she stands idle at 0. She may already be walking when Home appears (her first walk starts
            // 3 to 6 s after she does; Compile 50729899916 read 156.8 mid-walk for a home of 201): read home only
            // while the probe says so, polled, bounded at 600 s.
            var homeAt: CGFloat?
            let begun = Date()
            while homeAt == nil && Date().timeIntervalSince(begun) < 600 {
                let r = reading(probe)
                if r.phase == "idle" && r.x == 0 { homeAt = face.frame.midX } else { Thread.sleep(forTimeInterval: 0.25) }
            }
            let home = try XCTUnwrap(homeAt, "she was never idle at home (pack \(pack))")
            // Out: poll until she is well along her band, bounded at 600 s.
            let started = Date()
            var far = 0.0
            var farMidX = home
            while far < 0.5 && Date().timeIntervalSince(started) < 600 {
                Thread.sleep(forTimeInterval: 0.25)
                let r = reading(probe)
                if abs(r.x) > far { far = abs(r.x); farMidX = face.frame.midX }
            }
            print("HOME-WANDER pack=\(pack) out to \(far) after \(String(format: "%.1f", Date().timeIntervalSince(started))) s, midX \(home) -> \(farMidX)")
            XCTAssertGreaterThanOrEqual(far, 0.5, "she did not walk out (pack \(pack))")
            XCTAssertGreaterThan(abs(farMidX - home), 20, "her figure did not move on screen (pack \(pack))")
            // Back: poll until she is home and idle again, bounded at 600 s.
            let turned = Date()
            var r = reading(probe)
            while !(r.phase == "idle" && r.x == 0) && Date().timeIntervalSince(turned) < 600 {
                Thread.sleep(forTimeInterval: 0.25)
                r = reading(probe)
            }
            XCTAssertEqual(r.phase, "idle", "she did not come back (pack \(pack))")
            XCTAssertEqual(face.frame.midX, home, accuracy: 1, "she is not home again (pack \(pack))")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "home-wander-back-pack-\(pack)"
            shot.lifetime = .keepAlways
            add(shot)
            app.terminate()
        }
    }

    func testReduceMotionLowPowerAndHeatCutTheWalk() throws {
        for seam in ["-AmikaUITestReduceMotion", "-AmikaUITestLowPower", "-AmikaUITestHot"] {
            let app = launch([seam])
            let face = app.descendants(matching: .any)["amikaFace"].firstMatch
            let probe = probe(app)
            XCTAssertTrue(face.waitForExistence(timeout: 60), "no figure on Home")
            XCTAssertTrue(probe.waitForExistence(timeout: 60), "no wander probe")
            let home = face.frame.midX
            // A check that something does NOT happen: the first walk would start within 6 s (HomeWander.firstWalk),
            // so 12 s of watching covers it twice over.
            let started = Date()
            while Date().timeIntervalSince(started) < 12 { // wait-lint: timing (watching that no walk starts)
                let r = reading(probe)
                XCTAssertEqual(r.phase, "idle", "\(seam): she walked")
                XCTAssertEqual(r.x, 0, "\(seam): she left home")
                Thread.sleep(forTimeInterval: 0.5)
            }
            XCTAssertEqual(face.frame.midX, home, accuracy: 1, "\(seam): her figure moved")
            app.terminate()
        }
    }
}
