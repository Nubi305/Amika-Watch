// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import XCTest
import AmikaCore
@testable import Amika

/// docs/briefs/float.md step 2: the person's switch (R-016) starts and stops her window's frames; "Amika, come with
/// me" is a closed set of sayings. Waits poll, bounded at 600 s (R-97200).
@MainActor
final class FloatSwitchTests: XCTestCase {
    override func tearDown() async throws {
        FloatSwitch.set(false)
    }

    func testTheSwitchStartsAndStopsHerFrames() async throws {
        // Home's inline layer on screen, the app in front: the loop may run (review-61).
        AmikaFloat.shared.sceneChanged(background: false)
        AmikaFloat.shared.inlineChanged(shown: true)
        FloatSwitch.set(false)
        XCTAssertFalse(AmikaFloat.shared.driving)
        let before = AmikaFloat.shared.framesDrawn
        FloatSwitch.set(true)
        XCTAssertTrue(FloatSwitch.on)
        XCTAssertTrue(AmikaFloat.shared.driving, "on: her frames are fed to the layer")
        let started = Date()
        while AmikaFloat.shared.framesDrawn <= before && Date().timeIntervalSince(started) < 600 {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertGreaterThan(AmikaFloat.shared.framesDrawn, before, "a frame is drawn once she is let out")
        FloatSwitch.set(false)
        XCTAssertFalse(FloatSwitch.on)
        XCTAssertFalse(AmikaFloat.shared.driving, "off: no more frames")
    }

    /// review-61 MUST 3: the switch alone does not run the loop; only while she floats or Home's layer shows in front.
    func testTheLoopStopsWhenNobodyCanSeeHer() {
        let float = AmikaFloat.shared
        FloatSwitch.set(true)
        float.sceneChanged(background: false)
        float.inlineChanged(shown: true)
        XCTAssertTrue(float.driving)
        float.inlineChanged(shown: false)
        XCTAssertFalse(float.driving, "Home's layer off screen and not floating: no frames")
        float.inlineChanged(shown: true)
        XCTAssertTrue(float.driving)
        float.sceneChanged(background: true)
        XCTAssertFalse(float.driving, "in the background, not floating: no frames")
        float.sceneChanged(background: false)
        XCTAssertTrue(float.driving)
    }

    /// review-61 re-check, step 7: "come with me" typed in Chat (Home's layer off screen, so no frame loop) never
    /// opens the window later when Home appears: it starts at once or gives up at once, with her line.
    func testComeWithMeFromChatNeverOpensTheWindowLater() {
        let float = AmikaFloat.shared
        FloatSwitch.set(false)
        float.sceneChanged(background: false)
        float.inlineChanged(shown: false)
        let told = ToldLines()
        float.start { told.lines.append($0) }
        XCTAssertTrue(FloatSwitch.on, "the ask turns the switch on")
        XCTAssertFalse(float.driving, "Chat: Home's layer is off screen, no frames")
        XCTAssertFalse(float.startPending, "nothing is left waiting to open the window later")
        XCTAssertTrue(told.lines.isEmpty || told.lines == [FloatSwitchText.comingWhenYouLeave]
                      || told.lines == [FloatSwitchText.cannotFloat], "\(told.lines)")
        // Home appears long after: the loop runs, and the old ask does nothing.
        float.inlineChanged(shown: true)
        _ = float.tick(Date())
        XCTAssertFalse(float.startPending)
        XCTAssertLessThanOrEqual(told.lines.count, 1, "said once")
    }

    /// Her checkup's float line reads what happened on the phone: leaving the app with the switch on is counted, and
    /// the window opening right after counts as opened; the record is kept for this build.
    func testLeavingTheAppIsRecordedForHerCheckup() {
        let float = AmikaFloat.shared
        guard float.supported else { return }  // the simulator offers Picture in Picture; a phone without it has no line
        FloatSwitch.set(true)
        float.sceneChanged(background: false)
        let before = float.record
        float.sceneChanged(background: true)
        float.started()
        XCTAssertEqual(float.record.leaves, before.leaves + 1)
        XCTAssertEqual(float.record.opened, before.opened + 1)
        XCTAssertEqual(AmikaFloat.loadRecord(), float.record, "kept, for this build")
        float.sceneChanged(background: false)
        float.stopped()
    }

    func testComeWithMeIsNeverAnOrdinarySentence() {
        XCTAssertTrue(FloatAsk.matches("Amika, come with me"))
        XCTAssertFalse(FloatAsk.matches("I want to disappear, come with me"))
    }
}

/// What she said in the chat after "come with me".
@MainActor
final class ToldLines {
    var lines: [String] = []
}
