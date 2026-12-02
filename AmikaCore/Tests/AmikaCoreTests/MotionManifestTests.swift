import Foundation
import Testing

@testable import AmikaCore

// The fixture is written by Amika Studio's own test (amika-watch-bridge/tests/test_studio_motion.py,
// UPDATE_FIXTURES=1) from a run on a drawn stand-in: Python writes it, Swift reads it.
private func motionFixture() throws -> Data {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/studio/motion_manifest", withExtension: "json"))
    return try Data(contentsOf: url)
}

private func edited(_ change: (inout [String: Any]) -> Void) throws -> Data {
    var object = try #require(try JSONSerialization.jsonObject(with: try motionFixture()) as? [String: Any])
    change(&object)
    return try JSONSerialization.data(withJSONObject: object)
}

@Suite("Motion manifest (amika-motion/1)")
struct MotionManifestTests {
    @Test func decodesWhatTheStudioWrites() throws {
        let m = try MotionManifest.decode(try motionFixture())
        #expect(m.schema == MotionManifest.schemaV1)
        #expect(m.target == "watch-41" && m.canvas.width == 260 && m.fps == 15)
        #expect(m.clips.map(\.id) == ["idle_breath", "laugh", "nod_yes"])
        #expect(m.background == "#000000" && m.fitsBudget)
        let idle = try #require(m.clips.first)
        #expect(idle.kind == .loop && idle.alpha == .none && idle.startsOnRest && idle.endsOnRest)
        #expect(idle.mouthTrack.count == idle.frameCount)
        #expect(idle.faceSimilarity.min <= idle.faceSimilarity.mean)
    }

    @Test func picksLoopsByPetStateAndGesturesByCue() throws {
        let m = try MotionManifest.decode(try motionFixture())
        #expect(m.loop(for: .idle)?.id == "idle_breath")
        #expect(m.loop(for: .idle, variant: -3)?.id == "idle_breath")
        #expect(m.loop(for: .talking) == nil)
        #expect(m.gesture(cue: "yes")?.id == "nod_yes")
        #expect(m.gesture(cue: "laugh")?.id == "laugh")
        #expect(m.gesture(cue: "moonwalk") == nil)
        #expect(m.assetName("nod_yes.mp4") == "amika_motion_watch-41_nod_yes")
    }

    @Test func framesWrapForLoopsAndHoldForGestures() throws {
        let m = try MotionManifest.decode(try motionFixture())
        let idle = try #require(m.loop(for: .idle))
        let nod = try #require(m.gesture(cue: "yes"))
        #expect(idle.frameIndex(at: 0) == 0)
        #expect(idle.frameIndex(at: Double(idle.frameCount - 1) / idle.fps) == 0)  // last frame == first: wraps
        #expect(nod.frameIndex(at: 1000) == nod.frameCount - 1)
        #expect(nod.frameIndex(at: -1) == 0)
        #expect(nod.finished(at: nod.duration) && !nod.finished(at: 0) && !idle.finished(at: 1000))
    }

    @Test func mouthFollowsTheTrackUnlessTheClipShowsItsOwnMouth() throws {
        let m = try MotionManifest.decode(try motionFixture())
        let idle = try #require(m.loop(for: .idle))
        let laugh = try #require(m.gesture(cue: "laugh"))
        #expect(idle.mouthOffset(frame: 0) == .zero)
        let row = idle.mouthTrack[5]
        #expect(idle.mouthOffset(frame: 5) == MotionManifest.MouthOffset(dx: row[0], dy: row[1], scale: row[2]))
        #expect(idle.mouthOffset(frame: 10_000) != nil)  // clamped to the last frame
        #expect(laugh.mouthOffset(frame: 3) == nil)
    }

    @Test func refusesAnotherSchema() throws {
        let data = try edited { $0["schema"] = "amika-motion/2" }
        #expect(throws: MotionManifest.LoadError.wrongSchema("amika-motion/2")) { try MotionManifest.decode(data) }
    }

    @Test func refusesBrokenPromises() throws {
        let data = try edited { object in
            var clips = object["clips"] as! [[String: Any]]
            clips[0]["ends_on_rest"] = false
            clips[1]["file"] = "../escape.mp4"
            clips[2]["mouth_track"] = [[0.0, 0.0, 1.0]]
            clips[2]["alpha"] = "packed_right"
            object["clips"] = clips
            object["bytes_total"] = 1
        }
        do {
            _ = try MotionManifest.decode(data)
            Issue.record("a broken manifest was accepted")
        } catch let MotionManifest.LoadError.broken(problems) {
            #expect(problems.contains("idle_breath: does not start and end on rest"))
            #expect(problems.contains("laugh: file name"))
            #expect(problems.contains("nod_yes: mouth_track length"))
            #expect(problems.contains("nod_yes: Watch clips have no alpha"))
            #expect(problems.contains("bytes_total"))
        }
    }

    @Test func overBudgetIsReported() throws {
        let data = try edited { $0["budget_bytes"] = 10 }
        #expect(try MotionManifest.decode(data).fitsBudget == false)
    }
}
