// Runs on the macOS runner (.github/workflows/stability.yml, job product-bar); not compiled in the Linux container.
import XCTest

/// The product bar's voice journey (the lead's bar, D-27810; .github/scripts/storm_bar.py judges its lines): Chat's
/// Talk on the Release app, a made-up spoken line in, her reply out, and her first sound as the app itself measures it
/// (Settings > About & Debug > Lab: her two minds, BrainLab: "9.4 s to her first sound", from the end of his words).
/// The words come from macOS `say` (no one's voice, D-009), played by .github/scripts/storm_voice.sh into a loopback
/// audio device the simulator records from, again and again while this case runs. The microphone is granted with
/// simctl; any other alert iOS shows (speech recognition) is answered Allow. Every wait polls for its event, bounded
/// at 600 s (R-97200). Lines: `STORM-BAR voice ...`.
final class StormVoiceUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }

    /// What storm_voice.sh says (the same words; test_storm_scripts.py checks both).
    static let clipWords = "Hi Amika. What should I cook tonight?"

    override func setUpWithError() throws {
        continueAfterFailure = true
        try StormRealPathUITests.onlyInStability(env)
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

    /// The tab the bar says is open, whether Home's field is on screen, and how many alerts lie over the app: for the log.
    private static func openTab(_ app: XCUIApplication) -> String {
        let open = app.tabBars.buttons.allElementsBoundByIndex.filter { $0.isSelected }.map { $0.label }.joined(separator: ",")
        let home = app.descendants(matching: .any).matching(identifier: "homeInput").firstMatch.exists
        let alerts = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.count
        return "tab=\"\(open.isEmpty ? "none" : open)\" home-field=\(home) alerts=\(alerts)"
    }

    func testTalkTurnToHerFirstSound() {
        let app = XCUIApplication()  // the app as the person's iPhone runs it (STORM_APP_ARGS: the stage log only)
        app.launchArguments += StormRealPathUITests.appArguments(env)
        app.launchEnvironment.merge(StormRealPathUITests.appEnvironment(env)) { _, new in new }
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launch()
        let any = app.descendants(matching: .any)
        let stop = any.matching(identifier: "chatStop").firstMatch
        var started = Date()
        var heardMs = -1
        var replyMs = -1
        var heard = ""
        var herMind = false
        var firstSound = "none"
        /// iOS's own alert (speech recognition), answered Allow; false so the poll goes on.
        func answerAlert() -> Bool {
            let alert = springboard.alerts.firstMatch
            guard alert.exists else { return false }
            let allow = ["Allow", "OK"].map { alert.buttons[$0] }.first { $0.exists }
            if let allow { allow.tap() } else { alert.buttons.allElementsBoundByIndex.last?.tap() }
            print("STORM-BAR voice alert answered")
            return false
        }
        func end(_ reason: String?) {
            if let reason {
                print("STORM-BAR voice stuck reason=\(reason) \(StormRealPathUITests.screenState(app))")
                let attachment = XCTAttachment(screenshot: app.screenshot())
                attachment.name = "storm-bar-voice-stuck"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
            print("STORM-BAR voice end heard=\(heardMs >= 0) heard-ms=\(heardMs) reply=\(replyMs >= 0) reply-ms=\(replyMs) "
                  + "her-mind=\(herMind) first-sound=\"\(firstSound)\" alive=\(app.state != .notRunning)")
        }
        guard poll(app, until: { app.tabBars.buttons["Chat"].exists }) else { return end("no-chat-tab") }
        Tabs.open("Chat", in: app)
        let talk = any.matching(identifier: "chatTalk").firstMatch
        // Which tab is really open, and Chat tapped again only while it is not the one (run 51451951316 waited 600 s on a
        // screen with no field and could not say which). A person taps once: judge_voice counts a second tap as a fault.
        let chatTab = app.tabBars.buttons["Chat"]
        var chatTaps = 1
        var tapped = Date()
        guard poll(app, until: {
            if talk.exists && talk.isHittable { return true }
            if Date().timeIntervalSince(tapped) > 60, chatTab.exists, chatTab.isHittable, !chatTab.isSelected {
                print("STORM-BAR voice chat not open: \(Self.openTab(app))")
                chatTab.tap()
                chatTaps += 1
                tapped = Date()
            }
            return false
        }) else {
            print("STORM-BAR voice chat taps=\(chatTaps) \(Self.openTab(app))")
            return end("no-talk-button")
        }
        print("STORM-BAR voice chat taps=\(chatTaps) \(Self.openTab(app))")
        // The newest line, not a count: Chat's list is lazy (StormChat).
        func hisNewest() -> String { StormChat.now(app).his }
        let hisBefore = hisNewest()
        let answer = StormRealPathUITests.Answer(app)
        // What Talk says while it waits (Listening, thinking, an error), each time it changes, so a turn that never
        // heard him shows whether the microphone ever opened.
        let status = any.matching(identifier: "chatStatus").firstMatch
        var lastStatus = "-"
        var thinkingAt: Date?
        var speakingMs = -1
        func noteStatus() {
            let now = status.exists ? StormRealPathUITests.short(status.label, 60) : "none"
            guard now != lastStatus else { return }
            lastStatus = now
            if now.hasPrefix("Amika is thinking"), thinkingAt == nil { thinkingAt = Date() }
            if now.hasPrefix("Amika is speaking"), speakingMs < 0, let thinkingAt {
                speakingMs = Int(Date().timeIntervalSince(thinkingAt) * 1000)
            }
            print("STORM-BAR voice status=\"\(now)\" stop=\(stop.exists) ms=\(Int(Date().timeIntervalSince(started) * 1000))")
        }
        // The simulator's own clock: from 23:00 to 07:00 (her quiet hours) she writes and does not speak.
        print("STORM-BAR voice clock hour=\(Calendar.current.component(.hour, from: Date()))")
        started = Date()
        talk.tap()
        print("STORM-BAR voice talk tapped; the loop says \"\(Self.clipWords)\"")

        // His words heard: a new line of his (the transcript), or her reply already.
        guard poll(app, until: {
            noteStatus()
            return answerAlert() || hisNewest() != hisBefore || answer.came(app)
        }) else { return end("nothing-heard-within-600-s") }
        heardMs = Int(Date().timeIntervalSince(started) * 1000)
        heard = hisNewest() != hisBefore ? hisNewest() : ""
        print("STORM-BAR voice heard ms=\(heardMs) words=\"\(StormRealPathUITests.short(heard, 80))\"")

        // Her reply, whole: a new line of hers and no Stop.
        guard poll(app, until: { noteStatus(); return answer.came(app) && !stop.exists }) else {
            return end("no-reply-within-600-s")
        }
        replyMs = Int(Date().timeIntervalSince(started) * 1000)
        herMind = StormRealPathUITests.newestIsHerMinds(app)
        print("STORM-BAR voice reply ms=\(replyMs) \(StormRealPathUITests.newestLine(app))")

        // Her first sound as the app measured it: the newest Lab turn row (newest first), "8.1 s to her first word,
        // 9.4 s to her first sound" or "..., no voice". Only turn rows say "to her first word": the page's own
        // explanation also says "no voice" and must not be read as a row.
        SettingsNav.open(.about, in: app)
        let lab = app.buttons["brainLabLink"].firstMatch
        Reach.element(lab, in: app)
        guard lab.exists else { return end("no-lab-row") }
        lab.tap()
        let row = any.matching(NSPredicate(format: "label CONTAINS 'to her first word'")).firstMatch
        if poll(app, until: { row.exists || app.navigationBars["Her two minds"].exists }), row.exists {
            firstSound = StormRealPathUITests.short(row.label, 80)
        } else {
            firstSound = "not measured yet"
        }
        print("STORM-BAR voice lab first-sound=\"\(firstSound)\"")
        // Lab times her own voice only (PhoneBrain's first chunk of it). This job puts her mind on the iPhone and not
        // her voice, so she speaks with the system's and Lab says "no voice": then the state line's change says when.
        print("STORM-BAR voice speaking-after-thinking-ms=\(speakingMs)")
        end(nil)
        XCTAssertTrue(herMind, "her mind did not answer the spoken turn")
    }
}
