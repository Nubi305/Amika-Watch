// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// store-ready step 2 (HIG 3, docs/briefs/store-ready.md): a build with the developer tools compiled in, as a TestFlight
/// build is (the UI tests' Debug build sets AMIKA_DEVELOPER_TOOLS too), shows no Debug or Lab row anywhere in Settings
/// until About > Developer's switch is on. The switch is off on a first install, turning it on reveals the Lab, her two
/// minds' Lab and Debug Info, and turning it off hides them again. The things the person uses that lived under Debug
/// stay reachable with the switch off: Feedback & My Data in Privacy & Data, the Watch link under About > Apple Watch.
/// `-AmikaUITestDeveloperReset` clears the switch first, as a first install has it, whatever a test before left.
final class DeveloperToolsUITests: XCTestCase {
    /// The developer tools' rows (SettingsGroupViews.swift DeveloperSettingsSection).
    static let toolRows = ["labLink", "brainLabLink", "debugInfoLink"]
    /// Section titles a store build must not show: the old Debug section's, and the Always Listening counters'.
    static let debugTitles = ["Debug", "Debug (counts only)", "Lab", "Lab: her two minds", "Debug Info"]

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITestDeveloperReset"]
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-developer-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Every developer row and Debug title in the hierarchy now, for the failure message.
    private func toolsShown(_ app: XCUIApplication) -> [String] {
        Self.toolRows.filter { app.buttons[$0].firstMatch.exists }
            + Self.debugTitles.filter { app.staticTexts[$0].firstMatch.exists || app.buttons[$0].firstMatch.exists }
    }

    /// The Developer switch under About, scrolled into reach.
    private func developerSwitch(_ app: XCUIApplication) -> XCUIElement {
        SettingsNav.open(.about, in: app)
        let toggle = app.switches["developerToolsSwitch"].firstMatch
        for _ in 0..<8 where !(toggle.exists && toggle.isHittable) { app.swipeUp() }
        XCTAssertTrue(toggle.waitForExistence(timeout: 600), "no Developer tools switch under About")
        return toggle
    }

    /// The inner switch, not the label: tapping a Form row's label does not flip a SwiftUI Toggle (ListeningUITests).
    private func flip(_ toggle: XCUIElement, to on: Bool) {
        let want = on ? "1" : "0"
        let inner = toggle.switches.firstMatch
        (inner.exists ? inner : toggle).tap()
        let flipped = expectation(for: NSPredicate(format: "value == %@", want), evaluatedWith: toggle)
        if XCTWaiter.wait(for: [flipped], timeout: 5) != .completed {  // wait-lint: timing - a missed tap is retried at once
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        }
        let settled = expectation(for: NSPredicate(format: "value == %@", want), evaluatedWith: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 600), .completed, "the Developer tools switch did not turn \(on ? "on" : "off")")
    }

    /// A default build: no Debug or Lab row in any Settings group, top to bottom, and the Always Listening screen shows
    /// no counters. What the person uses is still there.
    func testADefaultBuildShowsNoDebugOrLabRows() {
        let app = launch()
        for group in SettingsNav.Group.allCases {
            SettingsNav.open(group, in: app)
            for page in 0..<8 {
                XCTAssertEqual(toolsShown(app), [], "\(group.title), page \(page): a developer row shows with the switch off")
                app.swipeUp()
            }
            XCTAssertEqual(toolsShown(app), [], "\(group.title), its end: a developer row shows with the switch off")
            screenshot(app, "off-\(group.rawValue)")
        }
        // Always Listening's options: its counters are a developer tool too.
        SettingsNav.open(.voice, in: app)
        let options = app.buttons["listeningOptionsLink"].firstMatch
        for _ in 0..<10 where !(options.exists && options.isHittable) { app.swipeUp() }
        XCTAssertTrue(options.waitForExistence(timeout: 600), "no Listening options row in Voice & Listening")
        options.tap()
        XCTAssertTrue(app.navigationBars["Always Listening"].waitForExistence(timeout: 600), "Listening options did not open")
        for page in 0..<6 {
            XCTAssertEqual(toolsShown(app), [], "Listening options, page \(page): debug counts show with the switch off")
            app.swipeUp()
        }
        XCTAssertEqual(toolsShown(app), [], "Listening options, its end: debug counts show with the switch off")
        // Moved, not removed: the Watch link under About > Apple Watch.
        SettingsNav.open(.about, in: app)
        let watchLink = app.staticTexts["watchLinkHeader"].firstMatch
        for _ in 0..<8 where !watchLink.exists { app.swipeUp() }
        XCTAssertTrue(watchLink.waitForExistence(timeout: 600), "About has no Apple Watch section")
        // The switch itself: there, and off.
        let toggle = developerSwitch(app)
        XCTAssertEqual(toggle.value as? String, "0", "the Developer tools switch must be off by default")
        // Moved, not removed: Feedback & My Data under Privacy & Data.
        SettingsNav.open(.privacy, in: app)
        let feedback = app.buttons["feedbackLink"].firstMatch
        for _ in 0..<10 where !(feedback.exists && feedback.isHittable) { app.swipeUp() }
        XCTAssertTrue(feedback.waitForExistence(timeout: 600), "Feedback & My Data is not in Privacy & Data")
    }

    /// The switch reveals the developer rows, each opens, and turning it off hides them again.
    func testTheDeveloperSwitchRevealsThem() {
        let app = launch()
        let toggle = developerSwitch(app)
        XCTAssertEqual(toggle.value as? String, "0", "the Developer tools switch must be off by default")
        XCTAssertEqual(Self.toolRows.filter { app.buttons[$0].firstMatch.exists }, [], "developer rows show with the switch off")
        flip(toggle, to: true)
        for id in Self.toolRows {
            let row = app.buttons[id].firstMatch
            for _ in 0..<6 where !(row.exists && row.isHittable) { app.swipeUp() }
            XCTAssertTrue(row.waitForExistence(timeout: 600), "the switch did not reveal \(id)")
        }
        screenshot(app, "on")
        let lab = app.buttons["labLink"].firstMatch
        lab.tap()
        XCTAssertTrue(app.staticTexts["labHeadline"].waitForExistence(timeout: 600), "the Lab did not open")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let again = developerSwitch(app)
        flip(again, to: false)
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["labLink"].firstMatch)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 600), .completed, "the Lab row stayed after the switch went off")
        XCTAssertEqual(Self.toolRows.filter { app.buttons[$0].firstMatch.exists }, [], "developer rows stayed with the switch off")
    }
}
