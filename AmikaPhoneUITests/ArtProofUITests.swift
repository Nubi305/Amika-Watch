// Runs on the macOS runner (.github/workflows/art-proof.yml); not compiled in the Linux container.
import XCTest

/// The art-pack proof on the iPhone (docs/ALIVE.md "Proof on a simulator"): the app, on a simulator, talks to a real
/// Bridge on the runner (mock brain, a made-up key, ART_PACK_DIR = the made-up pack of art/proofpack.py), downloads
/// the pack and draws it on Home. Nothing stands in for the Bridge: the requests go over HTTP to 127.0.0.1.
///
/// The workflow runs two phases and says which in AMIKA_ART_PROOF (ArtProofCheck.mode):
/// - "nopack": the Bridge serves no pack. testA passes (the placeholder), and testB must FAIL: that it can is the
///   proof that the check is real.
/// - "pack": testB to testE pass.
/// Anywhere else (ci.yml) every test here is skipped.
final class ArtProofUITests: XCTestCase {
    /// The workflow starts the Bridge on this port with this key. A made-up string, not a secret.
    static let bridgeURL = "http://127.0.0.1:8765"
    static let bridgeKey = "art-proof-made-up-key-0123456789abcdef"

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // -amika.bridgeURL is the app's own UserDefaults key, set for this launch by the argument domain.
        app.launchArguments = ["-amika.bridgeURL", Self.bridgeURL, "-AmikaUITestBridgeKey", Self.bridgeKey] + extra
        addUIInterruptionMonitor(withDescription: "system alert") { alert in
            for label in ["Don’t Allow", "Don't Allow", "Not Now", "OK", "Allow"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app.launch()
        return app
    }

    private func face(_ app: XCUIApplication) throws -> XCUIElement {
        Tabs.open("Amika", in: app)
        let face = app.descendants(matching: .any)["amikaFace"].firstMatch
        XCTAssertTrue(face.waitForExistence(timeout: 30), "no face on Home")
        return face
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
    }

    /// Settings > Save & Test Connection: the real health check, which starts the art download when it succeeds.
    private func connect(_ app: XCUIApplication) {
        SettingsNav.open(.bridge, in: app)
        let button = app.buttons["Save & Test Connection"]
        XCTAssertTrue(button.waitForExistence(timeout: 15), "no Save & Test Connection in Settings")
        button.tap()
        let connected = labelled(app, "Connected (Bridge")
        let up = connected.waitForExistence(timeout: 30)
        if !up {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "art-proof-phone-not-connected"
            shot.lifetime = .keepAlways
            add(shot)
        }
        XCTAssertTrue(up, "the app did not reach the Bridge at \(Self.bridgeURL)")
    }

    /// Home with the pack's art: already kept from an earlier test, or downloaded now.
    private func homeWithPack(_ app: XCUIApplication, name: String) throws -> XCUIElement {
        var home = try face(app)
        if try ArtProofCheck.wait(app: app, face: home, name: "\(name)-kept", test: self, timeout: 3, until: \.showsPack).showsPack {
            return home
        }
        connect(app)
        home = try face(app)
        let seen = try ArtProofCheck.wait(app: app, face: home, name: name, test: self, timeout: 60, until: \.showsPack)
        XCTAssertTrue(seen.showsPack, "Home does not show the pack's art 60 s after the Bridge answered: \(seen)")
        return home
    }

    /// Settings > Amika > "Amika's art" row (ArtPackRow).
    private func artRow(_ app: XCUIApplication, says text: String) -> Bool {
        SettingsNav.open(.appearance, in: app)  // her look's section, first in Appearance (first-run brief)
        let row = labelled(app, text)
        for _ in 0..<12 where !row.exists { app.swipeUp() }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "art-proof-phone-settings-\(text.replacingOccurrences(of: " ", with: "-"))"
        shot.lifetime = .keepAlways
        add(shot)
        return row.exists
    }

    // MARK: - no pack on the Bridge

    func testA_WithNoPackOnTheBridgeThePlaceholderShows() throws {
        _ = try ArtProofCheck.skipUnlessProof("nopack")
        let app = launch(["-AmikaPetState", "idle"])
        connect(app)
        let home = try face(app)
        // Long enough for a download to have happened if there were anything to download.
        RunLoop.current.run(until: Date().addingTimeInterval(10))
        let seen = try ArtProofCheck.look(app: app, face: home, name: "art-proof-phone-home-no-pack", test: self)
        XCTAssertLessThan(seen.head, 0.01, "the pack's art is on Home though the Bridge serves none: \(seen)")
        XCTAssertNil(seen.eyeState, "a pack eye state is on Home though the Bridge serves none: \(seen)")
        XCTAssertTrue(artRow(app, says: "Not imported"), "Settings does not say her art is not imported")
    }

    // MARK: - the pack

    /// In the "nopack" phase this test must fail (the workflow checks that it does).
    func testB_HomeShowsThePackFromTheBridge() throws {
        _ = try ArtProofCheck.skipUnlessProof()
        let app = launch(["-AmikaPetState", "idle"])
        connect(app)
        let home = try face(app)
        let seen = try ArtProofCheck.wait(app: app, face: home, name: "art-proof-phone-home-pack", test: self, timeout: 60, until: \.showsPack)
        XCTAssertTrue(seen.showsPack, "Home does not show the pack's art 60 s after the Bridge answered: \(seen)")
        XCTAssertNotNil(seen.eyeState, "the pack's head is there but none of its eye states: \(seen)")
        XCTAssertTrue(artRow(app, says: "From your Mac"), "Settings does not say the art came from the Mac")
    }

    /// The pack survives a relaunch, and she blinks on it: with -AmikaAliveBlinkTest only the eyes move
    /// (AliveBlinkCheck, on the pack's art), and both the open and the closed eye layers are drawn.
    func testC_SheBlinksOnThePacksArt() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let app = launch(["-AmikaPetState", "idle", "-AmikaAliveBlinkTest"])
        let home = try homeWithPack(app, name: "art-proof-phone-blink-start")
        try AliveBlinkCheck.run(app: app, face: home, name: "phone-pack", test: self)
        let states = try ArtProofCheck.watch(app: app, face: home, name: "art-proof-phone-blink", test: self, looks: 10, gap: 0.37)
        XCTAssertTrue(states.allSatisfy(\.showsPack), "the pack's art left the screen while she blinked")
        let eyes = Set(states.compactMap(\.eyeState))
        print("ART-PROOF phone blink eye states seen: \(eyes.sorted())")
        XCTAssertTrue(eyes.contains("open"), "the open eyes were never drawn: \(eyes)")
        XCTAssertTrue(eyes.contains("closed"), "the closed-eyes layer was never drawn: \(eyes)")
    }

    /// The off-wrist path (PhoneStreamVoice) with a made-up streamed reply (DEBUG -AmikaUITestMouthStreamedReply: ten
    /// sentences of a buzz in syllables, about 56 s): before this branch her mouth only flapped on a timer here.
    /// D1/D2 run before testD_ and testE (which deletes the pack), so the pack is still kept.
    func testD1_HerMouthFollowsAMadeUpStreamedReply() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let app = launch(["-AmikaPetState", "idle", "-AmikaUITestMouthStreamedReply", "8"]
                     + Self.mouthTrace("mouth-proof-phone-stream"))
        let home = try homeWithPack(app, name: "mouth-proof-phone-stream-start")
        try mouthFollowsAudio(app, home, name: "mouth-proof-phone-stream", seconds: 58)
    }

    /// A streamed sentence that came without her voice, read by the system voice (DEBUG -AmikaUITestMouthStreamedWords).
    func testD2_HerMouthFollowsTheSystemVoice() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let app = launch(["-AmikaPetState", "idle", "-AmikaUITestMouthStreamedWords", "8"]
                     + Self.mouthTrace("mouth-proof-phone-words"))
        let home = try homeWithPack(app, name: "mouth-proof-phone-words-start")
        try mouthFollowsAudio(app, home, name: "mouth-proof-phone-words", seconds: 120, firstWait: 90)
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

    /// While she talks (the talking state, no voice playing: the director's own flap) the mouth layer opens and closes.
    func testD_HerMouthMovesWhileSheTalks() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let app = launch(["-AmikaPetState", "talking"])
        let home = try homeWithPack(app, name: "art-proof-phone-talk-start")
        let states = try ArtProofCheck.watch(app: app, face: home, name: "art-proof-phone-talk", test: self, looks: 24, gap: 0.11)
        XCTAssertTrue(states.allSatisfy(\.showsPack), "the pack's art left the screen while she talked")
        let open = states.filter { $0.mouthState == "a" }.count
        let closed = states.filter { $0.mouthState == nil }.count
        print("ART-PROOF phone talk: mouth open in \(open) looks, closed in \(closed), of \(states.count)")
        XCTAssertGreaterThan(open, 0, "the open-mouth layer was never drawn while she talked")
        XCTAssertGreaterThan(closed, 0, "her mouth never closed while she talked")
    }

    /// Delete All My Amika Data removes the downloaded pack: the placeholder is back.
    func testE_DeleteAllBringsThePlaceholderBack() throws {
        _ = try ArtProofCheck.skipUnlessProof("pack")
        let app = launch(["-AmikaPetState", "idle"])
        _ = try homeWithPack(app, name: "art-proof-phone-before-delete")

        SettingsNav.open(.privacy, in: app)
        let button = app.buttons["deleteAllButton"]
        for _ in 0..<14 where !(button.exists && button.isHittable) { app.swipeUp() }
        XCTAssertTrue(button.exists && button.isHittable, "Delete All is missing from Settings")
        button.tap()
        let alert = app.alerts["Delete All My Amika Data?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        var field = alert.textFields.firstMatch
        let deadline = Date().addingTimeInterval(10)
        while !field.exists && Date() < deadline {
            if app.textFields.firstMatch.exists { field = app.textFields.firstMatch; break }
            Thread.sleep(forTimeInterval: 0.25)
        }
        XCTAssertTrue(field.exists, "the alert must ask to type DELETE")
        field.tap()
        // A fresh simulator's first keyboard can show a typing tip; the workflow turns it off (simctl defaults), and
        // it is tapped here only while it is there and hittable (run 46999081091: XCTest's interruption handling
        // took it away under the tap).
        let tip = app.buttons["Continue"]
        if tip.waitForExistence(timeout: 2), tip.isHittable { tip.tap() }
        field.typeText("DELETE")
        alert.buttons["Delete"].tap()
        // The real Bridge answers the delete (mock brain); its line is shown under the button.
        let said = labelled(app, "All Amika data deleted").waitForExistence(timeout: 30)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "art-proof-phone-delete-all-answer"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(said, "Delete All did not say 'All Amika data deleted'")

        let home = try face(app)
        let seen = try ArtProofCheck.look(app: app, face: home, name: "art-proof-phone-home-after-delete", test: self)
        XCTAssertLessThan(seen.head, 0.01, "the pack's art is still on Home after Delete All: \(seen)")
        XCTAssertNil(seen.eyeState, "a pack eye state is still on Home after Delete All: \(seen)")
        XCTAssertTrue(artRow(app, says: "Not imported"), "Settings does not say her art is not imported after Delete All")
    }
}

/// The tab bar minimizes while a screen scrolls down (PhoneViews.swift: .tabBarMinimizeBehavior(.onScrollDown)), and
/// then only the current tab shows (run 47004745570: no "Amika" tab after scrolling Settings to Delete All). A user
/// scrolls back up to bring the tabs back; so does this.
///
/// ci-green (run 50477846239): EasySetup's Light and Dark audits ended "no Settings tab, even after scrolling back up"
/// about 7 s after Home's audits, with the tab bar printed whole at (0, 791, 402, 83): six quick swipes were the whole
/// wait. Now it polls for the tab, bounded at 600 s (R-97200): a swipe down while it is missing (the minimized bar), a
/// tap on the bar's collapsed button (it opens the bar), else a short wait; and it prints what the bar held if not.
enum Tabs {
    /// app-pro step 2: what the Camera tab held is Settings > Camera & Eyes (EyesScreen, titled "Eyes").
    static let eyes = "Eyes"

    /// Settings > Camera & Eyes, from wherever the app is: Settings' root, its row (reached by short drags), the screen.
    static func openEyes(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        SettingsNav.root(in: app, file: file, line: line)
        let row = app.buttons["settingsEyes"].firstMatch
        let reached = Reach.element(row, in: app, drags: 20, below: { true })  // Settings' last row, under the groups
        XCTAssertTrue(reached, "no Camera & Eyes row in Settings", file: file, line: line)
        guard reached else { return }
        row.tap()
        let title = app.navigationBars[eyes].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 600), "Settings > Camera & Eyes did not open", file: file, line: line)
    }

    static func open(_ name: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        if name == eyes { return openEyes(in: app, file: file, line: line) }
        let tab = app.tabBars.buttons[name]
        let started = Date()
        var swipes = 0, waits = 0, expands = 0
        while !(tab.exists && tab.isHittable), Date().timeIntervalSince(started) < 600 {
            let collapsed = app.tabBars.buttons.matching(NSPredicate(format: "value == %@", "Collapsed")).firstMatch
            if collapsed.exists, collapsed.isHittable, expands < 3 {
                collapsed.tap(); expands += 1
            } else if swipes < 6 {
                app.swipeDown(); swipes += 1
            } else {
                _ = tab.waitForExistence(timeout: 5); waits += 1
            }
        }
        if swipes + waits + expands > 0 || !tab.isHittable {
            let bar = app.tabBars.buttons.allElementsBoundByIndex.map { "'\($0.label)' value='\($0.value ?? "")' \($0.frame) hittable \($0.isHittable)" }
            print("TABS open \(name): \(swipes) swipe(s), \(expands) expand(s), \(waits) wait(s), \(Int(Date().timeIntervalSince(started))) s; bar: \(bar)")
        }
        XCTAssertTrue(tab.exists && tab.isHittable, "no \(name) tab, even after scrolling back up", file: file, line: line)
        tab.tap()
    }
}
