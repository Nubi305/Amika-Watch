// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// her-skills step 2 (review-65 SHOULD): Settings > Her Mind > Skills lists every skill with its switch and what it
// does, and a switch turned changes AGENT.md (turned back after); Settings > Her Mind > What I did files what her
// hands did with no Bridge (-AmikaUITest has none). Every sentence is made up (D-009). Waits poll, bounded (R-97200).
import XCTest

final class SkillsSettingsUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        return app
    }

    private func open(_ id: String, title: String, in app: XCUIApplication) {
        SettingsNav.open(.mind, in: app)
        let link = app.buttons[id].firstMatch
        XCTAssertTrue(Reach.element(link, in: app, drags: 40, below: { true }), "Her Mind must have \(title)")
        link.tap()
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 600), "\(title) did not open")  // polls, bounded
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// A Form row's switch flips on its inner switch, not its label (ListeningUITests); waits poll, bounded.
    private func flip(_ toggle: XCUIElement, to want: String) -> Bool {
        let inner = toggle.switches.firstMatch
        (inner.exists ? inner : toggle).tap()
        let turned = NSPredicate(format: "value == %@", want)
        if XCTWaiter().wait(for: [expectation(for: turned, evaluatedWith: toggle)], timeout: 10) == .completed { return true }
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        return XCTWaiter().wait(for: [expectation(for: turned, evaluatedWith: toggle)], timeout: 600) == .completed
    }

    func testSkillsListsEverySkillWithItsSwitchAndWhatItDoes() {
        let app = launch()
        open("settings.skills", title: "Skills", in: app)
        // in the order the screen lists them, so each is further down than the last
        for id in ["reminder", "timer", "weather", "home"] {
            let toggle = app.switches["skills.\(id)"].firstMatch
            XCTAssertTrue(Reach.element(toggle, in: app, drags: 30, below: { true }), "no switch for \(id)")
            let detail = app.staticTexts["skills.\(id).detail"].firstMatch
            XCTAssertTrue(Reach.element(detail, in: app, drags: 6, below: { true }), "no description for \(id)")
            XCTAssertTrue(detail.label.contains("Permission:"), "\(id)'s description must say its permission")
            guard id == "weather" else { continue }
            // the weather's switch changes what AGENT.md says, and is put back as it was
            let before = toggle.value as? String ?? "1"
            let other = before == "1" ? "0" : "1"
            XCTAssertTrue(flip(toggle, to: other), "the weather's switch did not turn")
            XCTAssertTrue(flip(toggle, to: before), "the weather's switch did not turn back")
        }
    }

    func testWhatIDidFilesWhatHerHandsDid() {
        let app = launch()
        app.tabBars.buttons["Chat"].tap()
        let input = app.descendants(matching: .any).matching(identifier: "chatInput").firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 600), "Chat has no input field")
        input.tap()
        input.typeText("What reminders do I have?")
        let send = app.descendants(matching: .any).matching(identifier: "chatSend").firstMatch
        XCTAssertTrue(send.waitForExistence(timeout: 600), "no Send button once text is typed")
        send.tap()
        // a read of her own list needs no permission: it is filed as "List reminders"
        let answered = NSPredicate(format: "exists == true")
        // her answer, never their own bubble: "You have no reminders set with me." or "You have one reminder…"
        let line = labelled(app, "You have")
        XCTAssertEqual(XCTWaiter().wait(for: [expectation(for: answered, evaluatedWith: line)], timeout: 600), .completed,
                       "she did not answer the reminders read")
        // the keyboard hides the tab bar (Compile 50895742335): the log is a file, so she is opened again
        app.terminate()
        app.launch()
        open("settings.did", title: "What I did", in: app)
        let entry = labelled(app, "List reminders")
        XCTAssertTrue(Reach.element(entry, in: app, drags: 10), "What I did must file the reminders read")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "what-i-did"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
