// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// D-27 judge on the Watch: she blinks on the made-up test pack, and only her eyes move (AliveBlinkCheck).
final class AliveBlinkUITests: XCTestCase {
    func testSheBlinksAndOnlyHerEyesMove() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaAliveBlinkTest", "-AmikaUITestLookPack", "bust"]
        app.launch()
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face")
        try AliveBlinkCheck.run(app: app, face: face, name: "watch", test: self)
    }

    /// docs/briefs/motion.md: her head moves while her shoulders stay (AliveHeadCheck).
    func testHerHeadMovesOnHerShoulders() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaAliveHeadTest", "-AmikaUITestLookPack", "bust"]
        app.launch()
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face")
        try AliveHeadCheck.run(app: app, face: face, name: "watch", test: self)
    }
}
