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
        "talk_first_sound", "talk_answered",
    ]

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testLabListsEveryCheck() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let link = app.buttons["labLink"]
        for _ in 0..<10 where !link.exists || !link.isHittable { app.swipeUp() }
        XCTAssertTrue(link.waitForExistence(timeout: 5), "no Debug > Lab entry in Settings")
        link.tap()
        let first = app.descendants(matching: .any)["lab.speaker"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        screenshot(app, "lab-top")
        // The Lab is a plain stack, so every row is in the hierarchy without scrolling.
        for check in Self.checks {
            XCTAssertTrue(app.descendants(matching: .any)["lab.\(check)"].firstMatch.exists, "Watch Lab does not list \(check)")
        }
        // The crisis screen's page (watch-alone step 1): no file in a simulator, said as it is.
        app.descendants(matching: .any)["lab.watchScreen"].firstMatch.tap()
        let measure = app.buttons["lab.watchScreen.measure"].firstMatch
        XCTAssertTrue(measure.waitForExistence(timeout: 10))
        measure.tap()
        XCTAssertTrue(app.staticTexts["Not on this Watch yet. Your iPhone sends it (about 77 MB)."].waitForExistence(timeout: 30))
        screenshot(app, "lab-crisis-screen")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 10))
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
}
