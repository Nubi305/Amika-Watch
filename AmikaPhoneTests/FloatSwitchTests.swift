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

    func testComeWithMeIsNeverAnOrdinarySentence() {
        XCTAssertTrue(FloatAsk.matches("Amika, come with me"))
        XCTAssertFalse(FloatAsk.matches("I want to disappear, come with me"))
    }
}
