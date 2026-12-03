// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest
import ImageIO
import CoreGraphics

/// D-27 judge: she blinks on the drawn fallback. `-AmikaAliveBlinkTest` keeps everything still except the eyes (closed
/// 0.6 s of every 1.2 s); screenshots taken over time must differ, and only inside the eye region.
final class AliveBlinkUITests: XCTestCase {
    func testSheBlinksAndOnlyHerEyesMove() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaAliveBlinkTest"]
        app.launch()
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face")
        try AliveBlinkCheck.run(app: app, face: face, name: "phone", test: self)
    }

    /// docs/briefs/motion.md: her head moves while her shoulders stay (AliveHeadCheck).
    func testHerHeadMovesOnHerShoulders() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaAliveHeadTest"]
        app.launch()
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face")
        try AliveHeadCheck.run(app: app, face: face, name: "phone", test: self)
    }
}
