// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// docs/briefs/one-look.md step 4: the Watch's home twice, with a made-up art pack (`-AmikaUITestLookPack bust`, never her
/// picture, D-009) and with nothing imported (`none`). Every wait polls, bounded at 600 s (R-97200).
final class OneLookUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTheWatchShowsThePackElseTheGlow() throws {
        for pack in ["none", "bust"] {
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaUITestLookPack", pack]
            app.launch()
            let face = app.descendants(matching: .any)["amikaFace"].firstMatch
            XCTAssertTrue(face.waitForExistence(timeout: 600), "nothing of hers on the Watch")
            // AmikaCore HerLookText.notImported
            XCTAssertEqual((face.value as? String) == "Her look is not imported yet", pack == "none", "the Watch with \(pack)")
            // By its pixels too: the made-up pack's green head, or nothing of it.
            let wanted = pack == "bust"
            let seen = try ArtProofCheck.wait(app: app, face: face, name: "onelook-screen-watch-\(pack)", test: self, timeout: 600) {
                wanted ? $0.showsPack : $0.pixels > 0 && $0.head < 0.01
            }
            print("MEASURE ONE-LOOK screen watch-\(pack) \(seen)")
            XCTAssertEqual(seen.showsPack, wanted, "\(seen)")
            if !wanted { XCTAssertLessThan(seen.head, 0.01, "\(seen)") }
            app.terminate()
        }
    }
}
