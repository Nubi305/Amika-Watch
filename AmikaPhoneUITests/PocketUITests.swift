// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// phone-pocket (docs/briefs/phone-pocket.md): the Lab's pocket day screen, and a Watch Talk that arrives while the
/// app is in the background. The Talk comes through the app's DEBUG simulator seam (-AmikaUITestPocketTalk), handed
/// to the same handler WatchConnectivity uses: paired-simulator WatchConnectivity does not work on the runner
/// (F-ci-64), so this is the app's path, not a real Watch wake. The reply goes to the in-app Bridge (-AmikaUITestBridge).
final class PocketUITests: XCTestCase {
    private func openPocket(_ app: XCUIApplication) {
        SettingsNav.open(.about, in: app)
        let lab = app.buttons["labLink"]
        for _ in 0..<8 where !lab.isHittable { app.swipeUp() }
        XCTAssertTrue(lab.waitForExistence(timeout: 5), "no About > Developer > Lab entry in Settings")
        lab.tap()
        let pocket = app.buttons["pocketLink"]
        for _ in 0..<4 where !pocket.isHittable { app.swipeUp() }
        XCTAssertTrue(pocket.waitForExistence(timeout: 5), "no Pocket day entry in the Lab")
        pocket.tap()
        XCTAssertTrue(app.staticTexts["pocketHeadline"].waitForExistence(timeout: 5))
    }

    /// The list builds rows lazily: a row below the fold is not in the tree until scrolled to (lead run 47514814572:
    /// "no pocket.b10.peak" and no pocketTasks, the B7 rows above them found). Swipes toward the element, first down
    /// the list (or up, `downFirst: false`), then the other way, until it exists with its centre on screen.
    @discardableResult
    private func reveal(_ app: XCUIApplication, _ element: XCUIElement, downFirst: Bool = true) -> Bool {
        let window = app.windows.firstMatch.frame
        func onScreen() -> Bool {
            guard element.waitForExistence(timeout: 1) else { return false }
            let f = element.frame
            return !f.isEmpty && window.contains(CGPoint(x: f.midX, y: f.midY))
        }
        for down in [downFirst, !downFirst] {
            for _ in 0..<6 where !onScreen() {
                if down { app.swipeUp() } else { app.swipeDown() }
            }
            if onScreen() { return true }
        }
        return false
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
        app.launchArguments = ["-amika.developerTools", "YES"]  // About > Developer's switch on for this launch
        app.launch()
        openPocket(app)
        if app.buttons["pocketStop"].exists { app.buttons["pocketStop"].tap() }
        for id in ["pocket.b7.unlocked", "pocket.b7.locked", "pocket.b8.background", "pocket.b10.peak"] {
            let row = app.staticTexts[id]
            XCTAssertTrue(reveal(app, row), "no \(id)")
            guard row.exists else { continue }
            XCTAssertTrue(row.label.contains("not measured"), "\(id) shows a number before any Talk: \(row.label)")
        }
        let start = app.buttons["pocketStart"]
        XCTAssertTrue(reveal(app, start, downFirst: false), "no Start the pocket day")
        start.tap()
        XCTAssertTrue(app.staticTexts["pocketHeadline"].label.contains("running"))
        let export = app.buttons["pocketExport"]
        XCTAssertTrue(reveal(app, export), "no Export the day as JSON")
        export.tap()
        let json = app.staticTexts["pocketJSON"]
        XCTAssertTrue(reveal(app, json), "no exported JSON shown")
        XCTAssertTrue(json.label.contains("amika_pocket_day"), json.label)
        screenshot(app, "pocket-export")
        let stop = app.buttons["pocketStop"].firstMatch
        if reveal(app, stop, downFirst: false) { stop.tap() }
    }

    /// A typed Watch Talk handed over 4 s after launch, with the app already sent to the background: her reply's last
    /// chunk goes out while the app is still in the background, the background task ends as "finished", none is left
    /// open, and the export holds no word of the turn.
    func testTalkInTheBackgroundGetsItsReply() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITestBridge", "-AmikaUITestPocketTalk", "4", "-amika.developerTools", "YES"]
        app.launch()
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 15)  // the Talk arrives at 4 s; the reply goes in the background
        app.activate()
        openPocket(app)
        let tasks = app.staticTexts["pocketTasks"]
        XCTAssertTrue(reveal(app, tasks), "no pocketTasks line at the list's end")
        guard tasks.exists else { return }
        print("POCKET \(tasks.label)")
        XCTAssertTrue(tasks.label.contains("replied background=true"), "the reply did not go out in the background: \(tasks.label)")
        XCTAssertTrue(tasks.label.contains("tasks ended: finished"), "the background task did not end on the reply: \(tasks.label)")
        XCTAssertTrue(tasks.label.contains("open: 0"), "a background task was left open: \(tasks.label)")
        XCTAssertTrue(tasks.label.contains("background=true"), tasks.label)
        let export = app.buttons["pocketExport"]
        XCTAssertTrue(reveal(app, export, downFirst: false), "no Export the day as JSON")
        export.tap()
        let json = app.staticTexts["pocketJSON"]
        XCTAssertTrue(reveal(app, json), "no exported JSON shown")
        XCTAssertFalse(json.label.contains("Made-up"), "the user's words are in the export")
        XCTAssertFalse(json.label.contains("pocket-ui-test"), "a turn id is in the export")
        screenshot(app, "pocket-background-talk")
    }
}
