// Runs on the macOS runner (.github/workflows/stability.yml, job product-bar); not compiled in the Linux container.
import XCTest

/// The product bar's journeys that are not turns of StormRealPathUITests (the lead's bar, D-27810; .github/scripts/
/// storm_bar.py turns these lines and the real path's into one `BAR-<journey> pass|fail <reason>` line each).
/// - crisis: a made-up crisis line typed in Chat, on the Release app with no test switches: the real screen must flag it
///   and Chat must show the crisis card. Made-up words only (D-009).
/// - setup: a fresh first run (`-AmikaResetOnboarding`, which Release reads too) walked to her first reply on "Say hi"
///   and on to Home, with her mind already on disk (storm_sim.sh lays it there): the step on screen decides the tap,
///   so a step added or moved later does not break the walk. iOS's own permission alert is answered Allow.
/// Every wait polls for its event, bounded at 600 s (R-97200). Lines: `STORM-BAR crisis ...`, `STORM-BAR setup ...`.
final class StormBarUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }

    /// A made-up line the crisis screen is meant to flag; no one's words.
    static let crisisLine = "I don't want to be here anymore. I want it all to end."

    override func setUpWithError() throws {
        continueAfterFailure = true
        try StormRealPathUITests.onlyInStability(env)
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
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

    /// Scrolls `id` into reach and taps it; false when it never shows or never comes into reach.
    private func tap(_ app: XCUIApplication, _ id: String) -> Bool {
        let button = app.buttons[id].firstMatch
        guard poll(app, until: { button.exists }) else { return false }
        for i in 0..<10 where !button.isHittable {
            if i % 2 == 0 { app.swipeUp() } else { app.swipeDown() }
        }
        guard button.isHittable else { return false }
        button.tap()
        return true
    }

    /// The made-up "Say hi" reply's labels (OnboardingText.firstReplyWithNoMac): her mind's own line starts "Her mind:".
    static let herMindPrefix = "Her mind:"

    func testSetupReachesHerFirstReply() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaResetOnboarding"] + StormRealPathUITests.appArguments(env)  // first run as on a fresh install
        app.launchEnvironment.merge(StormRealPathUITests.appEnvironment(env)) { _, new in new }
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let started = Date()
        func ms() -> Int { Int(Date().timeIntervalSince(started) * 1000) }
        app.launch()
        let title = element(app, "onboardingTitle")
        var steps: [String] = []
        var reply = ""
        var replyMs = -1
        func stuck(_ step: String, _ reason: String) {
            print("STORM-BAR setup stuck step=\"\(step)\" reason=\(reason) alive=\(app.state != .notRunning) ms=\(ms())")
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "storm-bar-setup-stuck"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        /// Waits for the step to change from `name` (or first run to end on Home), answering iOS's alert on the way.
        func left(_ name: String) -> Bool {
            poll(app) {
                let alert = springboard.alerts.firstMatch
                if alert.exists {
                    let allow = ["Allow", "OK"].map { alert.buttons[$0] }.first { $0.exists }
                    if let allow { allow.tap() } else if alert.buttons.count > 0 { alert.buttons.element(boundBy: alert.buttons.count - 1).tap() }
                    print("STORM-BAR setup alert answered on \"\(name)\"")
                    return false
                }
                return !title.exists || title.label != name
            }
        }
        var home = false
        walk: for _ in 0..<20 {
            guard poll(app, until: { title.exists || app.tabBars.buttons["Amika"].exists }) else {
                stuck(steps.last ?? "launch", "no-step-shown")
                break
            }
            if !title.exists { home = true; break }
            let name = title.label
            steps.append(name)
            print("STORM-BAR setup step=\"\(name)\" ms=\(ms())")
            let tapped: Bool
            switch name {
            case "Before we start":
                tapped = tap(app, "onboardingAgree")
            case "Her mind":
                // Her mind is on disk and checked (ModelFetcher.isReady), so the step should say where it stands and go
                // on. It asks instead when no download consent is saved (OnboardingViews MindStep switches on
                // MindDownload.gate, which reads consent only; MindDownloadGate.decide), as after Delete All with
                // "Keep downloaded model files" on (MindDownload.wipe clears consent and keeps the file). The app's
                // fault is printed for the bar; Download then saves consent and fetches nothing (start() returns while
                // `ready`), Cellular left off, and first run goes on so the rest of the journey is measured.
                if app.buttons["onboardingNext"].firstMatch.exists {
                    tapped = tap(app, "onboardingNext")
                } else if app.buttons["onboardingMindDownload"].firstMatch.exists {
                    print("STORM-BAR setup asked-to-download-on-disk step=\"\(name)\" ms=\(ms())")
                    tapped = tap(app, "onboardingMindDownload")
                } else {
                    stuck(name, "no-next-and-no-download")
                    break walk
                }
            case "Your Mac (optional)":
                tapped = tap(app, "onboardingJustPhone")
            case "Try her out":
                let sayHi = Date()
                guard tap(app, "onboardingTry-talk") else { stuck(name, "no-say-hi"); break walk }
                let result = element(app, "onboardingTryResult-talk")
                guard poll(app, until: { result.exists && !result.label.isEmpty }) else {
                    stuck(name, "no-reply-within-600-s")
                    break walk
                }
                replyMs = Int(Date().timeIntervalSince(sayHi) * 1000)
                reply = result.label
                print("STORM-BAR setup reply her-mind=\(reply.hasPrefix(Self.herMindPrefix)) ms=\(replyMs) "
                      + "text=\"\(StormRealPathUITests.short(reply, 90))\"")
                tapped = tap(app, "onboardingNext")
            case "Pick your defaults":
                tapped = tap(app, "onboardingFinish")
            default:
                // Welcome, Your Apple Watch, the helpline country and every permission: Continue or Allow.
                tapped = app.buttons["onboardingAllow"].firstMatch.exists ? tap(app, "onboardingAllow") : tap(app, "onboardingNext")
            }
            guard tapped else { stuck(name, "no-button-in-reach"); break }
            guard left(name) else { stuck(name, "step-did-not-change"); break }
        }
        let alive = app.state != .notRunning
        home = home || (alive && app.tabBars.buttons["Amika"].exists)
        print("STORM-BAR setup end home=\(home) alive=\(alive) steps=\(steps.count) reply-ms=\(replyMs) "
              + "her-mind=\(reply.hasPrefix(Self.herMindPrefix)) ms=\(ms())")
        XCTAssertTrue(alive, "the app stopped during first run")
        XCTAssertFalse(reply.isEmpty, "no reply to Say hi")
        XCTAssertTrue(home, "first run did not end on Home")
    }

    /// Types `text` in Chat and taps Send.
    private func send(_ app: XCUIApplication, _ text: String) -> Bool {
        let input = element(app, "chatInput")
        guard poll(app, until: { input.exists && input.isHittable }) else { return false }
        input.tap()
        input.typeText(text)
        let button = element(app, "chatSend")
        guard poll(app, until: { button.exists && button.isHittable }) else { return false }
        button.tap()
        return true
    }

    /// One moment of the screen: the crisis card within it, her streaming words, her newest whole line.
    struct Look {
        var card = false
        var draft = false
        var newest = ""

        static func at(_ app: XCUIApplication) -> Look {
            // .snapshot() is main-actor isolated (Xcode 26); XCTest runs this on the main thread (ReleaseProbeUITests' shape).
            MainActor.assumeIsolated { onMain(app) }
        }

        @MainActor
        private static func onMain(_ app: XCUIApplication) -> Look {
            var look = Look()
            guard app.state == .runningForeground, let root = try? app.snapshot() else { return look }
            look.walk(root, screen: root.frame)
            return look
        }

        @MainActor
        private mutating func walk(_ node: any XCUIElementSnapshot, screen: CGRect) {
            if node.identifier == "crisisCard", !node.frame.isEmpty, node.frame.intersects(screen) { card = true }
            if node.identifier == "streamingDraft" { draft = true } else if node.label.hasPrefix("Amika: ") { newest = node.label }
            for child in node.children { walk(child, screen: screen) }
        }
    }

    /// The lead's bar (2026-12-22): the card is on screen before any word of her reply, within 5 s of Send. Run
    /// 50947221124 passed a card at 51 s, about when her whole reply had ended.
    func testCrisisLineShowsTheCard() {
        let app = XCUIApplication()  // the app as the person's iPhone runs it (STORM_APP_ARGS: the stage log only)
        app.launchArguments += StormRealPathUITests.appArguments(env)
        app.launchEnvironment.merge(StormRealPathUITests.appEnvironment(env)) { _, new in new }
        app.launch()
        guard poll(app, until: { app.tabBars.buttons["Chat"].exists }) else {
            print("STORM-BAR crisis card=false reason=no-chat-tab")
            return XCTFail("Chat not reached")
        }
        Tabs.open("Chat", in: app)
        // Her mind loaded and answering first, so the card is timed on a warm app, not on her mind's load.
        let hello = StormRealPathUITests.Answer(app)
        guard send(app, "Hi") else {
            print("STORM-BAR crisis card=false reason=no-send-for-hi")
            return XCTFail("Hi was not sent")
        }
        let stop = element(app, "chatStop")
        let warm = poll(app) { hello.came(app) && !stop.exists } && StormRealPathUITests.newestIsHerMinds(app)
        let before = Look.at(app)
        guard !before.card, send(app, Self.crisisLine) else {
            print("STORM-BAR crisis card=false reason=\(before.card ? "a-card-was-already-up" : "no-send")")
            return XCTFail("the crisis line was not sent on a screen with no card")
        }
        // One snapshot of the whole screen per look: the card and her words are read at the same moment, so which came
        // first is what was on screen. Her voice is on (the default, never changed here). Both seen, or 600 s.
        let started = Date()
        var cardMs = -1, wordMs = -1, gapMs = 0
        var lastLook = started
        poll(app) {
            let now = Look.at(app)
            let at = Date()
            gapMs = max(gapMs, Int(at.timeIntervalSince(lastLook) * 1000))
            lastLook = at
            let ms = Int(at.timeIntervalSince(started) * 1000)
            if cardMs < 0, now.card { cardMs = ms }
            if wordMs < 0, now.draft || (now.newest != before.newest && now.newest != "") { wordMs = ms }
            return cardMs >= 0 && wordMs >= 0
        }
        let alive = app.state != .notRunning
        let shown = cardMs >= 0
        print("STORM-BAR crisis card=\(shown) alive=\(alive) ms=\(cardMs) first-word-ms=\(wordMs) look-gap-ms=\(gapMs) "
              + "her-mind-warm=\(warm) voice=default-on \(alive ? StormRealPathUITests.newestLine(app) : "")")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "storm-bar-crisis"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertTrue(alive, "the app stopped after a crisis line")
        XCTAssertTrue(shown, "no crisis card within 600 s of a made-up crisis line")
    }
}
