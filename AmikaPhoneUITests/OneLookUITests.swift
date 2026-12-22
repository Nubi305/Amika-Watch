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

    /// The left edge of Home beside the message field, a 16 pt strip outside the page's padding: only the page's colour.
    /// The floating window's inline layer lies there under a cover (a 30 x 40 dark square until Stability 50974316515).
    /// `lit`: with the keyboard up this edge is beside her, where her light may tint the page, so each row is compared
    /// with the row above it: the band is taller than that square, whose top edge would be a jump of about 50 of 255.
    private func assertCornerIsThePage(_ app: XCUIApplication, bottom: CGFloat, lit: Bool = false, _ screen: String) throws {
        XCTAssertGreaterThan(bottom, 300, "\(screen): no tab bar or keyboard to measure from")  // else it would look at nothing
        for look in 0..<4 {  // the layer draws a frame every now and then
            let pixels = try XCTUnwrap(ArtProofCheck.Pixels(app.screenshot().pngRepresentation), "screenshot did not decode")
            let k = CGFloat(pixels.width) / max(1, app.windows.firstMatch.frame.width)
            let page = pixels.colour(x: Int(3 * k), y: Int(CGFloat(pixels.height) * 0.12))
            var worst = 0, at = CGPoint.zero
            for y in stride(from: bottom - 48, to: bottom - 1, by: 1) {
                for x in stride(from: CGFloat(1), to: 17, by: 1) {
                    let wanted = lit ? pixels.colour(x: Int(x * k), y: Int((y - 1) * k)) : page
                    let off = Self.distance(pixels.colour(x: Int(x * k), y: Int(y * k)), wanted)
                    if off > worst { (worst, at) = (off, CGPoint(x: x, y: y)) }
                }
            }
            print("MEASURE ONE-LOOK corner \(screen) look \(look): page \(page), farthest \(worst) at \(at)")
            XCTAssertLessThanOrEqual(worst, 12, "\(screen): something other than the page at \(at)")
            RunLoop.current.run(until: Date().addingTimeInterval(1))
        }
    }

    private static func distance(_ a: [Int], _ b: [Int]) -> Int { zip(a, b).map { abs($0 - $1) }.max() ?? 0 }

    /// Her light beside her figure: how far the page's colour is from it just outside her frame (it must reach past her),
    /// and how much it jumps across her frame's side (it must not), each the middle value over the rows of her body.
    private func light(_ app: XCUIApplication, _ frame: CGRect) throws -> (reach: Int, jump: Int) {
        let pixels = try XCTUnwrap(ArtProofCheck.Pixels(app.screenshot().pngRepresentation), "screenshot did not decode")
        let k = CGFloat(pixels.width) / max(1, app.windows.firstMatch.frame.width)
        let page = pixels.colour(x: Int(3 * k), y: Int(CGFloat(pixels.height) * 0.12))
        var reach: [Int] = [], jump: [Int] = []
        for y in stride(from: frame.minY + frame.height * 0.3, to: frame.minY + frame.height * 0.7, by: 4) {
            let outside = pixels.colour(x: Int((frame.minX - 3) * k), y: Int(y * k))
            reach.append(Self.distance(outside, page))
            jump.append(Self.distance(outside, pixels.colour(x: Int((frame.minX + 3) * k), y: Int(y * k))))
        }
        return (reach.sorted()[reach.count / 2], jump.sorted()[jump.count / 2])
    }

    /// Home, light and dark, with the made-up whole figure: no stray square at the lower left, keyboard down and up, and
    /// her light has no hard sides. The pictures are kept (onelook-screen-home-body-light and -dark).
    func testHomeHasNoStraySquareAndHerLightHasNoHardSides() throws {
        for name in ["light", "dark"] {
            let app = launch("body", ["-AmikaPetState", "idle", "-AmikaScheme", name])
            let input = app.descendants(matching: .any)["homeInput"].firstMatch
            XCTAssertTrue(input.waitForExistence(timeout: 600), "no message field")
            // Polled: she walks her band now and then, and her frame with her; her light stays where she stands.
            let started = Date()
            var seen = try light(app, face(app).frame)
            while seen.reach < 6 || seen.jump > 5, Date().timeIntervalSince(started) < 60 {
                RunLoop.current.run(until: Date().addingTimeInterval(1))
                seen = try light(app, face(app).frame)
            }
            shoot(app, "home-body-\(name)")
            print("MEASURE ONE-LOOK light \(name): reach \(seen.reach), jump \(seen.jump)")
            XCTAssertGreaterThanOrEqual(seen.reach, 6, "\(name): her light stops at her frame")
            XCTAssertLessThanOrEqual(seen.jump, 5, "\(name): her light has a hard side")
            let page = try XCTUnwrap(ArtProofCheck.Pixels(app.screenshot().pngRepresentation)).colour(x: 9, y: 400)
            XCTAssertEqual(page.reduce(0, +) > 382, name == "light", "\(name): the page is \(page)")
            try assertCornerIsThePage(app, bottom: AuditRules.tabBarFrame(app).minY, "\(name), keyboard down")
            input.tap()
            let keyboard = app.keyboards.firstMatch
            if keyboard.waitForExistence(timeout: 60) {
                AuditRules.settle(app)
                shoot(app, "home-body-\(name)-keyboard")
                try assertCornerIsThePage(app, bottom: keyboard.frame.minY - 12, lit: true, "\(name), keyboard up")
            } else {
                print("MEASURE ONE-LOOK corner \(name), keyboard up: not measured (no software keyboard came)")
            }
            app.terminate()
        }
    }

    /// The same corner at a very large text size, dark, with a pack and with nothing imported.
    func testHomesCornerIsThePageAtALargeTextSize() throws {
        for pack in ["bust", "none"] {
            let app = launch(pack, ["-AmikaPetState", "idle", "-AmikaScheme", "dark",
                                    "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
            _ = face(app)
            AuditRules.settle(app)
            shoot(app, "home-\(pack)-dark-large")
            try assertCornerIsThePage(app, bottom: AuditRules.tabBarFrame(app).minY, "\(pack), dark, large text")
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
