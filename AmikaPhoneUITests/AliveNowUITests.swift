// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// Home itself with a pack made like a person's own (`-AmikaUITestLookPack painted`: her body in one picture, gestures in
/// violet; never her picture, D-009): left alone she settles into a gesture, and it reaches the screen. In Low Power she
/// still blinks. Every wait polls, bounded at 600 s (R-97200); the hour is made up (R-024).
final class AliveNowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func home(_ more: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaHour", "14", "-AmikaPetState", "idle", "-amika.fullBody.enabled", "YES",
                               "-AmikaUITestLookPack", "painted"] + more
        app.launch()
        SystemAlert.answer()
        XCTAssertTrue(app.descendants(matching: .any)["amikaFace"].firstMatch.waitForExistence(timeout: 600), "nothing of hers on Home")
        return app
    }

    private static let violet = (120, 0, 200), closedEyes = (255, 255, 0)  // HerLookTestPack's

    /// The share of this colour in her place (`frame`) on the screen now.
    private func share(_ colour: (Int, Int, Int), _ app: XCUIApplication, in frame: CGRect) throws -> Double {
        let pixels = try XCTUnwrap(ArtProofCheck.Pixels(app.screenshot().pngRepresentation), "screenshot did not decode")
        let k = CGFloat(pixels.width) / max(1, app.windows.firstMatch.frame.width)
        var n = 0, all = 0
        for y in stride(from: max(0, Int(frame.minY * k)), to: min(pixels.height, Int(frame.maxY * k)), by: 4) {
            for x in stride(from: max(0, Int(frame.minX * k)), to: min(pixels.width, Int(frame.maxX * k)), by: 4) {
                let c = pixels.colour(x: x, y: y)
                all += 1
                if abs(c[0] - colour.0) < 45, abs(c[1] - colour.1) < 45, abs(c[2] - colour.2) < 45 { n += 1 }
            }
        }
        return Double(n) / Double(max(1, all))
    }

    func testLeftAloneSheMakesAGestureOnHome() throws {
        let app = home()
        let frame = app.descendants(matching: .any)["amikaFace"].firstMatch.frame
        let deadline = Date().addingTimeInterval(600)
        var most = 0.0
        while most < 0.02, Date() < deadline {
            most = max(most, try share(Self.violet, app, in: frame))
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "audit-alive-now-gesture"
        shot.lifetime = .keepAlways
        add(shot)
        print("MEASURE ALIVE-NOW home gesture \(most)")
        XCTAssertGreaterThan(most, 0.02, "she never moved off her resting picture")
    }

    func testInLowPowerSheStillBlinks() throws {
        let app = home(["-AmikaUITestLowPower"])
        let frame = app.descendants(matching: .any)["amikaFace"].firstMatch.frame
        let deadline = Date().addingTimeInterval(600)
        var closed = 0.0
        while closed < 0.002, Date() < deadline { closed = max(closed, try share(Self.closedEyes, app, in: frame)) }
        print("MEASURE ALIVE-NOW low power closed eyes \(closed)")
        XCTAssertGreaterThan(closed, 0.002, "in Low Power she never blinked")
    }
}
