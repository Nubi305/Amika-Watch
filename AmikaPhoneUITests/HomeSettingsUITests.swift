// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Settings > Her Mind > Her home (AmikaPhone/Views/HomeViews.swift; review-54). Opening the screen with "ask first"
/// (the default for reading) or with both switches off must not make HMHomeManager, the call that has iOS ask the
/// person about their home. The screen shows the probe `home.probe` under -AmikaUITest: how many times she reached
/// for it (PhoneHome.managerRequests).
final class HomeSettingsUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        return app
    }

    private func openHerHome(_ app: XCUIApplication) {
        SettingsNav.open(.mind, in: app)
        let link = app.buttons["settings.home"].firstMatch
        // Her home is in Her Mind's last section, below Moments, which grew with remind-me's switches: twelve short
        // drags no longer reached it (Compile 50610850397). Always further down.
        XCTAssertTrue(Reach.element(link, in: app, drags: 30, below: { true }), "no Her home row under Her Mind")
        link.tap()
        XCTAssertTrue(app.navigationBars["Her home"].waitForExistence(timeout: 10), "Her home did not open")
    }

    private func probe(_ app: XCUIApplication) -> String {
        let line = app.staticTexts["home.probe"].firstMatch
        XCTAssertTrue(Reach.element(line, in: app), "no home.probe line on Her home")
        return line.label
    }

    private func choose(_ picker: String, _ option: String, in app: XCUIApplication) {
        let row = app.buttons[picker].firstMatch
        XCTAssertTrue(Reach.element(row, in: app), "no \(picker) picker")
        row.tap()
        let item = app.buttons[option].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 10), "no \(option) in \(picker)")
        item.tap()
    }

    private func reopen(_ app: XCUIApplication) {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        openHerHome(app)
    }

    func testOpeningHerHomeOnAskFirstAndWithBothOffMakesNoHomeManager() {
        let app = launch()
        openHerHome(app)
        // AGENT.md outlives a launch on the simulator: start from the defaults (read: ask first, change: off).
        choose("home.read", "Ask first", in: app)
        choose("home.control", "Off", in: app)
        reopen(app)
        // a left-over "on" from an earlier run may have counted one on the first open: the count must not move now
        let base = probe(app)
        XCTAssertTrue(["manager requests: 0", "manager requests: 1"].contains(base), base)
        reopen(app)
        XCTAssertEqual(probe(app), base, "ask first made HMHomeManager")
        choose("home.read", "Off", in: app)
        reopen(app)
        XCTAssertEqual(probe(app), base, "both off made HMHomeManager")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-her-home-both-off"
        shot.lifetime = .keepAlways
        add(shot)
        // and a switch on does reach for it (the probe counts): the screen reads their home at once
        choose("home.read", "On", in: app)
        reopen(app)
        // (only from a clean start: once a read is kept for the screen, it is shown, not asked again)
        if base == "manager requests: 0" { XCTAssertEqual(probe(app), "manager requests: 1", "the probe never counts") }
        choose("home.read", "Ask first", in: app)  // leave the defaults for the next test
    }
}
