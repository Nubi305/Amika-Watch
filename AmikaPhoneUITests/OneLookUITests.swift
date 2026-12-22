// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// docs/briefs/one-look.md step 4: the iPhone's own screens twice, with a made-up art pack (`-AmikaUITestLookPack bust`,
/// a green block head, never her picture, D-009) and with nothing imported (`none`). The surfaces of other processes are
/// drawn in AmikaPhoneTests/OneLookSurfacesTests. Every wait polls, bounded at 600 s (R-97200); the hour is made up (R-024).
final class OneLookUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ pack: String, _ more: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaHour", "14", "-AmikaUITestLookPack", pack] + more
        app.launch()
        SystemAlert.answer()
        return app
    }

    private func face(_ app: XCUIApplication) -> XCUIElement {
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 600), "nothing of hers on this screen")
        return face
    }

    private func shoot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "onelook-screen-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private static let notImported = "Her look is not imported yet"  // AmikaCore HerLookText.notImported

    func testHomeShowsThePackElseTheGlowAndBringHerLookIn() {
        let bring = { (app: XCUIApplication) in app.descendants(matching: .any)["bringHerLookIn"].firstMatch }
        let none = launch("none", ["-AmikaPetState", "idle"])
        XCTAssertEqual(face(none).value as? String, Self.notImported)
        XCTAssertTrue(bring(none).waitForExistence(timeout: 600), "no Bring her look in")
        shoot(none, "home-none")
        bring(none).tap()
        XCTAssertTrue(none.buttons["Import Her Art"].waitForExistence(timeout: 600), "no Import Her Art")
        XCTAssertTrue(none.buttons["Import Her 3D Model"].exists, "no Import Her 3D Model")
        shoot(none, "home-bring-her-look-in")
        none.terminate()

        let pack = launch("bust", ["-AmikaPetState", "idle"])
        XCTAssertNotEqual(face(pack).value as? String, Self.notImported)
        XCTAssertFalse(bring(pack).exists, "Bring her look in with her look here")
        shoot(pack, "home-bust")
    }

    /// Safe Mode's Home (release-qa saw the old drawing there, Compile 50945166446) shows the same look as Home.
    func testSafeModesHomeShowsThePackElseTheGlow() {
        for pack in ["none", "bust"] {
            let app = launch(pack, ["-AmikaPetState", "idle", "-AmikaUITestSafeMode"])
            let banner = app.descendants(matching: .any)["safeModeBanner"].firstMatch
            XCTAssertTrue(banner.waitForExistence(timeout: 600), "not in Safe Mode")
            let missing = (face(app).value as? String) == Self.notImported
            XCTAssertEqual(missing, pack == "none", "Safe Mode's Home with \(pack)")
            shoot(app, "safe-mode-\(pack)")
            app.terminate()
        }
    }

    func testWelcomeShowsThePackElseTheGlow() {
        for pack in ["none", "bust"] {
            let app = launch(pack, ["-AmikaResetOnboarding"])
            let missing = (face(app).value as? String) == Self.notImported
            XCTAssertEqual(missing, pack == "none", "Welcome with \(pack)")
            shoot(app, "welcome-\(pack)")
            app.terminate()
        }
    }
}
