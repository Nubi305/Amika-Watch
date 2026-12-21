// Runs on the macOS CI runner (Compile's release-probe job); not compiled in the Linux container.
import XCTest

/// crash-hunt (docs/briefs/crash-hunt.md): the person's iPhone crashed when they texted her (TestFlight build 28). This
/// runs the real text path in a Release build on the simulator (`-AmikaProbeRealTurn`, ReleaseProbe.swift): her own
/// mind on a real small GGUF when the job gives one (`AMIKA_PROBE_MIND`, `AMIKA_PROBE_MIND_SHA`), else no mind;
/// the bundled crisis screen and voice as the job built them. Each case types a message right after launch, a long
/// one, an emoji-only one and one while she is still answering, and checks after each that the app is still running.
/// Every wait polls for its event, bounded at 600 s (R-97200). Each line it prints starts with "PROBE ". Her
/// checkup runs here too, on the same GGUF (testCheckupWithHerMind).
final class ReleaseProbeUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true  // one case's crash is reported; the next message still runs on a relaunch
    }

    private static let messages: [(name: String, text: String)] = [
        ("right-after-launch", "Hi Amika, how are you today?"),
        ("long", String(repeating: "I had a long day at work and I want to tell you all about it, from the morning bus to the late meeting. ", count: 18)),
        ("emoji-only", "😀🎉❤️👍🏽"),
        ("plain", "What should I cook tonight?"),
    ]

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func herLines(_ app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "chatHerLine")
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        guard app.state == .runningForeground else { return }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Polls until `done` or 600 s (R-97200); false when the app stopped running meanwhile.
    private func poll(_ app: XCUIApplication, until done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if app.state != .runningForeground { return false }
            if done() { return true }
            Thread.sleep(forTimeInterval: 0.5)
        }
        return app.state == .runningForeground
    }

    private func alive(_ app: XCUIApplication, _ case_: String, _ step: String) -> Bool {
        let running = app.state == .runningForeground
        print("PROBE \(case_) \(step): app \(running ? "running" : "NOT RUNNING (state \(app.state.rawValue))")")
        XCTAssertTrue(running, "\(case_): the app stopped after \(step)")
        return running
    }

    private func send(_ app: XCUIApplication, _ text: String) -> Bool {
        let input = element(app, "chatInput")
        guard input.waitForExistence(timeout: 60) else { return false }
        input.tap()
        input.typeText(text)
        let send = element(app, "chatSend")
        guard send.waitForExistence(timeout: 30) else { return false }
        send.tap()
        return true
    }

    /// One case: launch with `arguments`, then each message, the last two sent back to back (one while she answers).
    private func run(_ case_: String, _ extra: [String]) {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaProbeRealTurn"] + extra
        app.launch()
        guard alive(app, case_, "launch") else { return }
        app.tabBars.buttons["Chat"].tap()
        for (i, message) in Self.messages.enumerated() {
            let before = herLines(app).count
            guard send(app, message.text) else {
                XCTFail("\(case_): could not send \(message.name)")
                _ = alive(app, case_, "send \(message.name)")
                return
            }
            if i == Self.messages.count - 1 {
                // One while she is still answering: sent at once behind the last, it waits in the queue.
                guard send(app, "And one more thing while you answer.") else { XCTFail("\(case_): second send"); return }
            }
            let answered = poll(app) { herLines(app).count > before && !element(app, "chatStop").exists }
            guard alive(app, case_, message.name) else {
                screenshot(app, "probe-\(case_)-\(message.name)-dead")
                return
            }
            let last = herLines(app).allElementsBoundByIndex.last?.label ?? "(none)"
            print("PROBE \(case_) \(message.name): answered=\(answered) her-lines=\(herLines(app).count) last=\(last.prefix(160))")
            XCTAssertTrue(answered, "\(case_): no line from her for \(message.name) and no end of the turn within 600 s")
        }
        // The queued message is answered too.
        _ = poll(app) { !element(app, "chatStop").exists && !element(app, "queueSendNow").exists }
        _ = alive(app, case_, "queue drained")
        screenshot(app, "probe-\(case_)-end")
    }

    private var mindArguments: [String]? {
        let env = ProcessInfo.processInfo.environment
        guard let path = env["AMIKA_PROBE_MIND"], let sha = env["AMIKA_PROBE_MIND_SHA"], !path.isEmpty, !sha.isEmpty else { return nil }
        return ["-AmikaProbeMind", path, sha]
    }

    /// review-63 item 4: her checkup (Settings > About > Run her checkup) on the probe's real small GGUF, so her
    /// mind's checkup path runs once in a Release build before anyone's iPhone. Each report line is printed as
    /// "PROBE CHECKUP ..."; the mind lines must hold numbers (the bars are the iPhone's: a tiny model may miss them).
    func testCheckupWithHerMind() throws {
        guard let mind = mindArguments else { throw XCTSkip("no AMIKA_PROBE_MIND from the job") }
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaProbeRealTurn"] + mind
        app.launch()
        guard alive(app, "checkup", "launch") else { return }
        SettingsNav.open(.about, in: app)
        let link = element(app, "checkupLink")
        for _ in 0..<16 where !(link.exists && link.isHittable) { app.swipeUp() }
        guard link.waitForExistence(timeout: 30) else { XCTFail("checkup: no Run her checkup in Settings > About"); return }
        link.tap()
        let run = element(app, "checkupRun")
        guard run.waitForExistence(timeout: 30) else { XCTFail("checkup: the screen did not open"); return }
        run.tap()
        let report = element(app, "checkupReport")
        let ended = poll(app) { report.exists && report.label.contains("summary:") }
        guard alive(app, "checkup", "run") else { screenshot(app, "probe-checkup-dead"); return }
        XCTAssertTrue(ended, "checkup: no report within 600 s")
        let text = report.label
        for line in text.split(separator: "\n") { print("PROBE CHECKUP \(line)") }
        let lines = text.split(separator: "\n").map(String.init)
        for check in ["mind load:", "mind first token #1:", "mind tokens per second #1:"] {
            let line = lines.first { $0.hasPrefix(check) } ?? "(missing)"
            XCTAssertFalse(line.contains(": -"), "checkup: her mind did not run on the probe's GGUF: \(line)")
        }
        XCTAssertTrue(text.contains("errors caught: 0"), text)
        screenshot(app, "probe-checkup-end")
    }

    func testTextWithHerMind() throws {
        guard let mind = mindArguments else { throw XCTSkip("no AMIKA_PROBE_MIND from the job") }
        run("mind", mind)
    }

    func testTextWithNoMind() {
        run("no-mind", [])
    }

    func testTextWithHerMindAndFullBodyPack() throws {
        guard let mind = mindArguments else { throw XCTSkip("no AMIKA_PROBE_MIND from the job") }
        run("mind-fullbody", mind + ["-amika.fullBody.enabled", "YES", "-AmikaUITestFullBodyPack"])
    }

    func testTextWithNoMindAndFullBodyPack() {
        run("no-mind-fullbody", ["-amika.fullBody.enabled", "YES", "-AmikaUITestFullBodyPack"])
    }
}
