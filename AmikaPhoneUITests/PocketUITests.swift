// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// phone-pocket (docs/briefs/phone-pocket.md): the Lab's pocket day screen, and a Watch Talk that arrives while the
/// app is in the background. The Talk comes through the app's DEBUG simulator seam (-AmikaUITestPocketTalk), handed
/// to the same handler WatchConnectivity uses: paired-simulator WatchConnectivity does not work on the runner
/// (F-ci-64), so this is the app's path, not a real Watch wake. The reply goes to the in-app Bridge (-AmikaUITestBridge).
final class PocketUITests: XCTestCase {
    private func openPocket(_ app: XCUIApplication) {
        app.tabBars.buttons["Settings"].tap()
        let lab = app.buttons["labLink"]
        for _ in 0..<8 where !lab.isHittable { app.swipeUp() }
        XCTAssertTrue(lab.waitForExistence(timeout: 5), "no Debug > Lab entry in Settings")
        lab.tap()
        let pocket = app.buttons["pocketLink"]
        for _ in 0..<4 where !pocket.isHittable { app.swipeUp() }
        XCTAssertTrue(pocket.waitForExistence(timeout: 5), "no Pocket day entry in the Lab")
        pocket.tap()
        XCTAssertTrue(app.staticTexts["pocketHeadline"].waitForExistence(timeout: 5))
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// The screen shows every B7-B10 line "not measured" before a Talk, starts the day, and exports JSON that holds
    /// numbers and codes only.
    func testPocketDayShowsAndExportsNumbersOnly() {
        let app = XCUIApplication()
        app.launch()
        openPocket(app)
        if app.buttons["pocketStop"].exists { app.buttons["pocketStop"].tap() }
        for id in ["pocket.b7.unlocked", "pocket.b7.locked", "pocket.b8.background", "pocket.b10.peak"] {
            let row = app.staticTexts[id]
            XCTAssertTrue(row.waitForExistence(timeout: 5), "no \(id)")
            XCTAssertTrue(row.label.contains("not measured"), "\(id) shows a number before any Talk: \(row.label)")
        }
        app.buttons["pocketStart"].tap()
        XCTAssertTrue(app.staticTexts["pocketHeadline"].label.contains("running"))
        let export = app.buttons["pocketExport"]
        for _ in 0..<4 where !export.isHittable { app.swipeUp() }
        export.tap()
        let json = app.staticTexts["pocketJSON"]
        XCTAssertTrue(json.waitForExistence(timeout: 5), "no exported JSON shown")
        XCTAssertTrue(json.label.contains("amika_pocket_day"), json.label)
        screenshot(app, "pocket-export")
        app.buttons["pocketStop"].firstMatch.tap()
    }

    /// A typed Watch Talk handed over 4 s after launch, with the app already sent to the background: her reply's last
    /// chunk goes out while the app is still in the background, the background task ends as "finished", none is left
    /// open, and the export holds no word of the turn.
    func testTalkInTheBackgroundGetsItsReply() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITestBridge", "-AmikaUITestPocketTalk", "4"]
        app.launch()
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 15)  // the Talk arrives at 4 s; the reply goes in the background
        app.activate()
        openPocket(app)
        let tasks = app.staticTexts["pocketTasks"]
        XCTAssertTrue(tasks.waitForExistence(timeout: 5))
        print("POCKET \(tasks.label)")
        XCTAssertTrue(tasks.label.contains("replied background=true"), "the reply did not go out in the background: \(tasks.label)")
        XCTAssertTrue(tasks.label.contains("tasks ended: finished"), "the background task did not end on the reply: \(tasks.label)")
        XCTAssertTrue(tasks.label.contains("open: 0"), "a background task was left open: \(tasks.label)")
        XCTAssertTrue(tasks.label.contains("background=true"), tasks.label)
        let export = app.buttons["pocketExport"]
        for _ in 0..<4 where !export.isHittable { app.swipeUp() }
        export.tap()
        let json = app.staticTexts["pocketJSON"]
        XCTAssertTrue(json.waitForExistence(timeout: 5))
        XCTAssertFalse(json.label.contains("Made-up"), "the user's words are in the export")
        XCTAssertFalse(json.label.contains("pocket-ui-test"), "a turn id is in the export")
        screenshot(app, "pocket-background-talk")
    }
}
