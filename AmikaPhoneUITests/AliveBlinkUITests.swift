// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest
import ImageIO
import CoreGraphics

/// D-27 judge: she blinks on the made-up test pack. `-AmikaAliveBlinkTest` keeps everything still except the eyes (closed
/// 0.6 s of every 1.2 s); screenshots taken over time must differ, and only inside the eye region.
final class AliveBlinkUITests: XCTestCase {
    func testSheBlinksAndOnlyHerEyesMove() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaAliveBlinkTest", "-AmikaUITestLookPack", "bust"]
        launch(app)
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face")
        try AliveBlinkCheck.run(app: app, face: face, name: "phone", test: self)
    }

    /// The check above bites: it fails when something other than her eyes moves (here her head), and when nothing blinks
    /// (nothing imported: the glow has no eyes).
    func testTheBlinkCheckFailsWhenHerHeadMovesOrNothingBlinks() throws {
        for (arguments, said) in [(["-AmikaAliveHeadTest", "-AmikaUITestLookPack", "bust"], "pixels changed outside the eye region"),
                                  (["-AmikaAliveBlinkTest", "-AmikaUITestLookPack", "none"], "no blink seen")] {
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle"] + arguments
            launch(app)
            let face = app.descendants(matching: .any)["amikaFace"].firstMatch
            XCTAssertTrue(face.waitForExistence(timeout: 30), "nothing of hers")
            let options = XCTExpectedFailure.Options()
            options.isStrict = true
            options.issueMatcher = { $0.compactDescription.contains(said) }
            try XCTExpectFailure("the blink check must fail: \(said)", options: options) {
                try AliveBlinkCheck.run(app: app, face: face, name: "bite", test: self, shots: 6)
            }
            app.terminate()
        }
    }

    /// docs/briefs/motion.md: her head moves while her shoulders stay (AliveHeadCheck).
    func testHerHeadMovesOnHerShoulders() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaAliveHeadTest", "-AmikaUITestLookPack", "bust"]
        launch(app)
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face")
        try AliveHeadCheck.run(app: app, face: face, name: "phone", test: self)
    }

    /// One retry on "Failed to get launch progress ... Timed out while requesting launch progress" only: the first
    /// UI test of the suite (this class runs first) timed out launching the app on a cold simulator in CI run
    /// 47190752670; the same launch passed in the next test. XCTest records that as a failure, not an error, so it
    /// is expected here (non-strict, matched on that text only) and the app launched again. Any other launch
    /// failure, or a second one, still fails the test.
    private func launch(_ app: XCUIApplication) {
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        options.issueMatcher = { $0.compactDescription.contains("Failed to get launch progress") }
        var timedOut = false
        XCTExpectFailure("cold simulator: launch progress timed out", options: options) {
            app.launch()
            timedOut = app.state != .runningForeground
        }
        if timedOut {
            print("AUDIT-RETRY [launch] the app was not running after the first launch; launching again")
            app.launch()
        }
        SystemAlert.answer()
    }
}
