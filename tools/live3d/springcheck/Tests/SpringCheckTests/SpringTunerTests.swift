import Foundation
import Testing
import Live3DTune
import AmikaCore

// The spring tuner (round 3, item 2) on the script-made test rig (TestRig.vrm, made-up test data, not her model; D-009).
// Untuned, its loose springs pass none of MOTION_SPEC's turn checks; tuned they pass 12 of 21: 5 of the hair's 9 and
// 7 of the skirt's 12. The checks it still fails are roll and pitch turns that barely move a chain hanging along the
// turn's axis (lag near 0), which no stiffness or drag changes. Measured on Linux at VRMKit's 60 Hz, on this one rig:
// the count says nothing about her own model, which is tuned on import.
//
// The repository keeps the tune's choices (TestRig_tuning.json), not a second copy of the rig: the tuned file is
// rebuilt from them. Running the whole grid again takes a minute or more in a debug build, so it runs only with
// LIVE3D_FULL_TUNE=1 (ci.yml's rest shard); check_all tunes the script-made placeholder instead (ImportTuneTests).

let rigTuningURL = live3d.appendingPathComponent("TestRig_tuning.json")
let rigTuning: SpringTuner.Tuning = {
    // A missing or broken file fails every test that uses it, with this message.
    guard let data = try? Data(contentsOf: rigTuningURL),
          let t = try? JSONDecoder().decode(SpringTuner.Tuning.self, from: data) else {
        fatalError("unreadable: \(rigTuningURL.path)")
    }
    return t
}()
/// The tuned rig, rebuilt from the stored choices into a file of this test run's own.
let tunedRig: String = {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("springcheck-\(ProcessInfo.processInfo.processIdentifier)-tuned-rig.vrm")
    do {
        let source = try Data(contentsOf: URL(fileURLWithPath: testRig))
        try SpringTuner.apply(rigTuning.choices, to: source).write(to: url)
    } catch { fatalError("could not rebuild the tuned rig: \(error)") }
    return url.path
}()
let fullTune = ProcessInfo.processInfo.environment["LIVE3D_FULL_TUNE"] == "1"

@Suite("Spring tuner: the script-made test rig") struct SpringTunerTests {
    func load(_ path: String) throws -> Data { try Data(contentsOf: URL(fileURLWithPath: path)) }

    @Test func theUntunedRigFailsTheBars() async throws {
        let checks = try await SpringTuner.measure(try load(testRig))
        // 3 hair locks off the head, 4 skirt panels off the hips; three turns each.
        #expect(checks.count == 21)
        #expect(checks.filter { $0.driver == "head" }.count == 9)
        #expect(checks.filter(\.passes).isEmpty)
    }

    @Test func theStoredTuningRebuildsTheTunersBytes() throws {
        #expect(rigTuning.choices.count == 7)
        let tuned = try SpringTuner.apply(rigTuning.choices, to: try load(testRig))
        // JSONSerialization writes numbers its own way on each platform; the hash was taken on Linux.
        #if os(Linux)
        #expect(CrisisScreenSHA256.hex(tuned) == rigTuning.sha256)
        #endif
        _ = try VRMModelCheck.check(tuned)
    }

    @Test func theTunedRigPasses12Of21() async throws {
        let checks = try await SpringTuner.measure(try load(tunedRig))
        let hair = checks.filter { $0.driver == "head" }
        for c in checks where !c.passes {
            print("tuned rig fails: \(c.name) \(c.driver) \(c.axis) lag \(c.lag.map { Int($0 * 1000) } ?? -1) ms, "
                  + "overshoots \(c.overshoots), settled \(c.settle) s, peak \(c.peak)")
        }
        #expect(checks.filter(\.passes).count >= 12)
        #expect(hair.filter(\.passes).count >= 5)
        #expect(checks.filter { $0.driver != "head" && $0.passes }.count >= 7)
        // The hair's lag sits in the bar: its median.
        let lags = hair.compactMap(\.lag).sorted()
        #expect(SpringTuner.Bars.lag.contains(lags[lags.count / 2]))
        // Nothing the tuner chose overshoots the peak bar or fails to settle.
        for c in checks { #expect(c.settle <= SpringTuner.Bars.settle && c.peak <= SpringTuner.Bars.peakOfChain, "\(c.name) \(c.axis)") }
    }

    @Test(.enabled(if: fullTune, "LIVE3D_FULL_TUNE=1: the whole grid, minutes in a debug build"))
    func tuningLeavesTheInputAloneAndMatchesTheStoredTuning() async throws {
        let input = try load(testRig)
        let copy = input
        let result = try await SpringTuner.tune(input)
        #expect(input == copy)
        #expect(result.passingBefore == 0)
        #expect(result.passingAfter == 12)
        #expect(result.choices.count == 7)
        // Only the springs' stiffness and drag change: the binary chunk and the rest of the JSON are as they were.
        let a = try GLBFile.parse(input), b = try GLBFile.parse(result.tuned)
        #expect(a.bin == b.bin)
        func stripped(_ json: Data) throws -> NSDictionary {
            var root = try #require(try JSONSerialization.jsonObject(with: json) as? [String: Any])
            var ext = try #require(root["extensions"] as? [String: Any])
            var sb = try #require(ext["VRMC_springBone"] as? [String: Any])
            let springs = try #require(sb["springs"] as? [[String: Any]])
            sb["springs"] = springs.map { s -> [String: Any] in
                var s = s
                s["joints"] = (s["joints"] as? [[String: Any]] ?? []).map { j -> [String: Any] in
                    var j = j
                    j["stiffness"] = nil
                    j["dragForce"] = nil
                    return j
                }
                return s
            }
            ext["VRMC_springBone"] = sb
            root["extensions"] = ext
            return root as NSDictionary
        }
        #expect(try stripped(a.json) == stripped(b.json))
        // What a run of the tuner chooses is what the repository holds, and on Linux the same bytes.
        #expect(result.choices == rigTuning.choices)
        #if os(Linux)
        #expect(CrisisScreenSHA256.hex(result.tuned) == rigTuning.sha256)
        #endif
        // And the model still passes VRMKit's own reading and the import check.
        _ = try VRMModelCheck.check(result.tuned)
    }
}
