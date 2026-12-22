// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// docs/briefs/one-look.md step 4: the Watch's home twice, with a made-up art pack (`-AmikaUITestLookPack bust`, never her
/// picture, D-009) and with nothing imported (`none`). Every wait polls, bounded at 600 s (R-97200).
final class OneLookUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTheWatchShowsThePackElseTheGlow() {
        for pack in ["none", "bust"] {
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaUITestLookPack", pack]
            app.launch()
            let face = app.descendants(matching: .any)["amikaFace"].firstMatch
            XCTAssertTrue(face.waitForExistence(timeout: 600), "nothing of hers on the Watch")
            // AmikaCore HerLookText.notImported
            XCTAssertEqual((face.value as? String) == "Her look is not imported yet", pack == "none", "the Watch with \(pack)")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "onelook-screen-watch-\(pack)"
            shot.lifetime = .keepAlways
            add(shot)
            app.terminate()
        }
    }
}
