import Foundation
import Testing
import Live3DTune
import AmikaCore

// The spring tuner (round 3, item 2) on pixiv's VRoid sample, both made-up test data, neither her model (D-009).
// Untuned, its long springs pass none of MOTION_SPEC's turn checks; the tuned copy in the repository passes 33 of 36:
// 21 of the long hair's 24 and all 12 of the clothes' (round 4: cloth also tries stiffness down to x0.15 and drag up
// to 0.5). Measured on Linux at VRMKit's 60 Hz.

let tunedSample = live3d.appendingPathComponent("VRM1_Constraint_Twist_Sample_tuned.vrm").path

@Suite("Spring tuner: pixiv's VRoid sample") struct SpringTunerTests {
    func load(_ path: String) throws -> Data { try Data(contentsOf: URL(fileURLWithPath: path)) }

    @Test func theUntunedSampleFailsTheBars() async throws {
        let checks = try await SpringTuner.measure(try load(twistSample))
        // 8 long hair springs off the head, 2 tops off the hips, 2 sleeves off the shoulders; three turns each.
        #expect(checks.count == 36)
        #expect(checks.filter { $0.driver == "head" }.count == 24)
        #expect(checks.filter(\.passes).count <= 1)
    }

    @Test func theTunedSampleInTheRepositoryPasses33Of36() async throws {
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

    @Test func tuningLeavesTheInputAloneAndMatchesTheRepositorysCopy() async throws {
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
        // What a run of the tuner writes is what the repository holds (same platform, same bytes).
        #if os(Linux)
        #expect(result.tuned == (try load(tunedSample)))
        #endif
        // And the model still passes VRMKit's own reading and the import check.
        _ = try VRMModelCheck.check(result.tuned)
    }
}
