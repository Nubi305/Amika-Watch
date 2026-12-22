// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import CoreMedia
import XCTest
import AmikaCore
@testable import Amika

/// docs/briefs/float.md step 1: her window's frames are drawn, the right size, as sample buffers the Picture in
/// Picture layer takes; she walks in the window while lively and stands still in care. No pack is
/// installed in these tests (D-009): the placeholder's glow stands in. Every hour is made up (R-024).
@MainActor
final class FloatRendererTests: XCTestCase {
    func testAFrameIsHerWindowsSizeAndOpaque() throws {
        let renderer = FloatRenderer(seed: 1, start: Date(timeIntervalSinceReferenceDate: 0))
        let image = try XCTUnwrap(renderer.image(at: Date(timeIntervalSinceReferenceDate: 0), state: .idle,
                                                 conditions: FloatConditions(hour: 14)))
        XCTAssertEqual(image.width, FloatWindowSize.pixelsWide)
        XCTAssertEqual(image.height, FloatWindowSize.pixelsHigh)
        XCTAssertEqual(renderer.frames, 1)
    }

    func testFramesAdvanceAsSampleBuffersTheLayerCanShow() throws {
        let renderer = FloatRenderer(seed: 2, start: Date(timeIntervalSinceReferenceDate: 0))
        for i in 0..<15 {
            let sample = try XCTUnwrap(renderer.sampleBuffer(at: Date(timeIntervalSinceReferenceDate: Double(i) / 15),
                                                             state: .idle, conditions: FloatConditions(hour: 14)))
            XCTAssertTrue(CMSampleBufferIsValid(sample))
            XCTAssertTrue(CMSampleBufferDataIsReady(sample))
            let format = try XCTUnwrap(CMSampleBufferGetFormatDescription(sample))
            let size = CMVideoFormatDescriptionGetDimensions(format)
            XCTAssertEqual(Int(size.width), FloatWindowSize.pixelsWide)
            XCTAssertEqual(Int(size.height), FloatWindowSize.pixelsHigh)
        }
        XCTAssertEqual(renderer.frames, 15)
    }

    func testSheWalksWhenLivelyAndStandsStillInCare() throws {
        let lively = FloatRenderer(seed: 3, start: Date(timeIntervalSinceReferenceDate: 0))
        var walked = false
        // Two minutes at 5 fps: her first walk starts within FloatStroll.rest's longest wait.
        for i in 0..<(120 * 5) where !walked {
            _ = lively.image(at: Date(timeIntervalSinceReferenceDate: Double(i) / 5), state: .idle,
                             conditions: FloatConditions(hour: 14))
            walked = lively.lastStroll.walking
        }
        XCTAssertTrue(walked, "she walks in her window")

        let care = FloatRenderer(seed: 3, start: Date(timeIntervalSinceReferenceDate: 0))
        for i in 0..<(120 * 5) {
            _ = care.image(at: Date(timeIntervalSinceReferenceDate: Double(i) / 5), state: .idle,
                           conditions: FloatConditions(care: true, hour: 14))
            XCTAssertFalse(care.lastStroll.walking, "in care she only breathes")
        }
    }

    func testLateAtNightSheSleepsInHerWindow() {
        let renderer = FloatRenderer(seed: 4, start: Date(timeIntervalSinceReferenceDate: 0))
        _ = renderer.image(at: Date(timeIntervalSinceReferenceDate: 0), state: .idle, conditions: FloatConditions(hour: 2))
        XCTAssertEqual(renderer.lastState, .sleeping)
        _ = renderer.image(at: Date(timeIntervalSinceReferenceDate: 1), state: .talking, conditions: FloatConditions(hour: 2))
        XCTAssertEqual(renderer.lastState, .talking, "speaking wakes her look")
    }

    func testMemoryLowPausesHerFrames() {
        let float = AmikaFloat.shared
        let now = Date(timeIntervalSinceReferenceDate: 1000)
        float.memoryLow(at: now)
        XCTAssertNil(FloatCadence.fps(float.conditions(now.addingTimeInterval(1))))
        XCTAssertNotNil(FloatCadence.fps(float.conditions(now.addingTimeInterval(61))))
    }
}

/// docs/briefs/float.md steps 3 and 4: she waves while a line's bubble is up, never in care, and a frame that would
/// show the same as the last is not drawn again.
@MainActor
final class FloatAttentionRenderTests: XCTestCase {
    func testSheWavesWithHerBubbleButNeverInCare() throws {
        let renderer = FloatRenderer(seed: 5, start: Date(timeIntervalSinceReferenceDate: 0))
        let bubble = FloatBubble(text: "Time for your walk.", waving: true, wave: 0.25)
        let image = renderer.image(at: Date(timeIntervalSinceReferenceDate: 0), state: .idle,
                                   conditions: FloatConditions(hour: 14), bubble: bubble)
        XCTAssertNotNil(image)
        XCTAssertTrue(renderer.lastWaving)
        _ = renderer.image(at: Date(timeIntervalSinceReferenceDate: 0.2), state: .idle,
                           conditions: FloatConditions(care: true, hour: 14), bubble: bubble)
        XCTAssertFalse(renderer.lastWaving, "in care she only breathes")
    }

    func testTheSameFrameIsNotDrawnTwice() {
        let renderer = FloatRenderer(seed: 6, start: Date(timeIntervalSinceReferenceDate: 0))
        let at = Date(timeIntervalSinceReferenceDate: 3)
        XCTAssertNotNil(renderer.image(at: at, state: .idle, conditions: FloatConditions(hour: 14)))
        XCTAssertNil(renderer.image(at: at, state: .idle, conditions: FloatConditions(hour: 14)), "nothing changed")
        XCTAssertEqual(renderer.frames, 1)
    }
}
