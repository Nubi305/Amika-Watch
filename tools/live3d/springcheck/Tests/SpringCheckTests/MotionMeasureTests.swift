import Foundation
import Testing
import VRMKit
import VRMKitRuntime
import AmikaCore
import Live3DTune
import SIMDCompat

// docs/briefs/live-3d.md round 4, item 1: her body visibly lives. The recorded clip's script (Live3DClipScript: seed
// 7, idle 4 s, then her line) played on the script-made test rig with its tuned springs, and its pose stream measured against
// the lead's bars. The app's recorder measures the same on the simulator, and Compile prints it.


@Suite("Her body lives: the clip's pose stream, measured")
struct MotionMeasureTests {
    @Test func theClipMeetsTheBodyBars() async throws {
        let (instance, _) = try await load(tunedRig)
        let n = Live3DClipScript.measure(instance)
        print("LIVE3D-MOTION linux \(n.summary)")
        #expect(n.frames == 240)
        #expect(n.talkingFrames > 0)
        #expect(n.idleArmFrames >= 120, "her arms were idle for under 4 s of the clip")
        #expect(n.failures.isEmpty, "\(n.failures)")
    }
}
