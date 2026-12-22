// Runs on the macOS CI runner (Compile's release-probe job); not compiled in the Linux container.
import XCTest

/// crash-hunt (docs/briefs/crash-hunt.md): the person's iPhone crashed when they texted her (TestFlight build 28). This
/// runs the real text path in a Release build on the simulator (`-AmikaProbeRealTurn`, ReleaseProbe.swift): her own
/// mind on a real small GGUF when the job gives one (`AMIKA_PROBE_MIND`, `AMIKA_PROBE_MIND_SHA`), else no mind;
/// the bundled crisis screen and voice as the job built them. Each case types a message right after launch, a long
/// one, an emoji-only one and one while she is still answering, and checks after each that the app is still running.
/// Every wait polls for its event, bounded at 600 s (R-97200). Each line it prints starts with "PROBE ". Her
/// checkup runs here too, on the same GGUF (test2bCheckupWithHerMind).
final class ReleaseProbeUITests: XCTestCase {
    override func setUpWithError() throws {
        // Only Compile's release-probe job runs these (it sets AMIKA_PROBE): ci.yml's UI shards run every class not
        // listed as slow, and these take minutes in a Release build made for them (review, Fable).
        guard ProcessInfo.processInfo.environment["AMIKA_PROBE"] == "1" else { throw XCTSkip("the Release probe runs in Compile's release-probe job") }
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

    /// The chat lines on screen, top to bottom, from one snapshot of the app (a query then an index raced the list:
    /// probe 50703768283, "No matches found for Element at index 8"). Chat is a lazy list: a bubble scrolled off is
    /// not in the tree, so the last line on screen is read, not a count (probe 50685594947: 1 -> 1 after "long").
    private func linesOnScreen(_ app: XCUIApplication) -> [(id: String, label: String)] {
        // .snapshot() is main-actor isolated (Xcode 26); XCTest runs this on the main thread (SettingsNav's shape).
        MainActor.assumeIsolated { Self.linesOnMain(app) }
    }

    @MainActor
    private static func linesOnMain(_ app: XCUIApplication) -> [(id: String, label: String)] {
        guard let root = try? app.snapshot() else { return [] }
        var out: [(id: String, label: String)] = []
        var stack: [XCUIElementSnapshot] = [root]
        while let node = stack.popLast() {
            if node.identifier == "chatHerLine" || node.identifier == "chatHisLine" { out.append((node.identifier, node.label)) }
            stack.append(contentsOf: node.children.reversed())
        }
        return out
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        guard app.state == .runningForeground else { return }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Polls until `done` or 600 s (R-97200); false when it timed out or the app stopped running meanwhile.
    private func poll(_ app: XCUIApplication, until done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if app.state != .runningForeground { return false }
            if done() { return true }
            Thread.sleep(forTimeInterval: 0.5)
        }
        return false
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
        app.launchArguments = ["-AmikaUITest", "-AmikaProbeRealTurn", "-AmikaProbeCase", case_] + extra  // the stage log names the case
        app.launch()
        guard alive(app, case_, "launch") else { return }
        app.tabBars.buttons["Chat"].tap()
        for (i, message) in Self.messages.enumerated() {
            guard send(app, message.text) else {
                XCTFail("\(case_): could not send \(message.name)")
                _ = alive(app, case_, "send \(message.name)")
                return
            }
            if i == Self.messages.count - 1 {
                // One while she is still answering: sent at once behind the last, it waits in the queue.
                guard send(app, "And one more thing while you answer.") else { XCTFail("\(case_): second send"); return }
            }
            let sent = Date()
            let answered = poll(app) { !element(app, "chatStop").exists && linesOnScreen(app).last?.id == "chatHerLine" }
            guard alive(app, case_, message.name) else {
                screenshot(app, "probe-\(case_)-\(message.name)-dead")
                return
            }
            let lines = linesOnScreen(app)
            let last = lines.last.map { "\($0.id == "chatHerLine" ? "her" : "his"): \($0.label)" } ?? "(none)"
            print("PROBE \(case_) \(message.name): answered=\(answered) after=\(Int(Date().timeIntervalSince(sent)))s lines-on-screen=\(lines.count) last=\(last.prefix(160))")
            guard answered else {
                // What was still going: a Stop button is a turn still running (a spin), none is a turn that ended
                // with no line of hers.
                print("PROBE \(case_) \(message.name): NOT ANSWERED in 600 s; stop shown=\(element(app, "chatStop").exists) queued=\(element(app, "queueSendNow").exists)")
                screenshot(app, "probe-\(case_)-\(message.name)-unanswered")
                XCTFail("\(case_): no line from her for \(message.name) and no end of the turn within 600 s")
                return  // the next messages would only queue behind it; the job's time goes to the next case
            }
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
    /// Named to run after the quick no-mind cases (test1, test2) and before the mind cases' 600 s waits (test3, test4).
    func test2bCheckupWithHerMind() throws {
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

    // XCTest runs these in name order: the no-mind cases (about a minute each) first, so the job's 75 minutes
    // reach them before the mind cases' 600 s waits (Compile 50778812266 ran out inside no-mind).
    func test3TextWithHerMind() throws {
        guard let mind = mindArguments else { throw XCTSkip("no AMIKA_PROBE_MIND from the job") }
        run("mind", mind)
    }

    func test1TextWithNoMind() {
        run("no-mind", [])
    }

    func test4TextWithHerMindAndFullBodyPack() throws {
        guard let mind = mindArguments else { throw XCTSkip("no AMIKA_PROBE_MIND from the job") }
        run("mind-fullbody", mind + ["-amika.fullBody.enabled", "YES", "-AmikaUITestFullBodyPack"])
    }

    /// bar-fix (docs/briefs/bar-fix.md, step 3): the product bar's stop, new-message and background journeys with her
    /// mind. Her end of a turn is read from the last line on screen and Stop, never from a count of lines: Chat is a
    /// lazy list, so the count stands still once the screen is full (the bar's turns 6 and 7 waited 600 s on it).
    func test5StopANewMessageAndTheBackground() throws {
        guard let mind = mindArguments else { throw XCTSkip("no AMIKA_PROBE_MIND from the job") }
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaProbeRealTurn", "-AmikaProbeCase", "stop-background"] + mind
        app.launch()
        guard alive(app, "stop-background", "launch") else { return }
        app.tabBars.buttons["Chat"].tap()
        let stop = element(app, "chatStop")
        let draft = element(app, "streamingDraft")

        // Stop while her mind loads (the first message), while it reads the prompt (loaded by then), then once her words
        // come; a new message after each. The app's own times are STAGE stop-tapped, stop-shown and mind-done.
        for (name, next) in [("stop-before-a-word", "What should I cook tonight?"), ("stop-while-she-reads", "Which film should I watch?"),
                             ("stop-mid-reply", "Where should I walk tomorrow?")] {
            let early = name != "stop-mid-reply"
            var hadWords = false
            var tapped: Date?
            // Three tries: on a slow runner a reply can end between her first words and the tap (Compile 50963490338).
            for _ in 0..<(early ? 1 : 3) where tapped == nil {
                guard send(app, Self.messages[1].text) else { return XCTFail("\(name): could not send") }
                guard poll(app, until: { stop.exists && stop.isHittable }) else {
                    screenshot(app, "probe-\(name)-no-stop")
                    return XCTFail("\(name): no Stop to tap within 600 s")
                }
                // Its place, read now: a tap on the element itself looks it up again, seconds late.
                let frame = stop.frame
                let place = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY))
                if !early {
                    guard poll(app, until: { draft.exists || !stop.exists }) else {
                        screenshot(app, "probe-\(name)-no-words")
                        return XCTFail("\(name): no words from her within 600 s")
                    }
                    hadWords = draft.exists
                    guard hadWords else { continue }  // the reply had ended already: ask again
                }
                place.tap()
                tapped = Date()
            }
            guard let tapped else { return XCTFail("\(name): not measured, three replies ended before the tap") }
            let ended = poll(app) { !stop.exists && !draft.exists }
            print(String(format: "PROBE \(name): ended=\(ended) after=%.1fs words-before-stop=\(hadWords)", Date().timeIntervalSince(tapped)))
            XCTAssertTrue(ended, "\(name): Stop did not end her reply")
            let last = linesOnScreen(app).last
            XCTAssertFalse(last?.id == "chatHerLine" && Self.fixedLine(last?.label), "\(name): a Stop is not a failure to answer")
            answers(app, "\(name)-then-a-new-message", text: next)
        }

        // Home and back while she answers: her reply goes on or ends honestly, never a turn with no end.
        guard send(app, "How was your day?") else { return XCTFail("background: could not send") }
        guard poll(app, until: { stop.exists }) else { return XCTFail("background: she never began within 600 s") }
        XCUIDevice.shared.press(.home)
        _ = app.wait(for: .notRunning, timeout: 10)  // ten seconds away; ends early only if she died there
        XCTAssertNotEqual(app.state, .notRunning, "background: the app stopped there")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 600))
        settles(app, "background")
        answers(app, "background-then-a-new-message", text: "And what should I read?")
        screenshot(app, "probe-stop-background-end")
    }

    /// Her app's own line for a turn nothing answered (NoMacText.line), not words of her mind.
    private static func fixedLine(_ label: String?) -> Bool {
        ["I couldn't answer that", "I can't answer"].contains { (label ?? "").contains($0) }
    }

    /// The turn ends: no Stop, and the last line on screen is hers.
    private func settles(_ app: XCUIApplication, _ name: String, herMind: Bool = false) {
        let sent = Date()
        let ended = poll(app) { !element(app, "chatStop").exists && !element(app, "queueSendNow").exists
            && linesOnScreen(app).last?.id == "chatHerLine" }
        let last = linesOnScreen(app).last?.label ?? "(none)"
        print("PROBE \(name): answered=\(ended) after=\(Int(Date().timeIntervalSince(sent)))s last=\(last.prefix(160))")
        if !ended || Self.fixedLine(last) { screenshot(app, "probe-\(name)-unanswered") }
        XCTAssertTrue(ended, "\(name): no end of the turn within 600 s")
        if herMind { XCTAssertFalse(Self.fixedLine(last), "\(name): not answered by her mind: \(last)") }
        _ = alive(app, "stop-background", name)
    }

    private func answers(_ app: XCUIApplication, _ name: String, text: String) {
        // Her last bubble before the message: the answer must be another one, and not that one's words again.
        let before = linesOnScreen(app).last { $0.id == "chatHerLine" }?.label
        guard send(app, text) else { return XCTFail("\(name): could not send") }
        // Their line first (a turn before it may still be closing): else her line before it reads as the answer.
        let began = poll(app) { linesOnScreen(app).contains { $0.id == "chatHisLine" && $0.label.contains(text) } }
        XCTAssertTrue(began, "\(name): the message never came into Chat")
        settles(app, name, herMind: true)
        let lines = linesOnScreen(app)
        let theirs = lines.lastIndex { $0.id == "chatHisLine" && $0.label.contains(text) }
        let answer = lines.last?.id == "chatHerLine" ? lines.last?.label : nil
        // Their line may have scrolled off above a long answer; an answer above it is an old one.
        let after = theirs.map { $0 < lines.count - 1 } ?? true
        print("PROBE \(name): new-bubble=\(after && answer != nil) same-words-as-the-bubble-before=\(answer != nil && answer == before)")
        XCTAssertTrue(after && answer != nil, "\(name): no bubble of hers after the message")
        XCTAssertFalse(answer != nil && answer == before, "\(name): the bubble before, word for word: \(answer ?? "")")
    }

    func test2TextWithNoMindAndFullBodyPack() {
        run("no-mind-fullbody", ["-amika.fullBody.enabled", "YES", "-AmikaUITestFullBodyPack"])
    }
}
