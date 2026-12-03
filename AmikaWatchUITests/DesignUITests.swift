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

    /// Scrolls a list until the element is on screen. On the Ultra (CI run 46986745974) eight centre swipes never
    /// reached Settings' "Amika at :00" row, while the 40 mm Watch got there: a swipe that starts on a control
    /// (Settings has a volume Slider) can move the control instead of the list. So the drags alternate between the
    /// centre and a column near the leading edge, top to bottom of the list.
    private func scrollUntilHittable(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 12) -> Bool {
        for attempt in 0..<tries where !(element.exists && element.isHittable) {
            let column = attempt.isMultiple(of: 2) ? 0.5 : 0.12
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: column, dy: 0.85))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: column, dy: 0.2))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
        return element.exists && element.isHittable
    }

    /// Lead's art-proof finding (run 46999081091): on the smallest Watch her mouth was below Home's first screen, so
    /// her lip-sync could not be seen. Her face's frame (the stage, eyes to chin plus the head-turn room; the UI-test
    /// probe "homeFaceFrame" in AmikaHomeView) must lie inside the screen before any scroll, on the 40 mm and the Ultra.
    private func assertFaceOnFirstScreen(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let face = app.descendants(matching: .any)["homeFaceFrame"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 10), "Home: her face's frame probe is missing", file: file, line: line)
        let screen = app.windows.firstMatch.frame
        let frame = face.frame
        print("WATCH-FACE screen=\(screen) face=\(frame) inside=\(screen.contains(frame))")
        XCTAssertFalse(frame.isEmpty, "Home: her face's frame is empty", file: file, line: line)
        XCTAssertTrue(screen.contains(frame),
                      "Home: her face \(frame) is not wholly on the first screen \(screen)", file: file, line: line)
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
        if !(settingsButton.exists && settingsButton.isHittable) { app.swipeUp() }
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
        if !scrollUntilHittable(voiceRow, in: app) {
            shot("settings-row-not-reached")
            print("WATCH-HIERARCHY [voiceAtHourRow not reached, width \(width)]\n\(app.debugDescription)")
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
