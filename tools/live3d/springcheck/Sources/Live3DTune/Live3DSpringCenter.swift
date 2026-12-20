import Foundation
import VRMKit
import VRMKitRuntime

/// Her hair and clothes swing in a space tied to her body (VRMC_springBone-1.0's "center" idea, docs/research/
/// REPO_SWEEP_2026-12.md section 3, item 5): hair driven by her head or neck moves with her chest, everything else
/// (a skirt, sleeves) with her hips, so a weight shift or the stage moving her does not whip them; head turns still
/// swing her hair, and gravity stays in world space (VRMKit applies it there).
///
/// VRMKit 0.12 exposes this per joint (`VRMInstance.setSpringBoneCenter(_:share:forJoint:)`): the center carries
/// `share` of its own motion into the joint's tail. Not the whole of it: a little of her body's motion still swings
/// them, which reads as weight.
public enum Live3DSpringCenter {
    /// How much of the center's motion the joints take.
    public static let share: Float = 0.6

    /// Ties every spring joint of the model in `glb` to her chest or her hips on `instance` (loaded from the same
    /// file). Returns how many joints it tied; a spring with no humanoid bone above it is left alone.
    @discardableResult
    public static func apply(glb: Data, to instance: VRMInstance) throws -> Int {
        guard case .v1(let v1) = try VRM(data: glb) else { return 0 }
        return apply(v1, to: instance)
    }

    @discardableResult
    public static func apply(_ v1: VRM1, to instance: VRMInstance) -> Int {
        let pose = instance.pose
        var humanoid: [Int: HumanoidBone] = [:]
        for bone in HumanoidBone.allCases { if let n = instance.node(for: bone) { humanoid[n] = bone } }
        let chest = instance.node(for: .upperChest) ?? instance.node(for: .chest) ?? instance.node(for: .spine)
        let hips = instance.node(for: .hips)
        var tied = 0
        for spring in v1.springBone?.springs ?? [] {
            let nodes = spring.joints.map(\.node)
            guard let first = nodes.first else { continue }
            var p = pose.parent(ofNode: first)
            while let q = p, humanoid[q] == nil { p = pose.parent(ofNode: q) }
            guard let driver = p.flatMap({ humanoid[$0] }) else { continue }
            let hair = driver == .head || driver == .neck || driver == .jaw || driver == .leftEye || driver == .rightEye
            guard let center = hair ? chest : hips else { continue }
            // Each joint but the last (the last is only a tail).
            for joint in nodes.dropLast() {
                if (try? instance.setSpringBoneCenter(center, share: share, forJoint: joint)) != nil { tied += 1 }
            }
        }
        return tied
    }
}
