import Foundation
import Testing
import Live3DTune
import AmikaCore

// The spring tuner (round 3, item 2) on pixiv's VRoid sample, both made-up test data, neither her model (D-009).
// Untuned, its long springs pass none of MOTION_SPEC's turn checks; tuned they pass 33 of 36: 21 of the long hair's 24
// and all 12 of the clothes' (round 4: cloth also tries stiffness down to x0.15 and drag up to 0.5). Measured on Linux
// at VRMKit's 60 Hz, on this one sample: the count says nothing about her own model, which is tuned on import.
//
// The repository keeps the tune's choices (VRM1_Constraint_Twist_Sample_tuning.json, 1 KB), not a second 10.8 MB copy
// (review-52): the tuned file is rebuilt from them. Running the whole grid again takes minutes in a debug build, so it
// runs only with LIVE3D_FULL_TUNE=1 (ci.yml's rest shard); check_all tunes the script-made placeholder instead
// (ImportTuneTests).

let sampleTuningURL = live3d.appendingPathComponent("VRM1_Constraint_Twist_Sample_tuning.json")
let sampleTuning: SpringTuner.Tuning = {
    // A missing or broken file fails every test that uses it, with this message.
    guard let data = try? Data(contentsOf: sampleTuningURL),
          let t = try? JSONDecoder().decode(SpringTuner.Tuning.self, from: data) else {
        fatalError("unreadable: \(sampleTuningURL.path)")
    }
    return t
}()
/// The tuned sample, rebuilt from the stored choices into a file of this test run's own.
let tunedSample: String = {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("springcheck-\(ProcessInfo.processInfo.processIdentifier)-tuned-sample.vrm")
    do {
        let source = try Data(contentsOf: URL(fileURLWithPath: twistSample))
        try SpringTuner.apply(sampleTuning.choices, to: source).write(to: url)
    } catch { fatalError("could not rebuild the tuned sample: \(error)") }
    return url.path
}()
let fullTune = ProcessInfo.processInfo.environment["LIVE3D_FULL_TUNE"] == "1"

@Suite("Spring tuner: pixiv's VRoid sample") struct SpringTunerTests {
    func load(_ path: String) throws -> Data { try Data(contentsOf: URL(fileURLWithPath: path)) }

    @Test func theUntunedSampleFailsTheBars() async throws {
        let checks = try await SpringTuner.measure(try load(twistSample))
        // 8 long hair springs off the head, 2 tops off the hips, 2 sleeves off the shoulders; three turns each.
        #expect(checks.count == 36)
        #expect(checks.filter { $0.driver == "head" }.count == 24)
        #expect(checks.filter(\.passes).count <= 1)
    }

    @Test func theStoredTuningRebuildsTheTunersBytes() throws {
        #expect(sampleTuning.choices.count == 12)
        let tuned = try SpringTuner.apply(sampleTuning.choices, to: try load(twistSample))
        // JSONSerialization writes numbers its own way on each platform; the hash was taken on Linux.
        #if os(Linux)
        #expect(CrisisScreenSHA256.hex(tuned) == sampleTuning.sha256)
        #endif
        _ = try VRMModelCheck.check(tuned)
    }

    @Test func theTunedSamplePasses33Of36() async throws {
        let checks = try await SpringTuner.measure(try load(tunedSample))
        let hair = checks.filter { $0.driver == "head" }
        for c in checks where !c.passes {
            print("tuned sample fails: \(c.name) \(c.driver) \(c.axis) lag \(c.lag.map { Int($0 * 1000) } ?? -1) ms, "
                  + "overshoots \(c.overshoots), settled \(c.settle) s, peak \(c.peak)")
        }
        #expect(checks.filter(\.passes).count >= 33)
        #expect(hair.filter(\.passes).count >= 21)
        // Every cloth check: the skirt off the hips and the sleeves off the shoulders.
        #expect(checks.filter { $0.driver != "head" && $0.passes }.count == 12)
        // The hair's lag now sits in the bar: its median, from 367 ms or so untuned.
        let lags = hair.compactMap(\.lag).sorted()
        #expect(SpringTuner.Bars.lag.contains(lags[lags.count / 2]))
        // Nothing the tuner chose overshoots the peak bar or fails to settle.
        for c in checks { #expect(c.settle <= SpringTuner.Bars.settle && c.peak <= SpringTuner.Bars.peakOfChain, "\(c.name) \(c.axis)") }
    }

    @Test(.enabled(if: fullTune, "LIVE3D_FULL_TUNE=1: the whole grid, minutes in a debug build"))
    func tuningLeavesTheInputAloneAndMatchesTheStoredTuning() async throws {
        let input = try load(twistSample)
        let copy = input
        let result = try await SpringTuner.tune(input)
        #expect(input == copy)
        #expect(result.passingBefore <= 1)
        #expect(result.passingAfter == 33)
        #expect(result.choices.count == 12)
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
        #expect(result.choices == sampleTuning.choices)
        #if os(Linux)
        #expect(CrisisScreenSHA256.hex(result.tuned) == sampleTuning.sha256)
        #endif
        // And the model still passes VRMKit's own reading and the import check.
        _ = try VRMModelCheck.check(result.tuned)
    }
}
