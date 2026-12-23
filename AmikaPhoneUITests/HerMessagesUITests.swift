// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// her-messages step 1 (docs/briefs/her-messages.md): Settings > Reply for Me shows whether it is working, takes a
/// person to answer, and its Shortcuts steps then name that person. A made-up person (D-009). The rules themselves are
/// AmikaCore's HerMessagesTests. Step 2: that person's screen takes a standing order and shows it. Step 3: She Sends for
/// Me and its shortcut steps.
final class HerMessagesUITests: XCTestCase {
    func testReplyForMeTakesAPersonAndNamesThemInTheShortcutsSteps() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        SettingsNav.root(in: app)
        let row = app.buttons["settingsHerMessages"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 600), "Settings has Reply for Me")
        row.tap()

        let status = app.staticTexts["herMessages.status"].firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 600), "the screen says whether it is working")

        let name = "Robin Testperson"
        let field = app.textFields["herMessages.newName"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 600))
        field.tap()
        field.typeText(name)
        app.buttons["herMessages.add"].firstMatch.tap()
        // The keyboard goes once the person is added: Reach's drags start near the bottom, where it was (Compile
        // 50819062346: 40 drags on the keyboard moved nothing).
        let keyboardGone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.keyboards.firstMatch)
        wait(for: [keyboardGone], timeout: 600)

        let step = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Under Sender", name)).firstMatch
        let reached = Reach.element(step, in: app, drags: 40, below: { true })  // below She Sends for Me (step 3)
        XCTAssertTrue(reached || step.waitForExistence(timeout: 600), "the Shortcuts steps name the person they chose")
    }

    func testAPersonsScreenTakesAStandingOrder() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        SettingsNav.root(in: app)
        let row = app.buttons["settingsHerMessages"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 600), "Settings has Reply for Me")
        row.tap()

        let name = "Robin Orderperson"
        let field = app.textFields["herMessages.newName"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 600))
        field.tap()
        field.typeText(name)
        app.buttons["herMessages.add"].firstMatch.tap()

        let person = app.buttons["herMessages.person.\(name)"].firstMatch
        let reachedPerson = Reach.element(person, in: app, below: { true })
        XCTAssertTrue(reachedPerson || person.waitForExistence(timeout: 600), "the person has a screen")
        person.tap()

        // review-65 round 3: she answers alone only someone the person said never writes in a group chat
        let onePerson = app.switches["herMessages.onePersonToggle"].firstMatch
        XCTAssertTrue(onePerson.waitForExistence(timeout: 600), "their screen asks whether they only text one to one")
        XCTAssertEqual(onePerson.value as? String, "0", "off until the person says so")

        let order = app.textFields["herMessages.newOrder"].firstMatch
        XCTAssertTrue(order.waitForExistence(timeout: 600), "their screen takes an order")
        order.tap()
        order.typeText("Be warm with them")
        app.buttons["herMessages.addOrder"].firstMatch.tap()
        let kept = app.staticTexts.matching(NSPredicate(format: "label == %@", "Be warm with them")).firstMatch
        XCTAssertTrue(kept.waitForExistence(timeout: 600), "the order is kept and shown")
    }

    /// Step 3: She Sends for Me is a switch, off until the person turns it on, with the Amika Send shortcut's steps.
    func testSheSendsForMeIsASwitchWithItsShortcutSteps() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        SettingsNav.root(in: app)
        let row = app.buttons["settingsHerMessages"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 600), "Settings has Reply for Me")
        row.tap()

        let toggle = app.switches["herMessages.sendsForMe"].firstMatch
        let reached = Reach.element(toggle, in: app, below: { true })
        XCTAssertTrue(reached || toggle.waitForExistence(timeout: 600), "She Sends for Me is there")
        XCTAssertEqual(toggle.value as? String, "0", "off until the person turns it on")
        let step = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Next Message to Send (Amika)")).firstMatch
        XCTAssertTrue(step.waitForExistence(timeout: 600), "the Amika Send shortcut's steps are shown")
    }

    /// Step 5: the background limits in this simulator (HerMessagesBackgroundProbe): the time iOS gives a background task,
    /// the memory left, whether Apple's model is there and how long its draft took, and when the task expired. The values
    /// are printed for the run's summary; only that they were recorded is asserted. Not measured: an iPhone's.
    func testTheBackgroundLimitsAreMeasuredInTheSimulator() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestBackgroundProbe"]
        app.launch()
        SettingsNav.root(in: app)
        let row = app.buttons["settingsHerMessages"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 600), "Settings has Reply for Me")
        row.tap()
        let probe = app.staticTexts["herMessages.bgProbe"].firstMatch
        XCTAssertTrue(probe.waitForExistence(timeout: 600), "the probe is on the screen")

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 600) || app.state == .runningBackgroundSuspended,
                      "the app went to the background")
        // Until the background task expires and iOS suspends the app (a poll, bounded); then back in front either way.
        let suspended = app.wait(for: .runningBackgroundSuspended, timeout: 120)
        app.activate()
        XCTAssertTrue(probe.waitForExistence(timeout: 600))
        let recorded = expectation(for: NSPredicate(format: "label CONTAINS %@", "remaining="), evaluatedWith: probe)
        wait(for: [recorded], timeout: 600)
        // "MEASURE " is what compile.yml's log filter lets through (Compile 50819062346 dropped a line without it).
        print("MEASURE her-messages background in the simulator (suspended=\(suspended)): \(probe.label); not measured: an iPhone's own limits")
    }
}
