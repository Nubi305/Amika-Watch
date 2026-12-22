// Runs on the macOS CI runner (Compile's probe); not compiled in the Linux container.
import XCTest

/// Her body follows her voice and stops with it (docs/briefs/voice-motion.md), by state, not by picture: the director's
/// own reading in "homeVoiceProbe" (AliveVoiceProbe, DEBUG): "<following|quiet> lines=<told> cuts=<hushed> moved=<the
/// most a line has moved her> now=<how much it does now>". Made-up sentences and a made-up voice (MadeUpSpeech), the
/// placeholder glow (D-009). The hour is fixed (R-024). Ten sentences, about 56 s: a Stop leaves most of them unsaid.
final class VoiceBodyUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private struct Seen {
        var label = ""
        var following: Bool { label.hasPrefix("following ") }
        var lines: Double { number("lines") }
        var cuts: Double { number("cuts") }
        var moved: Double { number("moved") }
        var now: Double { number("now") }

        private func number(_ name: String) -> Double {
            label.split(separator: " ").first { $0.hasPrefix("\(name)=") }
                .flatMap { Double($0.dropFirst(name.count + 1)) } ?? -1
        }
    }

    private func launch(_ extra: [String]) throws -> XCUIElement {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaWander", "-AmikaPetState", "idle", "-AmikaHour", "14",
                               "-AmikaUITestVoiceLine", "3"] + extra
        app.launch()
        let probe = app.descendants(matching: .any)["homeVoiceProbe"].firstMatch
        XCTAssertTrue(probe.waitForExistence(timeout: 60), "no voice probe on Home")
        return probe
    }

    /// Polls the probe until `ok`, bounded at 600 s; returns the last reading.
    private func poll(_ probe: XCUIElement, _ ok: (Seen) -> Bool) -> Seen {
        let started = Date()
        var seen = Seen(label: probe.label)
        while !ok(seen) && Date().timeIntervalSince(started) < 600 {
            Thread.sleep(forTimeInterval: 0.2)
            seen = Seen(label: probe.label)
        }
        return seen
    }

    func testHerBodyFollowsHerVoiceAndStopsWithIt() throws {
        let probe = try launch(["-AmikaUITestVoiceStop", "12"])
        let moving = poll(probe) { $0.lines >= 1 && $0.moved > 0.3 }
        XCTAssertGreaterThan(moving.moved, 0.3, "her line never moved her: \(moving.label)")
        let hushed = poll(probe) { $0.cuts >= 1 }
        XCTAssertEqual(hushed.cuts, 1, "Stop never reached her body: \(hushed.label)")
        XCTAssertFalse(hushed.following, "she still follows a line after Stop: \(hushed.label)")
        let still = poll(probe) { $0.now == 0 }
        XCTAssertEqual(still.now, 0, "her line still moves her after Stop: \(still.label)")
        XCTAssertLessThan(still.lines, 10, "Stop came after the last sentence: this run shows nothing: \(still.label)")
        // The sentences that waited are not told later: longer than one of them is (5.5 s), nothing new.
        let until = Date().addingTimeInterval(8)
        while Date() < until {
            let after = Seen(label: probe.label)
            XCTAssertEqual(after.lines, still.lines, "a dropped sentence moved her: \(after.label)")
            XCTAssertFalse(after.following, "she follows a dropped sentence: \(after.label)")
            Thread.sleep(forTimeInterval: 0.5)
        }
    }

    func testHerVoiceEndsAndSheIsQuiet() throws {
        let probe = try launch([])
        let last = poll(probe) { $0.lines >= 10 && !$0.following && $0.now == 0 }
        XCTAssertEqual(last.lines, 10, "she was not told each sentence once: \(last.label)")
        XCTAssertEqual(last.cuts, 0, "a reply that ended by itself was a Stop to her: \(last.label)")
        XCTAssertFalse(last.following, "she still follows a line: \(last.label)")
        XCTAssertEqual(last.now, 0, "her line still moves her: \(last.label)")
        XCTAssertGreaterThan(last.moved, 0.3, "her lines never moved her: \(last.label)")
    }

    func testInCareHerVoiceMovesNothingButHerMouth() throws {
        let probe = try launch(["-AmikaUITestCare"])
        let heard = poll(probe) { $0.lines >= 2 }
        XCTAssertGreaterThanOrEqual(heard.lines, 2, "her voice never began: \(heard.label)")
        XCTAssertEqual(heard.moved, 0, "a line moved her in care: \(heard.label)")
        XCTAssertFalse(heard.following, "she follows a line in care: \(heard.label)")
    }
}
