// Runs on the macOS CI runner (Compile's probe, ci.yml); not compiled in the Linux container.
// A second look (docs/briefs/buddies.md): Settings > Appearance > Her look, the buddies' tiles as VoiceOver reads
// them, a buddy chosen there showing on Home, and a buddy beside the crisis card: caring or neutral, never playful.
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
}
