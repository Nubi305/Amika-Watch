// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Amika Lab (docs/LAB.md): Settings > Debug > Lab on the Watch lists every check, each "not measured" until run.
final class WatchLabUITests: XCTestCase {
    /// LabCheck.allCases raw values (AmikaCore Lab.swift).
    static let checks = [
        "speaker", "mic_level", "haptics", "wc_round_trip",
        "talk_watch_to_phone", "talk_phone_wait", "talk_bridge", "talk_phone_to_watch", "talk_playback_start", "talk_total",
        "digest_fetch", "look_end_to_end",
        "battery_watch", "battery_phone", "battery_watch_extra_4h", "battery_phone_extra_4h", "battery_watch_8h",
        "wake_word_test", "wake_false",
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
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        let link = app.buttons["labLink"]
        for _ in 0..<10 where !link.exists || !link.isHittable { app.swipeUp() }
        XCTAssertTrue(link.waitForExistence(timeout: 5), "no Debug > Lab entry in Settings")
        link.tap()
        let first = app.descendants(matching: .any)["lab.speaker"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        screenshot(app, "lab-top")
        var shots = 0
        for check in Self.checks {
            let row = app.descendants(matching: .any)["lab.\(check)"].firstMatch
            var swipes = 0
            while !row.exists && swipes < 20 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(row.exists, "Watch Lab does not list \(check)")
            if swipes > 0 && shots < 4 {
                shots += 1
                screenshot(app, "lab-\(shots)")
            }
        }
        // A Watch check opens its own screen with an instruction and a result line.
        for _ in 0..<25 where !first.isHittable { app.swipeDown() }
        first.tap()
        XCTAssertTrue(app.buttons["Play test"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["not measured"].exists)
        screenshot(app, "lab-speaker")
    }
}
