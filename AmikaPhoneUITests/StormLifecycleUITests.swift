// Runs on the macOS runner (.github/workflows/stability.yml, job lifecycle); not compiled in the Linux container.
import XCTest

/// crash-storm (docs/briefs/crash-storm.md, item 4): lifecycle chaos on the Release app, her mind seeded on a small
/// real GGUF. What the simulator can do is done; what it cannot is said on a `STORM-NOT-RUN` line with why (R-002).
/// - killed and launched again 20 times in a row: no crash loop, Chat is reached each time;
/// - killed mid-reply 5 times, and her next turn after each still answers;
/// - Delete All mid-reply;
/// - background and back mid-reply is in StormRealPathUITests.
/// Every wait polls for its event, bounded at 600 s (R-97200). Lines: `STORM-LIFE case n result`, and `STORM-STUCK`
/// with what Chat showed when a turn did not end. XCTest runs the cases in name order, so the names put the bounded
/// ones first: run 50712293298 spent its 45 minutes on two stuck turns and never ran the 20 relaunches.
final class StormLifecycleUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }

    override func setUpWithError() throws {
        continueAfterFailure = true
        try StormRealPathUITests.onlyInStability(env)
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func herLines(_ app: XCUIApplication) -> Int {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Amika: ' AND identifier != 'streamingDraft'")).count
    }

    @discardableResult
    private func poll(_ app: XCUIApplication, until done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if app.state == .notRunning { return false }
            if app.state == .runningForeground, done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    private func launchToChat(_ app: XCUIApplication) -> Bool {
        app.launchEnvironment.merge(StormRealPathUITests.appEnvironment(env)) { _, new in new }
        app.launch()
        guard poll(app, until: { app.tabBars.buttons["Chat"].exists }) else { return false }
        Tabs.open("Chat", in: app)
        return poll(app) { self.element(app, "chatInput").exists }
    }

    private func send(_ app: XCUIApplication, _ text: String) -> Bool {
        let input = element(app, "chatInput")
        guard poll(app, until: { input.exists && input.isHittable }) else { return false }
        input.tap()
        input.typeText(text)
        let send = element(app, "chatSend")
        guard poll(app, until: { send.exists && send.isHittable }) else { return false }
        send.tap()
        return true
    }

    /// Her mind answers a turn: a new line from her, nothing still streaming, and one more "on iPhone" line. A fixed
    /// line ("I can't answer just now") is a line from her but not her mind's (Fable review: run 50746107326 passed
    /// three kills on fixed lines while real-path printed mind=0).
    private func answers(_ app: XCUIApplication, _ text: String) -> Bool {
        let before = StormRealPathUITests.mindCounts(app)
        guard send(app, text) else { return false }
        let ended = poll(app) { self.herLines(app) > before.her && !self.element(app, "chatStop").exists }
        let mind = StormRealPathUITests.mindCounts(app).mind > before.mind
        if ended && !mind { print("STORM-NOT-HER-MIND lifecycle: her reply had no 'on iPhone' badge") }
        return ended && mind
    }

    func testRelaunchTwentyTimes() {
        let app = XCUIApplication()
        var failures = 0
        for n in 1...20 {
            let reached = launchToChat(app)
            RunLoop.current.run(until: Date().addingTimeInterval(2))
            let alive = app.state == .runningForeground
            print("STORM-LIFE relaunch \(n) reached-chat=\(reached) alive-after-2s=\(alive)")
            if !(reached && alive) { failures += 1 }
            app.terminate()
        }
        XCTAssertEqual(failures, 0, "\(failures) of 20 launches did not reach Chat alive")
    }

    func testWhenKilledMidReplySheAnswersAgain() {
        let app = XCUIApplication()
        var failures = 0
        for n in 1...5 {
            let before = launchToChat(app) ? herLines(app) : -1
            guard before >= 0, send(app, "Tell me about your day, slowly.") else { failures += 1; continue }
            // Her reply under way (Stop) or already there: a fixed line comes at once with no Stop (run 50746107326
            // waited 600 s for a Stop that never came, twice).
            _ = poll(app) { self.element(app, "chatStop").exists || self.herLines(app) > before }
            // Mid-reply only when Stop was up at the kill; a whole line already there is said, not called mid-reply.
            let stopSeen = element(app, "chatStop").exists
            print("STORM-LIFE kill-at \(n) stop-seen=\(stopSeen)")
            app.terminate()
            let reached = launchToChat(app)
            let answered = reached && answers(app, "Hi again")
            print("STORM-LIFE killed-mid-reply \(n) relaunched=\(reached) next-turn-answered=\(answered) alive=\(app.state != .notRunning)")
            if !answered {
                failures += 1
                print("STORM-STUCK killed-mid-reply \(n): \(StormRealPathUITests.screenState(app))")
                // One turn that never ends is the finding; four more would spend the job's time on it.
                print("STORM-LIFE killed-mid-reply stopped after relaunch \(n): her next turn did not end")
                app.terminate()
                break
            }
            app.terminate()
        }
        XCTAssertEqual(failures, 0, "\(failures) of 5 relaunches after a kill mid-reply did not answer")
    }

    func testDeleteAllMidReply() {
        let app = XCUIApplication()
        XCTAssertTrue(launchToChat(app), "Chat not reached")
        // Sent from Home, not Chat: in Chat the keyboard stays over the tab bar and dragging the conversation does not
        // put it away (run 50728283292: "keyboard=true" after the drag, no Settings tab). Home's stage puts it away
        // when dragged (scrollDismissesKeyboard), as a person would before going to Settings mid-reply.
        Tabs.open("Amika", in: app)
        let input = element(app, "homeInput")
        guard poll(app, until: { input.exists && input.isHittable }) else { return XCTFail("no message field on Home") }
        input.tap()
        input.typeText("Write me a long poem about the sea.")
        let send = element(app, "homeSend")
        guard poll(app, until: { send.exists && send.isHittable }) else {
            // Run 50746107326: no Send 600 s after typing on Home; what the field held says whether the words went in.
            let typed = (input.value as? String) ?? ""
            print("STORM-LIFE delete-all-mid-reply not-reached: no Send on Home; field=\"\(StormRealPathUITests.short(typed, 30))\" keyboard=\(app.keyboards.count > 0)")
            return XCTFail("no Send on Home")
        }
        send.tap()
        let settingsTab = app.tabBars.buttons["Settings"]
        if app.keyboards.count > 0 { app.scrollViews.firstMatch.swipeDown() }
        KeyboardTip.dismiss(app)
        // XCTest waits for the drag's animation to end, so this reads the state after it; no wait is added here.
        guard app.keyboards.count == 0 || (settingsTab.exists && settingsTab.isHittable) else {
            print("STORM-LIFE delete-all-mid-reply not-reached: the Settings tab stayed under the keyboard on Home; \(StormRealPathUITests.screenState(app))")
            return XCTFail("the Settings tab stayed under the keyboard on Home")
        }
        SettingsNav.open(.privacy, in: app)
        let button = app.buttons["deleteAllButton"]
        var swipes = 0
        while !(button.exists && button.isHittable) && swipes < 10 { app.swipeUp(); swipes += 1 }
        guard button.exists && button.isHittable else {
            print("STORM-LIFE delete-all-mid-reply not-reached: no Delete All button; \(StormRealPathUITests.screenState(app))")
            return XCTFail("Delete All not reached")
        }
        button.tap()
        let alert = app.alerts["Delete All My Amika Data?"]
        guard poll(app, until: { alert.exists }) else { return XCTFail("no Delete All alert") }
        // The alert's field has the focus when it shows; tapping it lost the field once (DeleteAllUITests, run 47172303568).
        let field = alert.textFields.firstMatch
        guard poll(app, until: { field.exists }) else { return XCTFail("no field in the Delete All alert") }
        field.typeText("DELETE")
        alert.buttons["Delete"].tap()
        // Stop seen at the Delete tap is not knowable from Settings (Stop lives in Chat); the line says so.
        print("STORM-LIFE delete-all-mid-reply tapped (Stop not visible from Settings: mid-reply not confirmed)")
        let finished = poll(app) {
            let button = app.buttons["deleteAllButton"]
            return !self.element(app, "deleteAllBusy").exists && (!button.exists || button.isEnabled)
        }
        XCTAssertTrue(finished, "Delete All was still busy after 600 s")
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        let alive = app.state != .notRunning
        print("STORM-LIFE delete-all-mid-reply alive=\(alive) finished=\(finished)")
        XCTAssertTrue(alive, "the app stopped during Delete All mid-reply")
    }

    func testCannotDoInTheSimulator() {
        for (what, why) in [
            ("airplane-mode", "the iOS Simulator has no airplane mode; it shares the Mac's network"),
            ("low-power", "Low Power Mode cannot be set in the iOS Simulator"),
            ("thermal-pressure", "the simulator's thermal state cannot be raised"),
            ("download-cut-and-resume", "her mind's real download is 2.5 GB; ModelFetcher's cut and resume are unit-tested in AmikaCore"),
            ("art-pack-import-mid-reply", "not built yet: needs a made-up pack and the Files import sheet"),
            ("mac-paired-unpaired", "needs a Bridge on the runner (art-proof's first-evening job has one); not built here yet"),
        ] {
            print("STORM-NOT-RUN \(what): \(why)")
        }
    }
}
