// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// Real tasks step 3 (docs/briefs/real-tasks.md): Settings > Her Mind > What she can do. Each of her phone tools has its
// switch and one plain sentence; "Turn on everything" turns them on (calendar.add stays ask first, its read-back) and
// walks the iOS permissions, each with its result, and a refused one has Open Settings. Under -AmikaUITest no system
// sheet is shown (PhonePermissions): every permission answers allowed except those after -AmikaRefusePermission.
// Apple's audit, light and dark, with the shared rules (AuditRules: the D-25 exceptions only). The real sheets on a
// real iPhone: not measured.
import XCTest

final class AbilitiesUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    private func open(scheme: String, refuse: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaScheme", scheme] + (refuse.map { ["-AmikaRefusePermission", $0] } ?? [])
        app.launch()
        SettingsNav.open(.mind, in: app)
        let link = app.buttons["settings.agentTools"].firstMatch
        XCTAssertTrue(Reach.element(link, in: app), "Her Mind must have What she can do")
        link.tap()
        XCTAssertTrue(app.navigationBars["What she can do"].waitForExistence(timeout: 600),  // polls, bounded (R-97200)
                      "the row opens What she can do")
        return app
    }

    private func wait(_ element: XCUIElement, _ what: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 600), what)  // polls for the event, bounded at 600 s (R-97200)
    }

    func testEachToolHasItsSwitchAndSentenceAndTurnOnEverythingWalksThePermissions() {
        let app = open(scheme: "light", refuse: "contacts")
        for id in ["reminders", "calendar.add", "music", "compose"] {
            let sentence = app.descendants(matching: .any)["agent.\(id).sentence"].firstMatch
            XCTAssertTrue(Reach.element(sentence, in: app), "\(id) has its sentence")
            XCTAssertTrue(app.descendants(matching: .any)["agent.\(id)"].firstMatch.exists, "\(id) has its switch")
        }
        let button = app.buttons["abilities.turnOnEverything"].firstMatch
        XCTAssertTrue(Reach.element(button, in: app), "Turn on everything is on the screen")
        button.tap()
        let summary = app.staticTexts["abilities.summary"].firstMatch
        wait(summary, "the walk ends with its summary")
        XCTAssertEqual(summary.label, "Everything else is on. Still to allow in Settings: Contacts.")
        XCTAssertEqual(app.staticTexts["abilities.result.notifications"].firstMatch.label, "Allowed.")
        XCTAssertEqual(app.staticTexts["abilities.result.contacts"].firstMatch.label, "Not allowed. You can allow it in Settings.")
        XCTAssertTrue(app.buttons["abilities.openSettings.contacts"].firstMatch.exists, "a refused one has Open Settings")
        XCTAssertFalse(app.buttons["abilities.openSettings.notifications"].firstMatch.exists, "an allowed one has none")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-what-she-can-do-walked"
        shot.lifetime = .keepAlways
        add(shot)
        // the switches it set: health.read on, calendar.add still ask first (its read-back)
        let health = app.descendants(matching: .any)["agent.health.read"].firstMatch
        XCTAssertTrue(Reach.element(health, in: app))
        XCTAssertTrue(health.label.contains("On") || (health.value as? String) == "On", "health.read: \(health.label) \(String(describing: health.value))")
        let add = app.descendants(matching: .any)["agent.calendar.add"].firstMatch
        XCTAssertTrue(Reach.element(add, in: app))
        XCTAssertTrue(add.label.contains("Ask first") || (add.value as? String) == "Ask first", "calendar.add: \(add.label)")
    }

    func testAccessibilityAuditInLight() throws { try audit(scheme: "light", prefix: "AUDIT") }

    func testAccessibilityAuditInDark() throws { try audit(scheme: "dark", prefix: "AUDIT-DARK") }

    /// The screen as it first shows, then after the walk (its results and an Open Settings button).
    private func audit(scheme: String, prefix: String) throws {
        let app = open(scheme: scheme, refuse: "location")
        for (step, screen) in ["before", "walked"].enumerated() {
            if step == 1 {
                let button = app.buttons["abilities.turnOnEverything"].firstMatch
                XCTAssertTrue(Reach.element(button, in: app))
                button.tap()
                wait(app.staticTexts["abilities.summary"].firstMatch, "the walk ends")
            }
            AuditRules.settle(app)
            _ = try AuditRules.steadyAudit(app, prefix: prefix, screen: "Abilities-\(screen)", tabBar: AuditRules.tabBarFrame(app),
                                           in: self, evidence: "\(scheme)-abilities-\(screen)")
        }
    }
}
