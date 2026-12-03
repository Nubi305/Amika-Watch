// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The design pass on the Watch (docs/DESIGN.md, spec 19.5: 40 mm-class and Ultra). CI runs this on both sizes;
/// screenshot names carry the screen width in points so the two runs can be told apart.
/// One launch, like TalkUITests: relaunching the watchOS simulator app between tests was flaky on CI.
final class DesignUITests: XCTestCase {
    /// Apple's accessibility audit (XCUIApplication.performAccessibilityAudit, watchOS 10+) on each screen.
    /// Every issue is printed with its element so the CI log says what to fix.
    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print("AUDIT-WATCH [\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' frame=\(element?.frame ?? .zero) | \(issue.detailedDescription)")
            return false
        }
    }

    /// Scrolls Settings until the element is on screen. Run 46986745974: on the Ultra eight centre swipes never reached
    /// the "Amika at :00" row (a swipe that starts on a control, such as the volume Slider, can move the control
    /// instead of the list); run 47005188688: on the 40 mm Watch the press-then-drag fallback never reached it either,
    /// most likely (not confirmed) because a press landed on the "Always Listening" row just above it and opened that
    /// screen. So: plain swipes first (they reached the row on the 40 mm before), press-then-drags near the leading edge
    /// only as a fallback, and back to Settings whenever a drag left it.
    /// Lead run 47019368397 (Ultra): the swipes flung past the row to the bottom of the list (Version, Lab), where the
    /// lazy List no longer had it. So the Digital Crown in small steps first (CrownScroll); the swipes are the fallback.
    /// Run 47035232161 (Ultra): the Crown did not reach the row either, and the line that reported it read the
    /// missing row's identifier, which threw ("Failed to get matching snapshot") before any fallback ran. So the report
    /// names the row from the caller and says which Settings rows were on screen, and the fallback is short drags near
    /// the leading edge (a fifth of the screen, a check after each: no fling), down then back up.
    private func scrollUntilHittable(_ element: XCUIElement, _ what: String, in app: XCUIApplication, drags: Int = 12) -> Bool {
        func ready() -> Bool { element.exists && element.isHittable }
        if CrownScroll.reach(element, steps: 30) { return true }
        print("WATCH-SCROLL the Crown did not reach \(what); Settings rows on screen: \(settingsRowsShown(app))")
        printHierarchy(app, "crown missed \(what)")
        for attempt in 0..<(drags * 3) where !ready() {
            let back = attempt >= drags  // the first `drags` go towards the end of the list, the rest back towards its top
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: back ? 0.45 : 0.65))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: back ? 0.65 : 0.45))
            from.press(forDuration: 0.05, thenDragTo: to)
            if !onSettings(app) {
                print("WATCH-SCROLL drag \(attempt) left Settings; going back")
                app.navigationBars.buttons.firstMatch.tap()
            }
        }
        if !ready() { print("WATCH-SCROLL the drags did not reach \(what); Settings rows on screen: \(settingsRowsShown(app))") }
        return ready()
    }

    /// The Settings rows in the tree now, by their text, for the log.
    private func settingsRowsShown(_ app: XCUIApplication) -> [String] {
        ["Hourly Time Voice", "Haptics", "Talk Mode", "iPhone", "Always Listening", "Amika at :00", "Version", "Lab"]
            .filter { app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", $0)).firstMatch.exists }
    }

    /// Whether Settings' list is the screen in front: at least one of its rows is on screen whatever the scroll.
    private func onSettings(_ app: XCUIApplication) -> Bool {
        let rows = ["voiceAtHourRow", "alwaysListeningRow", "labLink"].map { app.buttons[$0].firstMatch }
        let texts = ["Hourly Time Voice", "Hourly Digest", "Haptics", "Quiet Hours", "Manual Look", "Auto Look",
                     "Talk Mode", "Change settings in the Amika app on your iPhone."]
            .map { app.staticTexts[$0].firstMatch }
        return (rows + texts).contains { $0.exists } || app.sliders.firstMatch.exists
    }

    /// The UI hierarchy, one log line per line, so the CI log's grep keeps all of it.
    private func printHierarchy(_ app: XCUIApplication, _ why: String) {
        for line in app.debugDescription.split(separator: "\n") { print("WATCH-HIERARCHY [\(why)] \(line)") }
    }

    /// Lead's art-proof finding (run 46999081091): on the smallest Watch her mouth was below Home's first screen, so
    /// her lip-sync could not be seen. Her face's frame (the stage, eyes to chin plus the head-turn room; the UI-test
    /// probe "homeFaceFrame" in AmikaHomeView) must lie inside the screen before any scroll, on the 40 mm and the Ultra.
    private func assertFaceOnFirstScreen(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let face = app.descendants(matching: .any)["homeFaceFrame"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 10), "Home: her face's frame probe is missing", file: file, line: line)
        let screen = app.windows.firstMatch.frame
        let frame = face.frame
        print("WATCH-FACE screen=\(screen) face=\(frame) inside=\(screen.contains(frame)) sizing='\(face.value as? String ?? "")'")
        XCTAssertFalse(frame.isEmpty, "Home: her face's frame is empty", file: file, line: line)
        XCTAssertTrue(screen.contains(frame),
                      "Home: her face \(frame) is not wholly on the first screen \(screen)", file: file, line: line)
        // Lead runs 47008121945 and 47019368397: the probe was 84 pt (the 72 pt floor) on the Ultra too. A screen as
        // tall as the Ultra's (257 pt) has room for spec 4.1's 120 pt face under the time (stage 132 pt).
        if screen.height >= 240 {
            XCTAssertGreaterThanOrEqual(frame.height, 131, "Home: her face is shrunk on a \(screen.height) pt screen",
                                        file: file, line: line)
        }
    }

    func testEveryWatchScreen() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        let width = Int(app.windows.firstMatch.frame.width)
        func shot(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "watch\(width)-\(name)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        XCTAssertTrue(app.buttons["Talk, double-tap to talk to Amika"].firstMatch.waitForExistence(timeout: 10))
        shot("home-top")
        assertFaceOnFirstScreen(app)
        try audit(app, "home")
        // Swipe up on Home opens Settings when Home is already at its end (HomeRoutes, spec 19.2), which a taller
        // Watch can be from the start: only scroll when the bottom row isn't on screen yet.
        let settingsButton = app.buttons["Settings"].firstMatch
        // The crown, not a swipe: a swipe from mid-screen starts on her hold area, and a swipe at Home's end opens Settings.
        for _ in 0..<6 where !(settingsButton.exists && settingsButton.isHittable) {
            XCUIDevice.shared.rotateDigitalCrown(delta: 0.5)
        }
        shot("home-bottom")

        let digest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Digest'")).firstMatch
        XCTAssertTrue(digest.waitForExistence(timeout: 10), "missing Digest button")
        digest.tap()
        shot("digest")
        try audit(app, "digest")
        app.navigationBars.buttons.firstMatch.tap()

        for (label, name) in [("Look, double-tap to let Amika see", "look"), ("Settings", "settings")] {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 10), "missing \(label)")
            button.tap()
            shot(name)
            try audit(app, name)
            app.navigationBars.buttons.firstMatch.tap()
        }

        // Voice at :00 (docs/VOICE.md): Settings > Amika at :00, Start Companion Mode (no workout session in UI tests).
        app.buttons["Settings"].firstMatch.tap()
        let voiceRow = app.buttons["voiceAtHourRow"].firstMatch
        _ = voiceRow.waitForExistence(timeout: 5)
        if !scrollUntilHittable(voiceRow, "Amika at :00", in: app) {
            shot("settings-row-not-reached")
            printHierarchy(app, "voiceAtHourRow not reached, width \(width)")
        }
        XCTAssertTrue(voiceRow.exists, "missing Amika at :00 row")
        voiceRow.tap()
        let start = app.buttons["companionStartButton"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10), "missing Start Companion Mode")
        shot("voice-at-hour")
        try audit(app, "voice-at-hour")
        start.tap()
        XCTAssertTrue(app.buttons["companionStopButton"].firstMatch.waitForExistence(timeout: 10), "Companion Mode did not start")
        shot("voice-at-hour-running")
        try audit(app, "voice-at-hour-running")
        for _ in 0..<3 where !app.buttons["Talk, double-tap to talk to Amika"].firstMatch.exists {
            let back = app.navigationBars.buttons.firstMatch
            if back.exists { back.tap() } else { break }
        }

        app.buttons["Talk, double-tap to talk to Amika"].firstMatch.tap()
        XCTAssertTrue(app.buttons["talkButton"].waitForExistence(timeout: 10))
        shot("talk")
        try audit(app, "talk")
    }
}
