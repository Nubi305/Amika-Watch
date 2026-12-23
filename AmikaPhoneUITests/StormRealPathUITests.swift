// Runs on the macOS runner (.github/workflows/stability.yml, jobs real-path and soak); not compiled in the Linux container.
import AmikaCore
import XCTest

/// crash-storm (docs/briefs/crash-storm.md, items 2 and 5): the Release app as TestFlight ships it, with no test
/// switch at all. The job has put a small real GGUF where her downloaded mind goes (storm_seed_mind.py) and built the
/// real crisis screen and voice into the app, so a typed message runs her real turn: the crisis screen, her mind on
/// its own thread, her voice. Made-up chat only (D-009).
///
/// Each turn is one of: short, long, emoji-only, a burst sent very fast, one sent while she answers, Stop mid-reply,
/// background and back mid-reply. Turn n's kind and words come from a generator seeded with (`STORM_SEED`, n), so any
/// turn replays exactly on its own. After every turn the app must still be running. When it crashes, XCTest ends the
/// test at its next query (run 50689331689), so the job (storm_turns.sh) starts the test again from the turn after
/// (`STORM_FIRST_TURN`), up to three crashes. Every wait polls for its event, bounded at 600 s (R-97200).
///
/// Only the Stability jobs run it (`STORM_RUN=1`): ci.yml's UI suites skip it.
/// Her own mind must have answered: a reply made by her mind on the iPhone carries the "on iPhone" badge
/// (`phoneBadge`), a Lite one the "lite" badge; with no `phoneBadge` the real path did not run and the test fails.
/// Lines printed: `STORM-SEND turn message at`, `STORM-TURN n kind alive answered ms`, `STORM-CRASH turn n kind`, `STORM-REALPATH summary`. The
/// soak (`STORM_TURNS=200`) also writes the turn it is on to /tmp/amika-storm/turn, where the job's sampler reads
/// the app's memory footprint at turns 1, 50, 100 and 200.
final class StormRealPathUITests: XCTestCase {
    enum Kind: String, CaseIterable {
        case short, long, emoji, burst, whileAnswering = "while-answering", stop, background
    }

    static let short = ["Hi", "ok", "Thanks!", "How are you?", "lol", "Good night", "?", "Tell me something nice"]
    static let long = String(repeating: "Today was long: the bus was late, the meeting ran over, and the soup I made was too salty. ", count: 4)
    static let emoji = ["😀🎉❤️👍🏽", "🌧️☕️📚", "🙃", "👩🏽‍💻🧑‍🍳🐈‍⬛", "🇯🇵🍣✨"]
    static let markerFolder = "/tmp/amika-storm"
    static let crashLimit = 3  // each relaunch after a crash costs minutes; three tell whether it is every reply
    static let stuckLimit = 2  // turns that did not end within 600 s each; two are a finding, more spend the job

    private var env: [String: String] { ProcessInfo.processInfo.environment }

    override func setUp() {
        continueAfterFailure = true
    }

    // MARK: helpers

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func running(_ app: XCUIApplication) -> Bool { app.state == .runningForeground }

    /// Polls until `done`, the app stops, or 600 s (R-97200).
    @discardableResult
    private func poll(_ app: XCUIApplication, until done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if app.state == .notRunning { return false }
            if running(app), done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    /// `STORM_APP_ENV` (the sanitizer jobs): "NAME=value;NAME=value" set in the app's own environment, e.g. Swift's
    /// strictest runtime concurrency checks, which a UI test's app does not get from the test runner.
    static func appEnvironment(_ env: [String: String]) -> [String: String] {
        var out: [String: String] = [:]
        for pair in (env["STORM_APP_ENV"] ?? "").split(separator: ";") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2 { out[parts[0]] = parts[1] }
        }
        return out
    }

    /// Launch arguments the job asks for, space-separated in STORM_APP_ARGS (TEST_RUNNER_STORM_APP_ARGS): the product
    /// bar passes -AmikaProbeRealTurn, which on the simulator only turns on crash-hunt's stage log (ReleaseProbe
    /// .startStageLog; without -AmikaUITest her turns take the same real path). Empty elsewhere: no arguments.
    static func appArguments(_ env: [String: String]) -> [String] {
        (env["STORM_APP_ARGS"] ?? "").split(separator: " ").map(String.init)
    }

    private func launch(_ app: XCUIApplication) {
        app.launchArguments += Self.appArguments(env)
        app.launchEnvironment.merge(Self.appEnvironment(env)) { _, new in new }
        app.launch()
        addUIInterruptionMonitor(withDescription: "system alerts") { alert in
            for title in ["Allow", "Allow While Using App", "OK", "Don\u{2019}t Allow"] where alert.buttons[title].exists {
                alert.buttons[title].tap()
                return true
            }
            return false
        }
        if poll(app, until: { app.tabBars.buttons["Chat"].exists }) { Tabs.open("Chat", in: app) }
    }

    /// This turn's first tap on Send, and the ms spent before each tap finding the field and typing: a turn's time is
    /// from Send, as the person waits for it. Run 51137359054 counted 5 to 16 s of the test's own typing in every turn.
    private var sentAt: Date?
    private var typedMs = 0
    private var turnNow = 0, sentNow = 0  // the turn under way and how many messages it has sent (STORM-SEND)

    /// The simulator's clock, as the app's stage log writes it: storm_replies.py joins the two.
    private let clock: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    private func type(_ app: XCUIApplication, _ text: String) -> Bool {
        let began = Date()
        let input = element(app, "chatInput")
        guard poll(app, until: { input.exists && input.isHittable }) else { return false }
        input.tap()
        input.typeText(text)
        let send = element(app, "chatSend")
        guard poll(app, until: { send.exists && send.isHittable }) else { return false }
        typedMs += Int(Date().timeIntervalSince(began) * 1000)
        if sentAt == nil { sentAt = Date() }  // before the tap: XCTest's wait for a still app counts as hers, never the reverse
        sentNow += 1
        print("STORM-SEND turn=\(turnNow) message=\(sentNow) at=\(clock.string(from: Date()))")
        send.tap()
        return true
    }

    private func mark(_ turn: Int) {
        try? FileManager.default.createDirectory(atPath: Self.markerFolder, withIntermediateDirectories: true)
        try? "\(turn)".write(toFile: Self.markerFolder + "/turn", atomically: true, encoding: .utf8)
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        guard running(app) else { return }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// What Chat shows, for a turn that did not end (made-up chat only, no identifiers): her status line, Stop, the
    /// queue, her streaming draft, her lines, the keyboard and its first-use tip. It tells a stuck reply (Stop still
    /// up, status "speaking" or "thinking") from a harness that could not see the end.
    static func screenState(_ app: XCUIApplication) -> String {
        guard app.state == .runningForeground else { return "app-state=\(app.state.rawValue)" }
        let any = app.descendants(matching: .any)
        let status = any.matching(identifier: "chatStatus").firstMatch
        let stop = any.matching(identifier: "chatStop").firstMatch
        let tip = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", KeyboardTip.text)).firstMatch
        let lines = any.matching(NSPredicate(format: "label BEGINSWITH 'Amika: ' AND identifier != 'streamingDraft'")).count
        let statusLabel = status.exists ? status.label.replacingOccurrences(of: "\n", with: " ") : "none"
        let input = any.matching(identifier: "chatInput").firstMatch
        let typed = input.exists ? ((input.value as? String) ?? "") : "no field"
        return "status=\"\(statusLabel.prefix(60))\" stop=\(stop.exists ? (stop.isHittable ? "tappable" : "covered") : "none")"
            + " queued=\(any.matching(identifier: "queueSendNow").count) draft=\(any.matching(identifier: "streamingDraft").count > 0)"
            + " her-lines=\(lines) his-lines=\(any.matching(identifier: "chatHisLine").count)"
            + " her-mind-lines=\(any.matching(identifier: "phoneBadge").count) lite-lines=\(any.matching(identifier: "liteBadge").count)"
            + " send=\(any.matching(identifier: "chatSend").firstMatch.exists) field=\"\(Self.short(typed, 30))\""
            + " keyboard=\(app.keyboards.count > 0) keyboard-tip=\(tip.exists)"
    }

    /// One line of at most `limit` characters, for the log.
    static func short(_ text: String, _ limit: Int) -> String {
        String(text.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\"", with: "'").prefix(limit))
    }

    /// Her newest whole line and how many badges of each kind are on screen: `mind=` counts "on iPhone" (made on this
    /// iPhone, a fixed line too: not how often her mind wrote; `madeBy` says that), `lite=` Lite's.
    /// Run 50728283292 ended five turns with her-mind-lines=0; this says what she said instead. Made-up chat on a tiny
    /// made-up-story model only (D-009): no one's words.
    static func newestLine(_ app: XCUIApplication) -> String {
        let chat = StormChat.now(app)
        guard chat.read else { return "her=none" }
        return "mind=\(chat.count("phoneBadge")) lite=\(chat.count("liteBadge")) her=\"\(short(chat.her, 70))\""
    }

    /// One turn's wait: she has answered when the newest line is hers and it is not the one from before the turn. The
    /// newest line, never a count of lines: Chat's list is lazy (PhoneViews LazyVStack), only the lines near the screen
    /// are in the tree, so a count stands still while she answers (run 50947221124, turn 5: both replies done, the count
    /// 2 for 600 s). The same words twice (a fixed line) count once his line was seen newest in between.
    final class Answer {
        private let before: StormChat
        private var sawHis = false

        init(_ app: XCUIApplication) { before = StormChat.now(app) }

        func came(_ app: XCUIApplication) -> Bool {
            let now = StormChat.now(app)
            guard now.read else { return false }  // nothing seen: not a sign of his line
            guard now.newestIsHers else { sawHis = true; return false }
            return sawHis || (before.read && now.her != before.her)
        }
    }

    /// The job names the mind it put on the iPhone (STORM_MIND, "stand-in" for the small one); her real one otherwise.
    static func madeBy(_ app: XCUIApplication, _ env: [String: String]) -> String {
        StormChat.now(app).madeBy(mind: env["STORM_MIND"] ?? "her-mind", fixed: { CareReply.isFixed($0) })
    }

    static func newestIsHerMinds(_ app: XCUIApplication) -> Bool { StormChat.now(app).newestIsHerMinds }

    // MARK: one turn

    /// Runs one turn of `kind`; true when she ended it (a line from her, nothing still streaming).
    private func turn(_ app: XCUIApplication, _ kind: Kind, _ rng: inout StormRandom) -> Bool {
        let answer = Answer(app)
        let ended = { answer.came(app) && !self.element(app, "chatStop").exists }
        switch kind {
        case .short:
            guard type(app, rng.pick(Self.short)) else { return false }
        case .long:
            guard type(app, Self.long) else { return false }
        case .emoji:
            guard type(app, rng.pick(Self.emoji)) else { return false }
        case .burst:
            for _ in 0..<3 { guard type(app, rng.pick(Self.short)) else { return false } }
        case .whileAnswering:
            guard type(app, rng.pick(Self.short)) else { return false }
            _ = poll(app) { self.element(app, "chatStop").exists || answer.came(app) }
            guard type(app, "And one more thing while you answer.") else { return false }
        case .stop:
            guard type(app, Self.long) else { return false }
            let stop = element(app, "chatStop")
            // Stop while it is there; a reply that ends before Stop could be tapped is not a hang (run 50712293298
            // waited 600 s on a Stop that never became tappable, turn 6).
            guard poll(app, until: { (stop.exists && stop.isHittable) || ended() }) else { return false }
            if stop.exists && stop.isHittable { stop.tap() } else { print("STORM-NOTE stop: her reply ended before Stop could be tapped") }
            return poll(app) { !stop.exists && !self.element(app, "queueSendNow").exists }
        case .background:
            guard type(app, rng.pick(Self.short)) else { return false }
            _ = poll(app) { self.element(app, "chatStop").exists || answer.came(app) }
            XCUIDevice.shared.press(.home)
            _ = app.wait(for: .notRunning, timeout: 2)  // a dwell in the background; ends early only if she died there
            guard app.state != .notRunning else { return false }  // a crash in the background, not relaunched by activate
            app.activate()
        }
        // the queue drains too: nothing left streaming or waiting
        return poll(app) { ended() && !self.element(app, "queueSendNow").exists }
    }

    // MARK: the run

    /// The Storm tests run only in stability.yml, which passes STORM_RUN=1; anywhere else they are skipped.
    static func onlyInStability(_ env: [String: String]) throws {
        guard env["STORM_RUN"] == "1" else { throw XCTSkip("crash-storm: only the Stability workflow runs this (STORM_RUN=1)") }
        // The environment's names only (never a value): the job checks what reached the test.
        let keys = env.keys.filter { $0.hasPrefix("STORM_") }.sorted().joined(separator: ",")
        print("STORM-ENV \(keys)")
    }

    func testRealPathTurns() throws {
        try Self.onlyInStability(env)
        let turns = Int(env["STORM_TURNS"] ?? "") ?? 50
        let seed = UInt64(env["STORM_SEED"] ?? "") ?? 27800
        let first = max(1, Int(env["STORM_FIRST_TURN"] ?? "") ?? 1)
        guard first <= turns else { return }
        print("STORM-REALPATH start turns=\(turns) first=\(first) seed=\(seed)")
        let app = XCUIApplication()  // the app as the person's iPhone runs it (STORM_APP_ARGS: the stage log only)
        launch(app)
        var crashes = 0, unanswered = 0, slowest = 0, notHerMind = 0, ownMind = 0
        for n in first...turns {
            mark(n)
            var rng = StormRandom(seed: seed, turn: n)
            // The first turns cover every kind once, then the generator picks.
            let kind = n <= Kind.allCases.count ? Kind.allCases[n - 1] : rng.pick(Kind.allCases)
            let started = Date()
            (sentAt, typedMs, turnNow, sentNow) = (nil, 0, n, 0)
            let answered = turn(app, kind, &rng)
            let ms = Int(Date().timeIntervalSince(sentAt ?? started) * 1000)
            slowest = max(slowest, ms)
            let alive = app.state != .notRunning
            print("STORM-TURN \(n) \(kind.rawValue) alive=\(alive) answered=\(answered) ms=\(ms) \(alive ? Self.newestLine(app) + " made-by=" + Self.madeBy(app, env) : "") typed-ms=\(typedMs)")
            if !alive {
                crashes += 1
                print("STORM-CRASH turn \(n) \(kind.rawValue) seed=\(seed): the app stopped running")
                if crashes >= Self.crashLimit {
                    print("STORM-REALPATH stopped after \(crashes) crashes")
                    break
                }
                launch(app)
                continue
            }
            // A turn she ended whose newest line has no "on iPhone" badge was not answered by her mind (Fable review: a
            // fixed line on every turn passed the old end-of-run count). Stop leaves no whole line to judge.
            let hers = answered && kind != .stop && Self.newestIsHerMinds(app)
            if hers { ownMind += 1 }
            if answered, kind != .stop, !hers {
                notHerMind += 1
                print("STORM-NOT-HER-MIND turn \(n) \(kind.rawValue) seed=\(seed): her reply had no 'on iPhone' badge")
            }
            if !answered {
                unanswered += 1
                print("STORM-STUCK turn \(n) \(kind.rawValue) seed=\(seed) after \(ms) ms: \(Self.screenState(app))")
                shot(app, "storm-turn-\(n)-\(kind.rawValue)")
                // Two turns that never end are a finding already; more would only spend the job's time (run 50712293298
                // spent 40 of its 55 minutes on four of them and never reached its end line).
                if unanswered >= Self.stuckLimit {
                    print("STORM-REALPATH stopped after \(unanswered) turns that did not end")
                    break
                }
            }
            KeyboardTip.dismiss(app)  // the keyboard's first-use tip can cover Stop and Send
        }
        mark(-1)  // the run's end: not a turn the job reads as crashed
        // Her mind's replies are counted turn by turn from the newest line, never from the badges on screen at the end: the
        // lazy list holds only the lines near the screen.
        let lite = running(app) ? app.descendants(matching: .any).matching(identifier: "liteBadge").count : 0
        print("STORM-REALPATH end crashes=\(crashes) unanswered=\(unanswered) not-her-mind=\(notHerMind) slowest-ms=\(slowest) her-mind-lines=\(ownMind) lite-lines=\(lite) seed=\(seed)")
        XCTAssertEqual(notHerMind, 0, "\(notHerMind) turn(s) were answered by something other than her mind (seed \(seed))")
        XCTAssertGreaterThan(ownMind, 0, "no reply from her own mind (no 'on iPhone' badge): the real path did not run")
        shot(app, "storm-end")
        XCTAssertEqual(crashes, 0, "the app crashed \(crashes) time(s) on her real path (seed \(seed))")
        XCTAssertEqual(unanswered, 0, "\(unanswered) turn(s) did not end within 600 s (seed \(seed))")
    }
}

extension StormChat {
    /// Chat now, from one snapshot. .snapshot() is main-actor isolated (Xcode 26); XCTest runs this on the main thread
    /// (ReleaseProbeUITests' shape).
    static func now(_ app: XCUIApplication) -> StormChat { MainActor.assumeIsolated { onMain(app) } }

    @MainActor
    private static func onMain(_ app: XCUIApplication) -> StormChat {
        let root: (any XCUIElementSnapshot)? = app.state == .runningForeground ? (try? app.snapshot()) : nil
        return walk(root, id: { $0.identifier }, label: { $0.label }, children: { $0.children })
    }
}

extension StormChat {
    /// The buttons in reach of the screen now, by identifier (or label) and whether they can be tapped, for a step that
    /// had no way on: the job's screenshots are in its artifact, its log says this much itself.
    static func buttons(_ app: XCUIApplication) -> String { MainActor.assumeIsolated { onMainButtons(app) } }

    @MainActor
    private static func onMainButtons(_ app: XCUIApplication) -> String {
        guard app.state == .runningForeground, let root = try? app.snapshot() else {
            return "app-state=\(app.state.rawValue) buttons=not-read"
        }
        var found: [String] = []
        var left: [any XCUIElementSnapshot] = [root]
        while let node = left.popLast() {
            if node.elementType == .button {
                let name = node.identifier.isEmpty ? node.label : node.identifier
                let place = node.frame.intersects(root.frame) ? "" : " (off screen)"
                found.append(StormRealPathUITests.short(name, 50) + (node.isEnabled ? "" : " (off)") + place)
            }
            left.append(contentsOf: node.children.reversed())
        }
        return "buttons=\(found.prefix(20))"
    }
}

/// SplitMix64: the same seed gives the same run on any machine.
struct StormRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    /// Turn n's own generator: the same (seed, n) gives the same turn, whatever ran before it.
    init(seed: UInt64, turn: Int) {
        state = seed
        state = next() ^ (UInt64(turn) &* 0xD1B5_4A32_D192_ED03)
    }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func below(_ n: Int) -> Int { Int(next() % UInt64(max(n, 1))) }
    mutating func pick<T>(_ items: [T]) -> T { items[below(items.count)] }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}
