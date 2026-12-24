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
        // Her Mind grew with the lead's merges (moments, place reminders): the row is in its last section, below the
        // fold of a lazy Form, so it is always further down (Compile 50604562556: not reached in 12 drags).
        XCTAssertTrue(Reach.element(link, in: app, drags: 40, below: { true }), "Her Mind must have What she can do")
        link.tap()
        XCTAssertTrue(app.navigationBars["What she can do"].waitForExistence(timeout: 600),  // polls, bounded (R-97200)
                      "the row opens What she can do")
        return app
    }

    /// The Form is lazy: a row below the fold is not in the tree until scrolled to (Compile 50505447884: the summary
    /// "never came"). Polls for it, scrolling to it, bounded at 600 s (R-97200).
    @discardableResult
    private func wait(_ element: XCUIElement, in app: XCUIApplication, _ what: String) -> Bool {
        let deadline = Date().addingTimeInterval(600)
        while Date() < deadline {
            if Reach.element(element, in: app, drags: 6) { return true }
        }
        XCTFail(what)
        return false
    }

    func testEachToolHasItsSwitchAndSentenceAndTurnOnEverythingWalksThePermissions() {
        let app = open(scheme: "light", refuse: "contacts")
        // Her permissions' lines come first; the button is below them.
        for id in ["notifications", "alarms", "location", "locationAlways", "calendars", "reminders", "contacts"] {
            let line = app.buttons["hands.permission.\(id)"].firstMatch
            XCTAssertTrue(Reach.element(line, in: app, drags: 20, below: { true }), "no line for \(id)")
            print("MEASURE HANDS-PERMISSION \(line.label)")
        }
        let button = app.buttons["abilities.turnOnEverything"].firstMatch
        XCTAssertTrue(Reach.element(button, in: app, drags: 20, below: { true }), "Turn on everything is on the screen")
        button.tap()
        let notifications = app.staticTexts["abilities.result.notifications"].firstMatch
        wait(notifications, in: app, "the walk shows its first result")
        XCTAssertEqual(notifications.label, "Notifications: Allowed.")
        let contacts = app.staticTexts["abilities.result.contacts"].firstMatch
        wait(contacts, in: app, "the walk shows the refused one")
        XCTAssertEqual(contacts.label, "Contacts: Not allowed. You can allow it in Settings.")
        XCTAssertTrue(app.buttons["abilities.openSettings.contacts"].firstMatch.exists, "a refused one has Open Settings")
        XCTAssertFalse(app.buttons["abilities.openSettings.notifications"].firstMatch.exists, "an allowed one has none")
        let summary = app.staticTexts["abilities.summary"].firstMatch
        wait(summary, in: app, "the walk ends with its summary")
        XCTAssertEqual(summary.label, "Everything else is on. Still to allow in Settings: Contacts.")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-what-she-can-do-walked"
        shot.lifetime = .keepAlways
        add(shot)
        for id in ["reminders", "calendar.add", "music", "compose"] {
            let sentence = app.descendants(matching: .any)["agent.\(id).sentence"].firstMatch
            XCTAssertTrue(Reach.element(sentence, in: app), "\(id) has its sentence")
            let control = app.descendants(matching: .any)["agent.\(id)"].firstMatch
            XCTAssertTrue(control.exists, "\(id) has its switch")
            // calendar.add still ask first (its read-back): read here, while its row is loaded (Compile 50511912440:
            // after scrolling down to health.read, the lazy Form had dropped it)
            if id == "calendar.add" {
                XCTAssertTrue(control.label.contains("Ask first") || (control.value as? String) == "Ask first", "calendar.add: \(control.label)")
            }
        }
        // the switch it set: health.read on
        let health = app.descendants(matching: .any)["agent.health.read"].firstMatch
        XCTAssertTrue(Reach.element(health, in: app))
        XCTAssertTrue(health.label.contains("On") || (health.value as? String) == "On", "health.read: \(health.label) \(String(describing: health.value))")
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
                wait(app.staticTexts["abilities.summary"].firstMatch, in: app, "the walk ends")
                // Back to the top, where the walk's results are, and still: the audit of a page left scrolling timed
                // out in both schemes (Compile 50511912440, "Audit failed to complete in time", median dy -278).
                // Not asserted: at the top the first result sits by the title bar, outside Reach's band (Compile
                // 50519091891: the audits that followed had 0 failures in both schemes, and this line alone failed).
                _ = Reach.element(app.staticTexts["abilities.result.notifications"].firstMatch, in: app)
            }
            AuditRules.settle(app)
            _ = try AuditRules.steadyAudit(app, prefix: prefix, screen: "Abilities-\(screen)", tabBar: AuditRules.tabBarFrame(app),
                                           in: self, evidence: "\(scheme)-abilities-\(screen)")
        }
    }
}
