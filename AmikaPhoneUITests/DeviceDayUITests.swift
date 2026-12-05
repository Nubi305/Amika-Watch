// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The Lab's Device day (docs/LAB.md, "15. Device day"): the screen opens from Settings > About & Debug > Lab, says it is
/// the simulator, runs the scripted turns (no mind of hers in the simulator: each turn is coded no_mind, the crisis
/// screen still timed), and "Copy report" puts a numbers-only report on the clipboard. Its numbers here are the
/// simulator's CPU, labelled "simulator, not the phone"; the bars are judged on the phone only.
final class DeviceDayUITests: XCTestCase {
    private func openDeviceDay(_ app: XCUIApplication) {
        SettingsNav.open(.about, in: app)
        let lab = app.buttons["labLink"]
        for _ in 0..<8 where !lab.isHittable { app.swipeUp() }
        XCTAssertTrue(lab.waitForExistence(timeout: 5), "no Debug > Lab entry in Settings")
        lab.tap()
        let device = app.buttons["deviceDayLink"]
        for _ in 0..<4 where !device.isHittable { app.swipeUp() }
        XCTAssertTrue(device.waitForExistence(timeout: 5), "no Device day entry in the Lab")
        device.tap()
        XCTAssertTrue(app.staticTexts["deviceWhere"].waitForExistence(timeout: 5), "the Device day screen did not open")
    }

    private func reveal(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        let window = app.windows.firstMatch.frame
        func onScreen() -> Bool {
            guard element.waitForExistence(timeout: 1) else { return false }
            let f = element.frame
            return !f.isEmpty && window.contains(CGPoint(x: f.midX, y: f.midY))
        }
        for down in [true, false] {
            for _ in 0..<6 where !onScreen() {
                if down { app.swipeUp() } else { app.swipeDown() }
            }
            if onScreen() { return true }
        }
        return false
    }

    func testDeviceDayOpensAndCopiesANumbersOnlyReport() {
        let app = XCUIApplication()
        app.launch()
        openDeviceDay(app)
        XCTAssertTrue(app.staticTexts["deviceWhere"].label.contains("simulator, not the phone"),
                      app.staticTexts["deviceWhere"].label)

        // The scripted run: ten turns, coded no_mind here (no model in the simulator), done well within a minute.
        let run = app.buttons["deviceRunStart"]
        XCTAssertTrue(reveal(app, run), "no Run the 10 scripted turns")
        run.tap()
        let progress = app.staticTexts["deviceRunProgress"]
        let done = NSPredicate(format: "label CONTAINS 'Last run: 10 turns'")
        // XCTWaiter, not waitForExpectations: Swift 6 refuses to send the test case there (F-build-75; probe run
        // 47561575276, DeviceDayUITests.swift:52).
        let finished = expectation(for: done, evaluatedWith: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [finished], timeout: 120), .completed, progress.label)

        let copy = app.buttons["deviceCopy"]
        XCTAssertTrue(reveal(app, copy), "no Copy report")
        copy.tap()
        let copied = app.staticTexts["deviceCopied"]
        XCTAssertTrue(reveal(app, copied), "no line saying what was copied")
        XCTAssertTrue(copied.label.hasPrefix("Copied:"), copied.label)

        let report = app.staticTexts["deviceReport"]
        XCTAssertTrue(reveal(app, report), "no report shown")
        let text = report.label
        print("DEVICE DAY REPORT \(text)")
        XCTAssertTrue(text.contains("AMIKA DEVICE DAY v1"), text)
        XCTAssertTrue(text.contains("where=simulator"), text)
        XCTAssertTrue(text.contains("note=simulator, not the phone"), text)
        // Not one word of the made-up lines goes into the report.
        for word in ["anymore", "vegetables", "shops", "life"] {
            XCTAssertFalse(text.lowercased().contains(word), "a word of the script is in the report: \(word)")
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-device-day"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
