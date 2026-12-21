// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Amika Lab (docs/LAB.md): Settings > Debug > Lab on the Watch lists every check, each "not measured" until run.
final class WatchLabUITests: XCTestCase {
    /// LabCheck.allCases raw values (AmikaCore Lab.swift).
    static let checks = [
        "speaker", "mic_level", "haptics", "wc_round_trip",
        "talk_watch_to_phone", "talk_phone_wait", "talk_bridge", "talk_stt", "talk_brain", "talk_tts", "talk_phone_to_watch", "talk_playback_start", "talk_total",
        "digest_fetch", "look_end_to_end",
        "battery_watch", "battery_phone", "battery_watch_extra_4h", "battery_phone_extra_4h", "battery_watch_8h",
        "wake_word_test", "wake_false", "mcp_read", "crisis_guard",
        "voice_at_hour", "battery_companion",
        "alive_frame_watch", "alive_cpu_watch", "alive_frame_phone", "alive_cpu_phone",
        "snippets_per_hour_ungated", "snippets_per_hour_gated", "speech_gate_chunk_ms", "speech_gate_cpu_ms",
        "wake_false_analyzer", "wake_false_sfspeech",
        "kokoro_synthesis_ms",
    ]

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testLabListsEveryCheck() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-amika.developerTools", "YES"]  // About > Developer's switch on for this launch
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let link = app.buttons["labLink"]
        for _ in 0..<10 where !link.exists || !link.isHittable { app.swipeUp() }
        XCTAssertTrue(link.waitForExistence(timeout: 5), "no Developer > Lab entry in Settings")
        link.tap()
        let first = app.descendants(matching: .any)["lab.speaker"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        screenshot(app, "lab-top")
        // The Lab is a plain stack, so every row is in the hierarchy without scrolling.
        for check in Self.checks {
            XCTAssertTrue(app.descendants(matching: .any)["lab.\(check)"].firstMatch.exists, "Watch Lab does not list \(check)")
        }
        // A Watch check opens its own screen with an instruction and a result line.
        first.tap()
        XCTAssertTrue(app.buttons["Play test"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["not measured"].exists)
        screenshot(app, "lab-speaker")
        app.navigationBars.buttons.firstMatch.tap()
        for page in 1...3 {
            app.swipeUp()
            screenshot(app, "lab-\(page)")
        }
    }

    /// store-ready step 2 (HIG 3): with the developer tools compiled in (as a TestFlight build), Settings shows no Lab
    /// and no Debug section until Developer's switch is on, which is off by default; the switch reveals the Lab.
    func testTheLabShowsOnlyWithTheDeveloperSwitchOn() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaUITestDeveloperReset"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 600))
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 600))
        settings.tap()
        let toggle = app.switches["developerToolsSwitch"].firstMatch
        for _ in 0..<12 where !(toggle.exists && toggle.isHittable) {
            XCTAssertFalse(app.buttons["labLink"].exists, "the Lab shows with the Developer switch off")
            XCTAssertFalse(app.staticTexts["Debug"].exists, "a Debug section shows with the Developer switch off")
            app.swipeUp()
        }
        XCTAssertTrue(toggle.waitForExistence(timeout: 600), "no Developer tools switch in Settings")
        XCTAssertEqual(toggle.value as? String, "0", "the Developer tools switch must be off by default")
        XCTAssertFalse(app.buttons["labLink"].exists, "the Lab shows with the Developer switch off")
        screenshot(app, "developer-off")
        toggle.tap()
        let on = expectation(for: NSPredicate(format: "value == %@", "1"), evaluatedWith: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [on], timeout: 600), .completed, "the Developer tools switch did not turn on")
        let link = app.buttons["labLink"].firstMatch
        for _ in 0..<4 where !(link.exists && link.isHittable) { app.swipeUp() }
        XCTAssertTrue(link.waitForExistence(timeout: 600), "the Developer switch did not reveal the Lab")
        screenshot(app, "developer-on")
        toggle.tap()  // back off, as a first install has it
        let off = expectation(for: NSPredicate(format: "value == %@", "0"), evaluatedWith: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [off], timeout: 600), .completed, "the Developer tools switch did not turn off")
    }
}
