// Runs on the macOS runner (.github/workflows/stability.yml, job monkey); not compiled in the Linux container.
import XCTest

/// crash-storm (docs/briefs/crash-storm.md, item 3): a seeded random walker over the Release app, as TestFlight ships
/// it, her mind seeded on a small real GGUF (storm_seed_mind.py). For `STORM_MINUTES` (20 on the iPhone) it taps,
/// types, swipes, rotates, changes the text size (a relaunch at another size), sends the app to the background and
/// back, and keeps typing to her in Chat. The job also sends memory warnings from outside (stability.yml).
///
/// A crash (the app no longer running) or a hang (the app's accessibility tree not answering for over 8 s) fails the
/// test and prints the seed and the step, so `STORM_SEED` replays the walk exactly on the same build. Made-up text only.
/// Lines printed: `STORM-MONKEY step n action`, every 25 steps; `STORM-CRASH`, `STORM-HANG`; `STORM-MONKEY end ...`.
final class StormMonkeyUITests: XCTestCase {
    static let hangLimit: TimeInterval = 8
    static let words = ["hello", "what's up", "🙂", "tell me a story", "ok", "remind me to water the plants", "🌧️",
                        String(repeating: "long words ", count: 30), "no", "thanks"]
    static let sizes = ["UICTContentSizeCategoryXS", "UICTContentSizeCategoryL", "UICTContentSizeCategoryXXXL",
                        "UICTContentSizeCategoryAccessibilityXXXL"]

    enum Action: String, CaseIterable { case tap, tapChat, type, swipe, rotate, textSize, background, tab }

    private var env: [String: String] { ProcessInfo.processInfo.environment }

    /// Where the walk is, kept so tearDown prints it when XCTest ends the test at a query on a crashed app.
    private var seed: UInt64 = 0
    private var step = 0
    private var recent: [String] = []

    override func setUp() { continueAfterFailure = true }

    override func tearDown() {
        print("STORM-MONKEY last seed=\(seed) step=\(step) last=\(recent.joined(separator: ","))")
    }

    private func launch(_ app: XCUIApplication, size: String? = nil) {
        app.launchArguments = size.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? []
        app.launchEnvironment.merge(StormRealPathUITests.appEnvironment(env)) { _, new in new }
        app.launch()
    }

    /// How long the app takes to answer an accessibility query: over 8 s is a hang.
    private func responds(_ app: XCUIApplication) -> TimeInterval {
        let started = Date()
        _ = app.buttons.count
        return Date().timeIntervalSince(started)
    }

    private func act(_ app: XCUIApplication, _ action: Action, _ rng: inout StormRandom) {
        switch action {
        case .tap:
            app.coordinate(withNormalizedOffset: CGVector(dx: rng.unit(), dy: rng.unit())).tap()
        case .tapChat:
            let input = app.descendants(matching: .any).matching(identifier: "chatInput").firstMatch
            if input.exists, input.isHittable {
                input.tap()
                input.typeText(rng.pick(Self.words))
                let send = app.descendants(matching: .any).matching(identifier: "chatSend").firstMatch
                if send.exists, send.isHittable { send.tap() }
            } else if app.tabBars.buttons["Chat"].exists {
                app.tabBars.buttons["Chat"].tap()
            }
        case .type:
            if app.keyboards.count > 0 { app.typeText(rng.pick(Self.words)) }
        case .swipe:
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: rng.unit(), dy: rng.unit()))
            from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: rng.unit(), dy: rng.unit())))
        case .rotate:
            XCUIDevice.shared.orientation = rng.pick([.portrait, .landscapeLeft, .landscapeRight, .portrait])
        case .textSize:
            app.terminate()
            launch(app, size: rng.pick(Self.sizes))
        case .background:
            XCUIDevice.shared.press(.home)
            _ = app.wait(for: .notRunning, timeout: rng.unit() * 3)  // a dwell; ends early only if she died there
            if app.state != .notRunning { app.activate() }
        case .tab:
            let tabs = app.tabBars.buttons.allElementsBoundByIndex
            if !tabs.isEmpty { let tab = rng.pick(tabs); if tab.isHittable { tab.tap() } }
        }
    }

    /// Weighted: mostly taps and chat, rarely a relaunch at another text size.
    private func pickAction(_ rng: inout StormRandom) -> Action {
        let roll = rng.below(100)
        switch roll {
        case ..<35: return .tap
        case ..<55: return .tapChat
        case ..<63: return .type
        case ..<75: return .swipe
        case ..<81: return .rotate
        case ..<83: return .textSize
        case ..<89: return .background
        default: return .tab
        }
    }

    func testMonkey() throws {
        try StormRealPathUITests.onlyInStability(env)
        let minutes = Double(env["STORM_MINUTES"] ?? "") ?? 20
        seed = UInt64(env["STORM_SEED"] ?? "") ?? 27800
        var rng = StormRandom(seed: seed)
        let app = XCUIApplication()
        launch(app)
        print("STORM-MONKEY start minutes=\(minutes) seed=\(seed)")
        let started = Date()
        var crashes = 0, hangs = 0, slowest: TimeInterval = 0
        while Date().timeIntervalSince(started) < minutes * 60 {
            step += 1
            let action = pickAction(&rng)
            recent = Array((recent + ["\(step):\(action.rawValue)"]).suffix(12))
            if step % 25 == 0 { print("STORM-MONKEY step \(step) \(action.rawValue) t=\(Int(Date().timeIntervalSince(started)))s") }
            act(app, action, &rng)
            if app.state == .notRunning {
                crashes += 1
                print("STORM-CRASH monkey seed=\(seed) step=\(step) action=\(action.rawValue) last=\(recent.joined(separator: ","))")
                if crashes >= 3 { break }
                launch(app)
                continue
            }
            if app.state != .runningForeground, app.state != .notRunning { app.activate() }  // a link or a share sheet left the app
            let took = responds(app)
            slowest = max(slowest, took)
            if took > Self.hangLimit {
                hangs += 1
                print("STORM-HANG monkey seed=\(seed) step=\(step) action=\(action.rawValue) seconds=\(String(format: "%.1f", took)) last=\(recent.joined(separator: ","))")
                if hangs >= 3 { break }
            }
        }
        XCUIDevice.shared.orientation = .portrait
        print("STORM-MONKEY end steps=\(step) crashes=\(crashes) hangs=\(hangs) slowest-answer-s=\(String(format: "%.1f", slowest)) seed=\(seed)")
        XCTAssertEqual(crashes, 0, "the app crashed \(crashes) time(s); replay with STORM_SEED=\(seed)")
        XCTAssertEqual(hangs, 0, "the app hung over \(Self.hangLimit) s \(hangs) time(s); replay with STORM_SEED=\(seed)")
    }
}
