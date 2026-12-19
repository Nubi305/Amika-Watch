import Foundation
import Testing
import VRMKit
import VRMKitRuntime
import Live3DTune
import SIMDCompat

// The lead's research recipe 6: hair and skirt swing in a space tied to her chest and hips (Live3DSpringCenter), so a
// weight shift does not whip them. On the tuned VRoid sample (made-up test data, not her model; D-009): the hips slide
// 4 cm sideways over half a second, as a quick weight shift does, and every spring tip's largest distance from where
// it would be if it moved rigidly with her is compared with and without the centers.

@Suite("Spring centers: a weight shift does not whip her hair and skirt")
struct SpringCenterTests {
    /// The largest distance of any long spring's tip from the rigid follow, metres, while the hips slide.
    private func whip(centered: Bool) async throws -> (whip: Float, tied: Int) {
        let (instance, v1) = try await load(tunedSample)
        let tied = centered ? Live3DSpringCenter.apply(v1, to: instance) : 0
        let pose = instance.pose
        guard let hips = instance.node(for: .hips) else { return (0, tied) }
        let rest = pose.localTransform(ofNode: hips).translation
        instance.resetSpringBones()
        for _ in 0..<120 { instance.update(deltaTime: dt) }
        let tips = (v1.springBone?.springs ?? []).compactMap { $0.joints.last?.node }
        let start = tips.map { pose.worldPosition(ofNode: $0) }
        let hipsStart = pose.worldPosition(ofNode: hips)
        var most: Float = 0
        for i in 1...150 {
            let u = Float(min(1, Double(i) * dt / 0.5)), e = u * u * (3 - 2 * u)
            pose.setLocalTranslation(rest + SIMD3<Float>(0.04 * e, 0, 0), ofNode: hips)
            instance.update(deltaTime: dt)
            let moved = pose.worldPosition(ofNode: hips) - hipsStart
            for (k, tip) in tips.enumerated() { most = max(most, simd_distance(pose.worldPosition(ofNode: tip), start[k] + moved)) }
        }
        return (most, tied)
    }

    @Test func centersCalmAWeightShift() async throws {
        let free = try await whip(centered: false), centered = try await whip(centered: true)
        print(String(format: "LIVE3D-SPRING-CENTER linux: %d joints tied, share %.2f; a 4 cm hip slide whips the tips %.1f cm free, %.1f cm centered",
                     centered.tied, Live3DSpringCenter.share, free.whip * 100, centered.whip * 100))
        #expect(centered.tied > 0)
        #expect(centered.whip < 0.75 * free.whip)
    }
}
