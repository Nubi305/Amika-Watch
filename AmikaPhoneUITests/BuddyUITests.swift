// Runs on the macOS CI runner (Compile's probe, ci.yml); not compiled in the Linux container.
// A second look (docs/briefs/buddies.md): Settings > Appearance > Her look, the buddies' tiles as VoiceOver reads
// them, a buddy chosen there showing on Home, Idle animation (Full, Gentle, Still) and the app's CPU with each on the
// simulator, and a buddy beside the crisis card: caring or neutral, never playful.
// The hour is fixed (-AmikaHour, R-024); every wait polls and ends when its thing appears, bounded at 600 s (R-97200).
import XCTest

final class BuddyUITests: XCTestCase {
    /// AmikaCore BuddyCatalog.all: id, name and what VoiceOver says.
    static let buddies: [(id: String, spoken: String)] = [
        ("cloud", "Puff, a round mint buddy with a little white cloud on its head"),
        ("seal", "Mochi, a pale blue seal with a heart-shaped nose"),
        ("chick", "Pip, a yellow chick with a pink bow"),
        ("axolotl", "Lulu, a pink axolotl with frilly coral gills"),
        ("fox", "Maple, a fluffy brown fox with a big bushy tail"),
        ("jelly", "Bloop, a lilac jellyfish with pastel tentacles"),
        ("dragon", "Ember, a teal baby dragon with tiny wings"),
        ("snow", "Flurry, a snowy white buddy in a warm red scarf"),
        ("turtle", "Shelly, a mint turtle with a patterned shell"),
        ("starbun", "Twinkle, a coral bunny-cat holding a star, with a star on its forehead"),
        ("moon", "Luna, a lilac bear with a crescent moon on its head"),
    ]

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaPetState", "idle", "-AmikaHour", "14", "-AmikaStartState", "plain"]
            + extra
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Polls `element`'s label until it holds `text`, bounded at 600 s.
    private func waitLabel(_ element: XCUIElement, contains text: String) -> Bool {
        let started = Date()
        while !(element.exists && element.label.contains(text)) && Date().timeIntervalSince(started) < 600 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return element.exists && element.label.contains(text)
    }

    private func waitValue(_ element: XCUIElement, in values: Set<String>) -> String? {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if element.exists, let value = element.value as? String, values.contains(value) { return value }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return element.value as? String
    }

    @discardableResult
    private func openHerLook(_ app: XCUIApplication) -> XCUIElement {
        SettingsNav.open(.appearance, in: app)
        let aBuddy = app.segmentedControls.buttons["A buddy"].firstMatch
        XCTAssertTrue(Reach.element(aBuddy, in: app), "no Her look picker in Appearance")
        return aBuddy
    }

    func testChoosingABuddyBouncesItAndHomeShowsItThenAmikaComesBack() throws {
        let app = launch()
        let aBuddy = openHerLook(app)
        XCTAssertTrue(app.segmentedControls.buttons["Amika"].isSelected, "her own look is the default")
        aBuddy.tap()
        let seal = app.buttons["buddy_seal"].firstMatch
        XCTAssertTrue(seal.waitForExistence(timeout: 600), "the buddies' tiles did not show")
        XCTAssertTrue(Reach.element(seal, in: app))
        seal.tap()
        let started = Date()
        while !seal.isSelected && Date().timeIntervalSince(started) < 600 { RunLoop.current.run(until: Date().addingTimeInterval(0.25)) }
        XCTAssertTrue(seal.isSelected, "the seal is not marked chosen")
        shot(app, "phone-settings-her-look-seal-chosen")
        Tabs.open("Amika", in: app)
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(waitLabel(face, contains: "looking like Mochi the seal"), "Home does not show the seal: \(face.label)")
        XCTAssertTrue(face.label.hasPrefix("Amika"), "her name stays hers")
        shot(app, "phone-home-buddy-seal")
        // And back to her own look.
        _ = openHerLook(app)
        app.segmentedControls.buttons["Amika"].firstMatch.tap()
        Tabs.open("Amika", in: app)
        let started2 = Date()
        while face.label.contains("looking like") && Date().timeIntervalSince(started2) < 600 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        XCTAssertFalse(face.label.contains("looking like"), "her own look did not come back")
    }

    func testVoiceOverReadsEveryBuddysNameAndDescription() throws {
        let app = launch()
        openHerLook(app).tap()
        for buddy in Self.buddies {
            let tile = app.buttons["buddy_\(buddy.id)"].firstMatch
            XCTAssertTrue(Reach.element(tile, in: app), "no tile for \(buddy.id)")
            XCTAssertEqual(tile.label, buddy.spoken)
        }
        shot(app, "phone-settings-her-look-grid")
    }

    func testEachBuddyOnHome() throws {
        for buddy in Self.buddies {
            let app = launch(["-AmikaUITestBuddy", buddy.id])
            Tabs.open("Amika", in: app)
            let face = app.descendants(matching: .any)["amikaFace"].firstMatch
            let name = String(buddy.spoken.prefix { $0 != "," })
            XCTAssertTrue(waitLabel(face, contains: "looking like \(name)"), "\(buddy.id) not on Home: \(face.label)")
            XCTAssertEqual(waitValue(face, in: ["mood neutral"]), "mood neutral", "idle at 14:00 is neutral")
            shot(app, "phone-home-buddy-\(buddy.id)")
            app.terminate()
        }
    }

    func testBesideTheCrisisCardTheBuddyIsCaringNeverPlayful() throws {
        let app = launch(["-AmikaUITestBuddy", "fox", "-AmikaSeedCrisis"])
        Tabs.open("Chat", in: app)
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 600), "the seeded crisis card did not show")
        Tabs.open("Amika", in: app)
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(waitLabel(face, contains: "looking like Maple the fox"))
        let mood = waitValue(face, in: ["mood caring", "mood neutral"])
        XCTAssertTrue(mood == "mood caring" || mood == "mood neutral", "beside the card the buddy is \(mood ?? "nothing")")
        XCTAssertFalse(["mood happy", "mood excited"].contains(mood ?? ""), "a playful mood beside the card")
        shot(app, "phone-home-buddy-fox-crisis")
    }

    func testIdleAnimationIsFullByDefaultAndCanBeGentleOrStill() throws {
        let app = launch(["-AmikaUITestBuddy", "seal"])
        _ = openHerLook(app)
        let idle = app.segmentedControls["buddyIdlePicker"].firstMatch
        XCTAssertTrue(Reach.element(idle, in: app), "no Idle animation picker under the buddies")
        XCTAssertTrue(idle.buttons["Full"].isSelected, "the iPhone starts on Full")
        for choice in ["Gentle", "Still", "Full"] {
            let button = idle.buttons[choice].firstMatch
            button.tap()
            let started = Date()
            while !button.isSelected && Date().timeIntervalSince(started) < 600 {
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            }
            XCTAssertTrue(button.isSelected, "\(choice) did not take")
            if choice == "Gentle" { shot(app, "phone-settings-her-look-idle-gentle") }
        }
    }

    /// The app's CPU over 10 s with the seal on Home, per idle animation (BuddyCPUProbe). The simulator's, not the
    /// phone's: it compares the three settings and is reported as measured, with no bar.
    func testBuddyCPUPerIdleAnimation() throws {
        var lines: [String] = []
        // Full last: the setting it leaves stored is the iPhone's default, for the tests after this one.
        for idle in ["still", "gentle", "full"] {
            let app = launch(["-AmikaUITestBuddy", "seal", "-AmikaUITestBuddyIdle", idle, "-AmikaBuddyCPU"])
            Tabs.open("Amika", in: app)
            let probe = app.descendants(matching: .any)["buddyCPU"].firstMatch
            XCTAssertTrue(probe.waitForExistence(timeout: 600), "no CPU probe on Home")
            XCTAssertTrue(waitLabel(probe, contains: "buddy cpu \(idle) "), "the probe is not on \(idle): \(probe.label)")
            let started = Date()
            while probe.label.hasSuffix("measuring") && Date().timeIntervalSince(started) < 600 {
                RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            }
            let percent = probe.label.split(separator: " ").last.map(String.init) ?? ""
            XCTAssertNotNil(Double(percent), "no CPU figure for \(idle): \(probe.label)")
            lines.append("MEASURED buddy_cpu_phone_\(idle) \(percent)% of one core (simulator, not the phone)")
            app.terminate()
        }
        print(lines.joined(separator: "\n"))
        let note = XCTAttachment(string: lines.joined(separator: "\n"))
        note.name = "buddy-cpu-phone"
        note.lifetime = .keepAlways
        add(note)
    }
}
