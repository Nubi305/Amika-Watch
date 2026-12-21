// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The Lab's Device day (docs/LAB.md, "15. Device day"): the screen opens from Settings > About > Developer > Lab, says it is
/// the simulator, runs the scripted turns (no mind of hers in the simulator: each turn is coded no_mind, the crisis
/// screen still timed), and "Copy report" puts a numbers-only report on the clipboard. Its numbers here are the
/// simulator's CPU, labelled "simulator, not the phone"; the bars are judged on the phone only.
final class DeviceDayUITests: XCTestCase {
    private func openDeviceDay(_ app: XCUIApplication) {
        SettingsNav.open(.about, in: app)
        let lab = app.buttons["labLink"]
        for _ in 0..<8 where !lab.isHittable { app.swipeUp() }
        XCTAssertTrue(lab.waitForExistence(timeout: 600), "no About > Developer > Lab entry in Settings")
        lab.tap()
        let device = app.buttons["deviceDayLink"]
        for _ in 0..<4 where !device.isHittable { app.swipeUp() }
        XCTAssertTrue(device.waitForExistence(timeout: 600), "no Device day entry in the Lab")
        device.tap()
        XCTAssertTrue(app.staticTexts["deviceWhere"].waitForExistence(timeout: 600), "the Device day screen did not open")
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
        app.launchArguments = ["-amika.developerTools", "YES"]  // About > Developer's switch on for this launch
        app.launch()
        openDeviceDay(app)
        XCTAssertTrue(app.staticTexts["deviceWhere"].label.contains("simulator, not the phone"),
                      app.staticTexts["deviceWhere"].label)

        // The scripted run: ten turns, coded no_mind here (no model in the simulator), done well within a minute.
        let run = app.buttons["deviceRunStart"]
        XCTAssertTrue(reveal(app, run), "no Run the 10 scripted turns")
        run.tap()
        let progress = app.staticTexts["deviceRunProgress"]
        // XCTWaiter, not waitForExpectations: Swift 6 refuses to send the test case there (Xcode 26.3, F-build-75).
        let done = expectation(for: NSPredicate(format: "label CONTAINS 'Last run: 10 turns'"), evaluatedWith: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [done], timeout: 600), .completed, "the scripted run never ended")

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
        // The crisis screen is timed on every scripted turn (DeviceRun's own timing, not a Talk's).
        let values = Self.values(text)
        for i in 1...10 {
            let ms = values["script.t\(i).screen_ms"].flatMap(Double.init)
            XCTAssertNotNil(ms, "no screen time for scripted turn \(i): \(values["script.t\(i).screen_ms"] ?? "missing")")
        }
        let screens = (1...10).map { values["script.t\($0).screen_ms"] ?? "-" }.joined(separator: " ")
        print("DEVICE DAY SCRIPT SCREEN \(screens)")
        // In the log as a passing check's message would not be: an attachment holds the numbers.
        let numbers = XCTAttachment(string: "script screen_ms: \(screens)")
        numbers.name = "device-day-script-screen-ms"
        numbers.lifetime = .keepAlways
        add(numbers)
        // Not one word of the made-up lines goes into the report.
        for word in ["anymore", "vegetables", "shops", "life"] {
            XCTAssertFalse(text.lowercased().contains(word), "a word of the script is in the report: \(word)")
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-device-day"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// The report's `key=value` lines.
    private static func values(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1)
            if parts.count == 2 { out[String(parts[0])] = String(parts[1]) }
        }
        return out
    }

    /// A Watch Talk (the app's DEBUG seam hands a typed one over 4 s after launch, as PocketUITests does) with no Mac:
    /// the phone answers and screens it, and its screen's time lands in the report's pocket lines (phone-turn's
    /// PhonePocket.screened). With a Bridge the Mac screens the Talk, so no phone screen time is due.
    /// The report is copied again until the Talk is closed (answered or missed), bounded at 600 s (F-ci-113).
    func testAWatchTalksCrisisScreenTimeIsInTheReport() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITestPocketTalk", "4", "-amika.developerTools", "YES"]
        app.launch()
        openDeviceDay(app)
        let copy = app.buttons["deviceCopy"]
        let report = app.staticTexts["deviceReport"]
        var values: [String: String] = [:]
        let deadline = Date().addingTimeInterval(600)
        while Date() < deadline {
            if reveal(app, copy) { copy.tap() }
            if reveal(app, report) { values = Self.values(report.label) }
            let talks = Int(values["pocket.talks"] ?? "") ?? 0
            let closed = (Int(values["pocket.answered"] ?? "") ?? 0)
                + values.filter { $0.key.hasPrefix("pocket.missed.") }.compactMap { Int($0.value) }.reduce(0, +)
            if talks >= 1, closed >= talks { break }
            _ = XCTWaiter.wait(for: [XCTestExpectation(description: "the Talk closes")], timeout: 2)
        }
        // The pocket lines go into every message: the CI log keeps assertion lines, not prints.
        let pocket = values.filter { $0.key.hasPrefix("pocket.") }
            .sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        print("DEVICE DAY POCKET \(pocket)")
        // The probe's log filter passes "MEASURE " lines (compile.yml): the numbers a passing run would not show.
        print("MEASURE DeviceDay pocket.screen.timed=\(values["pocket.screen.timed"] ?? "-") "
              + "pocket.screen.p95_ms=\(values["pocket.screen.p95_ms"] ?? "-") pocket.screen.late=\(values["pocket.screen.late"] ?? "-")")
        // A passing run's log holds no message: the numbers go to an attachment the workflow exports.
        let numbers = XCTAttachment(string: pocket)
        numbers.name = "device-day-talk-pocket-lines"
        numbers.lifetime = .keepAlways
        add(numbers)
        XCTAssertGreaterThanOrEqual(Int(values["pocket.talks"] ?? "") ?? 0, 1, "the Talk never reached the pocket day: \(pocket)")
        XCTAssertGreaterThanOrEqual(Int(values["pocket.screen.timed"] ?? "") ?? 0, 1,
                                    "the Talk's crisis screen has no time in the report: \(pocket)")
        XCTAssertNotNil(values["pocket.screen.p95_ms"].flatMap(Double.init), "p95: \(pocket)")
        XCTAssertNotNil(values["pocket.screen.late"].flatMap(Int.init), "late: \(pocket)")
        XCTAssertFalse(report.label.contains("Made-up"), "the Talk's words are in the report")
    }
}
