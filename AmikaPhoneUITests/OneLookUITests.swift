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
    private static let resting = "Her art is resting while Amika recovers"  // AmikaCore HerLookText.resting

    /// By its pixels, not only by what VoiceOver says: the made-up pack's green head fills her place on `screen`, or
    /// (with nothing imported) nothing of the pack is there.
    @discardableResult
    private func see(_ pack: Bool, _ app: XCUIApplication, _ screen: String) throws -> ArtProofCheck.Seen {
        let seen = try ArtProofCheck.wait(app: app, face: face(app), name: "onelook-screen-\(screen)", test: self, timeout: 600) {
            pack ? $0.showsPack : $0.pixels > 0 && $0.head < 0.01
        }
        print("MEASURE ONE-LOOK screen \(screen) \(seen)")
        XCTAssertEqual(seen.showsPack, pack, "\(screen): \(seen)")
        if !pack { XCTAssertLessThan(seen.head, 0.01, "\(screen): \(seen)") }
        return seen
    }

    func testHomeShowsThePackElseTheGlowAndBringHerLookIn() throws {
        let bring = { (app: XCUIApplication) in app.descendants(matching: .any)["bringHerLookIn"].firstMatch }
        let none = launch("none", ["-AmikaPetState", "idle"])
        XCTAssertEqual(face(none).value as? String, Self.notImported)
        XCTAssertTrue(bring(none).waitForExistence(timeout: 600), "no Bring her look in")
        try see(false, none, "home-none")
        bring(none).tap()
        XCTAssertTrue(none.buttons["Import Her Art"].waitForExistence(timeout: 600), "no Import Her Art")
        XCTAssertTrue(none.buttons["Import Her 3D Model"].exists, "no Import Her 3D Model")
        shoot(none, "home-bring-her-look-in")
        none.terminate()

        let pack = launch("bust", ["-AmikaPetState", "idle"])
        XCTAssertNotEqual(face(pack).value as? String, Self.notImported)
        XCTAssertFalse(bring(pack).exists, "Bring her look in with her look here")
        try see(true, pack, "home-bust")
    }

    /// Safe Mode's Home (release-qa saw the old drawing there, Compile 50945166446) shows one still picture of her pack,
    /// which rests there (SafeMode.heldBack: it may be what crashed), and VoiceOver says that. Nothing imported: the
    /// glow, "not imported yet". Never a drawing.
    func testSafeModesHomeShowsOneStillOfHerPackAndSaysWhy() throws {
        for pack in ["none", "bust"] {
            let app = launch(pack, ["-AmikaPetState", "idle", "-AmikaUITestSafeMode"])
            let banner = app.descendants(matching: .any)["safeModeBanner"].firstMatch
            XCTAssertTrue(banner.waitForExistence(timeout: 600), "not in Safe Mode")
            XCTAssertEqual(face(app).value as? String, pack == "none" ? Self.notImported : Self.resting, "Safe Mode with \(pack)")
            if pack == "bust" {
                XCTAssertFalse(app.descendants(matching: .any)["bringHerLookIn"].firstMatch.exists, "asks for a look they imported")
            }
            let first = try see(pack == "bust", app, "safe-mode-\(pack)")
            if pack == "bust" {
                // She holds still: eyes open, mouth closed, the same picture at every look.
                for look in try ArtProofCheck.watch(app: app, face: face(app), name: "onelook-screen-safe-mode-still", test: self,
                                                    looks: 6, gap: 1) {
                    XCTAssertEqual(look.eyeState, "open", "\(look)")
                    XCTAssertNil(look.mouthState, "\(look)")
                    XCTAssertEqual(look.head, first.head, accuracy: 0.004, "she moved: \(look)")
                }
            }
            app.terminate()
        }
    }

    func testWelcomeShowsThePackElseTheGlow() throws {
        for pack in ["none", "bust"] {
            let app = launch(pack, ["-AmikaResetOnboarding"])
            let missing = (face(app).value as? String) == Self.notImported
            XCTAssertEqual(missing, pack == "none", "Welcome with \(pack)")
            try see(pack == "bust", app, "welcome-\(pack)")
            app.terminate()
        }
    }
}
