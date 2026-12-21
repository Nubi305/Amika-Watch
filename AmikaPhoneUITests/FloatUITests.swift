// Runs on the macOS CI runner; not compiled in the Linux container.
import XCTest

/// docs/briefs/float.md step 2: Home offers to let her float, once; "Let her out" turns on the switch in Settings >
/// Appearance, her window's frames start (the inline layer the system floats from when they leave), and turning the
/// switch off stops them. Whether the simulator then floats the window over the Home Screen is the system's (not
/// asserted; a screenshot is kept). The hour is fixed (R-024); waits poll, bounded at 600 s (R-97200).
/// The switch and the offer start cleared by `-AmikaUITestFloatReset`, never by `-amika.float.enabled NO` launch
/// arguments: a value given as a launch argument outranks what the app writes, so a tap could never turn it on
/// (Compile 50744074219: "float off frames 0" after Let her out).
final class FloatUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaHour", "14", "-AmikaFloatProbe",
                               "-AmikaUITestFloatOffer", "-AmikaUITestFloatReset"] + extra
        app.launch()
        return app
    }

    /// Polls the probe until `done` holds for its text, bounded at 600 s.
    private func probe(_ app: XCUIApplication, until done: (String) -> Bool) -> String {
        let line = app.staticTexts["floatProbe"].firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 120), "no float probe")
        let started = Date()
        var text = line.label
        while !done(text) && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.5)
            text = line.label
        }
        return text
    }

    private static func frames(_ text: String) -> Int {
        let parts = text.split(separator: " ")
        guard let i = parts.firstIndex(of: "frames"), i + 1 < parts.count else { return 0 }
        return Int(parts[i + 1]) ?? 0
    }

    func testTheOfferLetsHerOutAndTheSwitchTakesHerBackIn() {
        let app = launch()
        let offer = app.descendants(matching: .any)["floatOffer"].firstMatch
        XCTAssertTrue(Reach.element(offer, in: app), "Home offers to let her float")
        XCTAssertTrue(probe(app) { $0.hasPrefix("float off") }.hasPrefix("float off"), "off until they say")
        let yes = app.buttons["floatOfferYes"].firstMatch
        XCTAssertTrue(Reach.element(yes, in: app), "no Let her out")
        yes.tap()
        // Her frames start once the switch is on.
        let on = probe(app) { $0.hasPrefix("float on") && Self.frames($0) >= 3 }
        XCTAssertTrue(on.hasPrefix("float on"), "the offer turns the switch on: \(on)")
        XCTAssertGreaterThanOrEqual(Self.frames(on), 3, "her window's frames are drawn: \(on)")
        XCTAssertFalse(offer.exists, "the offer is shown once")

        // Settings > Appearance shows the switch on; off, her frames stop.
        SettingsNav.open(.appearance, in: app)
        let toggle = app.switches["floatSwitch"].firstMatch
        XCTAssertTrue(Reach.element(toggle, in: app), "no float switch in Appearance")
        XCTAssertEqual(toggle.value as? String, "1")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "float-switch-on"
        shot.lifetime = .keepAlways
        add(shot)
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        // The probe line is on Home (Compile 50795402166: read from Settings, it was not there).
        Tabs.open("Amika", in: app)
        let off = probe(app) { $0.hasPrefix("float off") }
        XCTAssertTrue(off.hasPrefix("float off"), "the switch turns her back in: \(off)")
    }

    func testNotNowLeavesTheSwitchOffAndTheOfferGone() {
        let app = launch()
        let no = app.buttons["floatOfferNo"].firstMatch
        XCTAssertTrue(Reach.element(no, in: app), "no Not now")
        no.tap()
        XCTAssertFalse(app.descendants(matching: .any)["floatOffer"].firstMatch.exists)
        XCTAssertTrue(probe(app) { _ in true }.hasPrefix("float off"))
    }

    func testComeWithMeLetsHerOut() {
        let app = launch(["-amika.float.offered", "YES"])
        let field = app.descendants(matching: .any)["homeInput"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 120), "no composer on Home")
        field.tap()
        field.typeText("Amika, come with me")
        let send = app.buttons["homeSend"].firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: 30), "no Send")
        send.tap()
        let on = probe(app) { $0.hasPrefix("float on") && Self.frames($0) >= 1 }
        XCTAssertTrue(on.hasPrefix("float on"), "come with me turns the switch on: \(on)")
        // Leaving the app: the system may float her window (simulator permitting); kept for the eye, not asserted.
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        _ = springboard.wait(for: .runningForeground, timeout: 30)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "float-after-leaving"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
