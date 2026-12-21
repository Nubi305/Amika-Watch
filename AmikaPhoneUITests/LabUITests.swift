// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Amika Lab (docs/LAB.md): Settings > About > Developer > Lab lists every check of both devices, each "not measured" until run.
final class PhoneLabUITests: XCTestCase {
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

    private func openLab() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-amika.developerTools", "YES"]  // About > Developer's switch on for this launch (DeveloperTools.swift)
        app.launch()
        SettingsNav.open(.about, in: app)
        let link = app.buttons["labLink"]
        for _ in 0..<8 where !link.isHittable { app.swipeUp() }
        XCTAssertTrue(link.waitForExistence(timeout: 5), "no About > Developer > Lab entry in Settings")
        link.tap()
        XCTAssertTrue(app.staticTexts["labHeadline"].waitForExistence(timeout: 5))
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testLabListsEveryCheckNotMeasured() {
        let app = openLab()
        XCTAssertTrue(app.staticTexts["labHeadline"].label.hasPrefix("0 of \(Self.checks.count) measured"))
        screenshot(app, "lab-top")
        var page = 0
        for check in Self.checks {
            // Each row is one Text (PhoneLabView.rowText); a typed query, not descendants(.any), which timed out on CI.
            let row = app.staticTexts["lab.\(check)"].firstMatch
            var swipes = 0
            while !row.exists && swipes < 12 {
                app.swipeUp()
                swipes += 1
                page += 1
                if page % 3 == 0 { screenshot(app, "lab-\(page)") }
            }
            XCTAssertTrue(row.exists, "Lab does not list \(check)")
            XCTAssertTrue(row.label.contains("not measured"), "\(check) shows a number before any run: \(row.label)")
        }
        screenshot(app, "lab-bottom")
    }

    /// The false-wake comparison (wake_false_analyzer / wake_false_sfspeech) starts and stops from the Lab.
    func testWakeComparisonStartsAndStops() {
        let app = openLab()
        let start = app.buttons["Start comparing"], stop = app.buttons["Stop comparing"]
        for _ in 0..<12 where !start.exists && !stop.exists { app.swipeUp() }
        if stop.exists { stop.tap() }  // left running by an earlier run on this simulator
        XCTAssertTrue(start.waitForExistence(timeout: 5), "no Start comparing in the Lab")
        start.tap()
        XCTAssertTrue(stop.waitForExistence(timeout: 5), "Start comparing did not start the comparison")
        XCTAssertTrue(app.staticTexts["lab.wakeTally"].label.hasPrefix("0 snippets"))
        stop.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
    }

    func testLabPassesTheAccessibilityAudit() throws {
        let app = openLab()
        // Lab hides the tab bar (LabView), so this is .zero and the under-the-bar rule never applies.
        let tabBar = AuditRules.tabBarFrame(app)
        let bar = app.navigationBars["Lab"].firstMatch
        XCTAssertTrue(bar.exists, "the Lab has its navigation bar")
        let barBefore = bar.frame
        // The steady audit (AuditRules.steadyAudit): through its own failures, so an element-less issue (three in CI
        // run 47172303568) still gets the on-screen list and a full-resolution shot; run again if the content moved.
        let audited = Result { try AuditRules.steadyAudit(app, prefix: "AUDIT", screen: "Lab", tabBar: tabBar, in: self,
                                                          evidence: "lab") }
        // An inline title: the audit's own scrolling collapsed the large one in lead run 47537418155, every row moved
        // 52 pt mid-audit and three failed contrast. The bar keeps its frame through the audit.
        print("AUDIT Lab navigation bar before=\(barBefore) after=\(bar.frame)")
        XCTAssertEqual(bar.frame.height, barBefore.height, accuracy: 1, "the Lab's title bar changed height during the audit")
        _ = try audited.get()
    }
}
