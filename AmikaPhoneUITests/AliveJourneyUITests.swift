// Runs on the macOS runner: Compile's probe (Debug), and crash-storm's stability.yml (Release) once it lists the class;
// not compiled in the Linux container.
import XCTest

/// The "she's alive" journey for crash-storm's product bar (docs/briefs/alive-phone.md, Tests): the person opens the
/// app and she is alive on Home, and nothing in it crashes or hangs. Only what a Release build shows is read (no DEBUG
/// probe): her picture, where her figure is, Home's bubble and the card. Each step prints `STORM-ALIVE <step> ok|FAIL
/// <seconds>`; a hang over 8 s after a touch fails. The placeholder glow only (no pack, D-009); the hour is fixed (R-024).
/// Every wait polls for its event, bounded at 600 s (R-97200). The journey stops at its first failed step, so one
/// failure costs one bound, not the whole probe's time (Compile 50754029314 lost its other classes that way).
///
/// 1. Home appears and her picture changes within 10 s.  2. She greets them.  3. She walks out along her band and comes
/// back.  4. A tap and a second tap: she answers, the app stays up.  5. Background and back five times.  6. The
/// "import her art" card shows (no pack), and Not Now ends it.  7. Last, a long press (it may start hold-to-talk and
/// its permission prompts, which an interruption monitor answers): the app stays up.
final class AliveJourneyUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// Polls until `done`, bounded at `bound` (at most 600 s); false if the app stopped running.
    private func poll(_ app: XCUIApplication, bound: TimeInterval = 600, _ done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < min(bound, 600) {
            if app.state == .notRunning { return false }
            if app.state == .runningForeground, done() { return true }
            Thread.sleep(forTimeInterval: 0.2)
        }
        return false
    }

    /// Prints and asserts the step; false ends the journey.
    @discardableResult
    private func report(_ step: String, _ ok: Bool, since started: Date) -> Bool {
        print("STORM-ALIVE \(step) \(ok ? "ok" : "FAIL") \(String(format: "%.1f", Date().timeIntervalSince(started)))")
        XCTAssertTrue(ok, "she's alive: \(step)")
        return ok
    }

    /// A picture of the screen where a step failed (Compile prints attachments into the log).
    private func failed(_ app: XCUIApplication, _ step: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "shes-alive-failed-\(step)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testShesAlive() throws {
        // A permission prompt (the microphone, speech) is answered so the journey goes on.
        addUIInterruptionMonitor(withDescription: "permission") { alert in
            for title in ["Allow", "OK", "Allow While Using App"] where alert.buttons[title].exists {
                alert.buttons[title].tap()
                return true
            }
            return false
        }
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaWander", "-AmikaGreet", "-AmikaArtCard", "-amika.artCard.done", "NO",
                               "-AmikaPetState", "idle", "-AmikaHour", "14"]
        app.launch()
        let face = element(app, "amikaFace")

        // 1. Home, and her picture changes within 10 s of it.
        var started = Date()
        let home = poll(app) { face.exists }
        report("home", home, since: started)
        guard home else { return }
        started = Date()
        let first = face.screenshot().pngRepresentation
        let moved = poll(app) { face.screenshot().pngRepresentation != first }
        guard report("frames-change", moved && Date().timeIntervalSince(started) <= 10, since: started) else {
            return failed(app, "frames-change")
        }

        // 2. She greets them: the bubble leaves the empty Chat's prompt.
        started = Date()
        let bubble = element(app, "homeHerLine")
        guard report("greets", poll(app) { bubble.exists && !bubble.label.contains("Say Hi to Amika to start") },
                     since: started) else { return failed(app, "greets") }

        // 3. She walks out (her figure moves along her band) and comes back home.
        started = Date()
        let homeX = face.frame.midX
        guard report("walks-out", poll(app) { abs(face.frame.midX - homeX) > 20 }, since: started) else {
            return failed(app, "walks-out")
        }
        // Back: her figure stays still for 4 s (a pause out on her band is at most 3 s; at home she idles 25 s or
        // more). No probe in Release: she may have been mid-walk when Home appeared, so not compared with homeX.
        started = Date()
        var stillX = face.frame.midX
        var stillSince = Date()
        let settled = poll(app) {
            let x = face.frame.midX
            if abs(x - stillX) > 1 { stillX = x; stillSince = Date() }
            return Date().timeIntervalSince(stillSince) >= 4
        }
        guard report("comes-back", settled, since: started) else { return failed(app, "comes-back") }

        // 4. Touch: each answer comes back to a live app within 8 s (no hang).
        for step in ["tap", "tap-again"] {
            started = Date()
            face.tap()
            guard report(step, poll(app, bound: 8) { face.exists }, since: started) else { return failed(app, step) }
        }

        // 5. Background and back, five times: she is there each time.
        for round in 1...5 {
            started = Date()
            XCUIDevice.shared.press(.home)
            app.activate()
            let back = app.wait(for: .runningForeground, timeout: 600) && poll(app) { face.exists }
            guard report("background-\(round)", back, since: started) else { return failed(app, "background-\(round)") }
        }

        // 6. No pack: the card shows; Not Now ends it.
        started = Date()
        let card = element(app, "artCard")
        let shown = poll(app) { card.exists }
        report("art-card", shown, since: started)
        if shown {
            started = Date()
            element(app, "artCardDismiss").tap()
            report("art-card-dismissed", poll(app) { !card.exists }, since: started)
        }
        // 7. Last, a long press: she answers and the app stays up (a prompt it raises is answered by the monitor,
        // which runs on the next interaction with the app).
        started = Date()
        face.press(forDuration: 1.2)
        app.tap()
        report("long-press", poll(app, bound: 8) { app.state == .runningForeground }, since: started)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "shes-alive"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertEqual(app.state, .runningForeground, "the app is not up at the end of the journey")
    }
}
