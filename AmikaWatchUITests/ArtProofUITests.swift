// Runs on the macOS runner (.github/workflows/art-proof.yml); not compiled in the Linux container.
import XCTest

/// The art-pack proof on the Watch (docs/ALIVE.md "Proof on a simulator"). The iPhone-to-Watch transfer itself is NOT
/// measured here: WatchConnectivity between paired simulators is not reliable on CI. What is measured is everything
/// after the radio: `-AmikaUITestArtPack <folder>` (DEBUG, simulator only) hands the Watch app the files the real
/// Bridge served for this Watch's size, each through ArtPackReceiver.received with the iPhone's metadata (hash check,
/// staging, commit), and the Watch then draws that art on Home.
///
/// AMIKA_ART_PROOF (ArtProofCheck.mode) is "pack" in the workflow; anywhere else (ci.yml) every test is skipped.
final class ArtProofUITests: XCTestCase {
    /// Where the workflow puts what the Bridge served: index.json and <target>/<file> (AmikaCore ArtPackSideload).
    static var folder: String { ProcessInfo.processInfo.environment["AMIKA_ART_PROOF_WATCH_DIR"] ?? "/tmp/amika-art-proof/watch" }

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"] + extra
        app.launch()
        return app
    }

    private func face(_ app: XCUIApplication) -> XCUIElement {
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face on the Watch's Home")
        reveal(face, in: app)
        return face
    }

    /// Home shows the time first, so on a small Watch the lower part of her face (her mouth) starts below the screen
    /// (run 46999081091: the mouth layer was never on screen). Short, slow drags scroll it up until the whole face
    /// is visible. Never a full swipe: at Home's end a swipe up opens Settings (HomeRoutes, spec 19.2).
    private func reveal(_ face: XCUIElement, in app: XCUIApplication) {
        let window = app.windows.firstMatch.frame
        for _ in 0..<4 where face.exists && face.frame.maxY > window.maxY - 2 {
            // Start on the time above her, not on her: she sits in the hold-to-talk area, which takes a press-and-drag
            // as a hold (run 47004745570: four drags from her face never scrolled).
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
        print("ART-PROOF watch face \(face.frame) in window \(window): whole face on screen \(face.frame.maxY <= window.maxY + 0.5)")
    }

    /// Launches with the pack handed over (again: the same version is staged and committed again, which is harmless).
    private func launchWithPack(_ extra: [String], name: String) throws -> (XCUIApplication, XCUIElement) {
        let index = Self.folder + "/index.json"
        print("ART-PROOF watch folder \(Self.folder) index readable by the test runner: \(FileManager.default.isReadableFile(atPath: index))")
        let app = launch(["-AmikaUITestArtPack", Self.folder] + extra)
        let home = face(app)
        let seen = try ArtProofCheck.wait(app: app, face: home, name: name, test: self, timeout: 20, until: \.showsPack)
        XCTAssertTrue(seen.showsPack, "the Watch's Home does not show the pack's art: \(seen)")
        return (app, home)
    }

    /// Before anything is handed over the Watch shows the placeholder: the check below can fail.
    func testA_WithNoPackThePlaceholderShows() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let app = launch(["-AmikaPetState", "idle", "-AmikaUITestArtPackDelete"])
        let seen = try ArtProofCheck.look(app: app, face: face(app), name: "art-proof-watch-home-no-pack", test: self)
        XCTAssertLessThan(seen.head, 0.01, "the pack's art is on the Watch though it was handed none: \(seen)")
        XCTAssertNil(seen.eyeState, "a pack eye state is on the Watch though it was handed none: \(seen)")
    }

    func testB_HomeShowsThePackHandedOver() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let (_, _) = try launchWithPack(["-AmikaPetState", "idle"], name: "art-proof-watch-home-pack")
    }

    /// Kept on disk: a launch without the hand-over still shows it.
    func testC_ThePackSurvivesARelaunch() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        _ = try launchWithPack(["-AmikaPetState", "idle"], name: "art-proof-watch-before-relaunch").0.terminate()
        let app = launch(["-AmikaPetState", "idle"])
        let seen = try ArtProofCheck.wait(app: app, face: face(app), name: "art-proof-watch-relaunched", test: self, timeout: 10, until: \.showsPack)
        XCTAssertTrue(seen.showsPack, "the pack's art is gone after a relaunch: \(seen)")
    }

    func testD_SheBlinksOnThePacksArt() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let (app, home) = try launchWithPack(["-AmikaPetState", "idle", "-AmikaAliveBlinkTest"], name: "art-proof-watch-blink-start")
        try AliveBlinkCheck.run(app: app, face: home, name: "watch-pack", test: self)
        let states = try ArtProofCheck.watch(app: app, face: home, name: "art-proof-watch-blink", test: self, looks: 10, gap: 0.37)
        XCTAssertTrue(states.allSatisfy(\.showsPack), "the pack's art left the screen while she blinked")
        let eyes = Set(states.compactMap(\.eyeState))
        print("ART-PROOF watch blink eye states seen: \(eyes.sorted())")
        XCTAssertTrue(eyes.contains("open"), "the open eyes were never drawn: \(eyes)")
        XCTAssertTrue(eyes.contains("closed"), "the closed-eyes layer was never drawn: \(eyes)")
    }

    func testE_HerMouthMovesWhileSheTalks() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let (app, home) = try launchWithPack(["-AmikaPetState", "talking"], name: "art-proof-watch-talk-start")
        let states = try ArtProofCheck.watch(app: app, face: home, name: "art-proof-watch-talk", test: self, looks: 24, gap: 0.11)
        XCTAssertTrue(states.allSatisfy(\.showsPack), "the pack's art left the screen while she talked")
        let open = states.filter { $0.mouthState == "a" }.count
        let closed = states.filter { $0.mouthState == nil }.count
        print("ART-PROOF watch talk: mouth open in \(open) looks, closed in \(closed), of \(states.count)")
        XCTAssertGreaterThan(open, 0, "the open-mouth layer was never drawn while she talked")
        XCTAssertGreaterThan(closed, 0, "her mouth never closed while she talked")
    }

    /// The hourly's own path (HourlyVoiceClips.play) with a made-up clip (DEBUG -AmikaUITestMouthHourlyClip: a buzz in
    /// syllables, about 21 s): before this branch her mouth stayed still for the hourly.
    func testE1_HerMouthFollowsAMadeUpHourlyClip() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let (app, home) = try launchWithPack(["-AmikaPetState", "idle", "-AmikaUITestMouthHourlyClip", "10"]
                                             + Self.mouthTrace("mouth-proof-watch-clip"),
                                             name: "mouth-proof-watch-clip-start")
        try mouthFollowsAudio(app, home, name: "mouth-proof-watch-clip", seconds: 21.5)
    }

    /// The hourly's system voice (no clip) reading a made-up line (DEBUG -AmikaUITestMouthSystemVoice): her mouth from
    /// the synthesizer's word callbacks. The line's length at the simulator's voice is not known ahead: 30 s is allowed.
    func testE2_HerMouthFollowsTheSystemVoice() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let (app, home) = try launchWithPack(["-AmikaPetState", "idle", "-AmikaUITestMouthSystemVoice", "10"]
                                             + Self.mouthTrace("mouth-proof-watch-words"),
                                             name: "mouth-proof-watch-words-start")
        try mouthFollowsAudio(app, home, name: "mouth-proof-watch-words", seconds: 30, firstWait: 90)
    }

    // MARK: - her mouth follows real audio (docs/briefs/mouth-everywhere.md)

    /// `-AmikaUITestMouthTrace <path>`: the app (DEBUG) writes her mouth's events and readings there (MouthTrace in
    /// Shared/AliveAvatar.swift); the simulator's app reads and writes the host's /tmp. Printed before each verdict.
    static func mouthTrace(_ name: String) -> [String] {
        let path = "/tmp/amika-mouth-trace-\(name).txt"
        // Made empty here: the app only appends to it.
        FileManager.default.createFile(atPath: path, contents: Data())
        return ["-AmikaUITestMouthTrace", path]
    }

    /// One print per line, each starting "MOUTH-TRACE <name> |": run 47317195892 printed the Watch's trace as one
    /// block but none of the iPhone's (each test's whole trace in a single print), and a line of its own survives
    /// whatever cut or prefixed the block. At most the last 1500 lines.
    private func printMouthTrace(_ name: String) {
        let path = "/tmp/amika-mouth-trace-\(name).txt"
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
            print("MOUTH-TRACE \(name) | (no trace at \(path))")
            return
        }
        let lines = text.split(separator: "\n")
        print("MOUTH-TRACE \(name) | begin: \(lines.count) lines")
        for line in lines.suffix(1500) { print("MOUTH-TRACE \(name) | \(line)") }
        print("MOUTH-TRACE \(name) | end")
    }

    /// No -AmikaPetState talking: the face is pinned idle and only the audio can make her talk. Waits for the first
    /// open mouth (the DEBUG switch starts the audio a few seconds after launch), then takes 10 looks while it plays
    /// (open in at least 3), then waits until the app's trace says her audio ended (at most `seconds` after the first
    /// open, plus a margin) and takes 5 looks (none open). "Open" is a vowel layer (a i u e o); idle's own mouth is
    /// the smile. Each look is lined up with the trace (MOUTH-PROOF lines): whether her audio was playing then.
    private func mouthFollowsAudio(_ app: XCUIApplication, _ face: XCUIElement, name: String, seconds: TimeInterval,
                                   firstWait: TimeInterval = 45) throws {
        defer { printMouthTrace(name) }
        let vowels: Set<String> = ["a", "i", "u", "e", "o"]
        let isOpen: (ArtProofCheck.Seen) -> Bool = { $0.mouthState.map { vowels.contains($0) } ?? false }
        // The look that saw it open is the one judged (ArtProofCheck.wait looks once more after its condition, and
        // in run 47284085541 that extra look fell in a gap between syllables on all four paths).
        // The face's square once: it does not move while she talks, and asking for its frame each look waited on the
        // busy app (run 47317195892: the iPhone's looks were 3 to 16 s apart).
        let box = try ArtProofCheck.faceBox(app: app, face: face)
        let deadline = Date().addingTimeInterval(firstWait)
        var first = try ArtProofCheck.look(app: app, face: face, name: "\(name)-first-open", test: self, keep: false, box: box)
        while !isOpen(first), Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            first = try ArtProofCheck.look(app: app, face: face, name: "\(name)-first-open", test: self, keep: false, box: box)
        }
        let firstAt = Date()
        XCTAssertTrue(isOpen(first), "her mouth never opened while the audio was to play: \(first)")
        var playing: [(at: Date, seen: ArtProofCheck.Seen)] = []
        for index in 0..<10 {
            let at = Date()
            playing.append((at, try ArtProofCheck.look(app: app, face: face, name: "\(name)-playing-\(index)", test: self,
                                                       keep: index < 6, box: box)))
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        let open = playing.filter { isOpen($0.seen) }.count
        let trace = mouthSources(name)
        for (index, look) in playing.enumerated() {
            print(String(format: "MOUTH-PROOF %@ look %d at +%.1f s: %@, audio %@", name, index,
                         look.at.timeIntervalSince(firstAt), look.seen.mouthState ?? "closed",
                         Self.source(in: trace, at: look.at) ?? "not traced"))
        }
        let during = playing.filter { (Self.source(in: trace, at: $0.at) ?? "none") != "none" }.count
        print("MOUTH-PROOF \(name): open in \(open) of \(playing.count) looks while the audio played, "
              + "\(String(format: "%.1f", Date().timeIntervalSince(firstAt))) s of looks; \(during) of them "
              + "while the trace says her audio played")
        XCTAssertTrue(playing.allSatisfy { $0.seen.showsPack }, "the pack's art left the screen while she spoke")
        XCTAssertGreaterThanOrEqual(open, 3, "her mouth was open in only \(open) of 10 looks while the audio played")
        // Her audio's end, by the trace (the face's source back to none), else `seconds` after the first open.
        let end = firstAt.addingTimeInterval(seconds + 3)
        while Date() < end {
            let sources = mouthSources(name)
            if let last = sources.last, last.source == "none", last.at > playing.last!.at { break }
            RunLoop.current.run(until: Date().addingTimeInterval(1))
        }
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        let after = try ArtProofCheck.watch(app: app, face: face, name: "\(name)-after", test: self, looks: 5, gap: 0.3, box: box)
        let stillOpen = after.filter(isOpen).count
        print("MOUTH-PROOF \(name): open in \(stillOpen) of \(after.count) looks after the audio ended, "
              + "\(String(format: "%.1f", Date().timeIntervalSince(firstAt))) s after the first open")
        XCTAssertEqual(stillOpen, 0, "her mouth stayed open after the audio ended: \(after.map { $0.mouthState ?? "closed" })")
    }

    /// The trace's "shape source=..." lines: when (the app's wall clock, seconds since 1970) and what fed her mouth.
    private func mouthSources(_ name: String) -> [(at: Date, source: String)] {
        let path = "/tmp/amika-mouth-trace-\(name).txt"
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ")
            guard parts.count >= 3, parts[1] == "shape", parts[2].hasPrefix("source="),
                  let t = Double(parts[0]) else { return nil }
            return (Date(timeIntervalSince1970: t), String(parts[2].dropFirst("source=".count)))
        }
    }

    /// What fed her mouth at `date` by the trace (its latest line before then), nil when the trace has none.
    private static func source(in trace: [(at: Date, source: String)], at date: Date) -> String? {
        trace.last { $0.at <= date }?.source
    }

    /// `-AmikaUITestArtPackDelete` calls ArtPackReceiver.deleteAll, which is what the iPhone's art_pack_delete and the
    /// Watch's own Delete All call: the placeholder is back, and stays after a relaunch.
    func testF_DeletingTheArtBringsThePlaceholderBack() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        _ = try launchWithPack(["-AmikaPetState", "idle"], name: "art-proof-watch-before-delete").0.terminate()
        var app = launch(["-AmikaPetState", "idle", "-AmikaUITestArtPackDelete"])
        var seen = try ArtProofCheck.look(app: app, face: face(app), name: "art-proof-watch-home-after-delete", test: self)
        XCTAssertLessThan(seen.head, 0.01, "the pack's art is still on the Watch after the delete: \(seen)")
        app.terminate()
        app = launch(["-AmikaPetState", "idle"])
        seen = try ArtProofCheck.look(app: app, face: face(app), name: "art-proof-watch-relaunched-after-delete", test: self)
        XCTAssertLessThan(seen.head, 0.01, "the pack's art came back after a relaunch: \(seen)")
    }
}
