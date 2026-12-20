// Runs on the macOS runner (.github/workflows/stability.yml, job watch-monkey); not compiled in the Linux container.
import XCTest

/// crash-storm (docs/briefs/crash-storm.md, item 3): a seeded random walker over the Watch app's Release build for
/// `STORM_MINUTES` (10): taps, swipes, Digital Crown turns, a relaunch now and then. A crash (the app no longer
/// running) or a hang (its accessibility tree not answering for over 8 s) fails the test and prints the seed and the
/// step, so `STORM_SEED` replays the walk on the same build. Lines: `STORM-WATCH-MONKEY ...`, `STORM-CRASH`, `STORM-HANG`.
final class StormWatchMonkeyUITests: XCTestCase {
    static let hangLimit: TimeInterval = 8

    override func setUp() { continueAfterFailure = true }

    /// SplitMix64, as the iPhone's StormRandom.
    struct Walk {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
        mutating func below(_ n: Int) -> Int { Int(next() % UInt64(max(n, 1))) }
        mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    }

    func testWatchMonkey() throws {
        let env = ProcessInfo.processInfo.environment
        guard env["STORM_RUN"] == "1" else { throw XCTSkip("crash-storm: only the Stability workflow runs this (STORM_RUN=1)") }
        print("STORM-ENV \(env.keys.filter { $0.hasPrefix("STORM_") }.sorted().joined(separator: ","))")
        let minutes = Double(env["STORM_MINUTES"] ?? "") ?? 10
        let seed = UInt64(env["STORM_SEED"] ?? "") ?? 27800
        var walk = Walk(state: seed)
        let app = XCUIApplication()
        app.launch()
        print("STORM-WATCH-MONKEY start minutes=\(minutes) seed=\(seed)")
        let started = Date()
        var step = 0, crashes = 0, hangs = 0, slowest: TimeInterval = 0
        var recent: [String] = []
        while Date().timeIntervalSince(started) < minutes * 60 {
            step += 1
            let roll = walk.below(100)
            let action: String
            switch roll {
            case ..<50:
                action = "tap"
                app.coordinate(withNormalizedOffset: CGVector(dx: walk.unit(), dy: walk.unit())).tap()
            case ..<70:
                action = "swipe"
                let from = app.coordinate(withNormalizedOffset: CGVector(dx: walk.unit(), dy: walk.unit()))
                from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: walk.unit(), dy: walk.unit())))
            case ..<95:
                action = "crown"
                XCUIDevice.shared.rotateDigitalCrown(delta: CGFloat(walk.unit() * 2 - 1))
            default:
                action = "relaunch"
                app.terminate()
                app.launch()
            }
            recent = Array((recent + ["\(step):\(action)"]).suffix(12))
            if step % 25 == 0 { print("STORM-WATCH-MONKEY step \(step) \(action) t=\(Int(Date().timeIntervalSince(started)))s") }
            if app.state == .notRunning {
                crashes += 1
                print("STORM-CRASH watch-monkey seed=\(seed) step=\(step) action=\(action) last=\(recent.joined(separator: ","))")
                if crashes >= 3 { break }
                app.launch()
                continue
            }
            if app.state != .runningForeground, app.state != .notRunning { app.activate() }
            let t0 = Date()
            _ = app.buttons.count
            let took = Date().timeIntervalSince(t0)
            slowest = max(slowest, took)
            if took > Self.hangLimit {
                hangs += 1
                print("STORM-HANG watch-monkey seed=\(seed) step=\(step) action=\(action) seconds=\(String(format: "%.1f", took)) last=\(recent.joined(separator: ","))")
                if hangs >= 3 { break }
            }
        }
        print("STORM-WATCH-MONKEY end steps=\(step) crashes=\(crashes) hangs=\(hangs) slowest-answer-s=\(String(format: "%.1f", slowest)) seed=\(seed)")
        XCTAssertEqual(crashes, 0, "the Watch app crashed \(crashes) time(s); replay with STORM_SEED=\(seed)")
        XCTAssertEqual(hangs, 0, "the Watch app hung over \(Self.hangLimit) s \(hangs) time(s); replay with STORM_SEED=\(seed)")
    }
}
