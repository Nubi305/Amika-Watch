import Foundation
import Testing
@testable import AmikaCore

// amika-brain on a Mac warms her model after it starts (on an Intel Mac reading her persona takes a minute or more).
// Meanwhile the Bridge's /health says "warming" and a Talk gets a 503 with her line "I'm still waking up. Give me a
// minute." (error "warming", fallback true) at once. The apps relay that line as hers, do not switch to Lite, and the
// status reads as waking up, not as down.
@Suite("Her brain warming up on a Mac")
struct WarmingStatusTests {
    @Test func theStatusReadsAsWakingUpNotDown() {
        #expect(OpenAmikaStatus.text("warming") == "Waking up (her model is loading)")
        #expect(OpenAmikaStatus.text("warming") != OpenAmikaStatus.text("down"))
    }

    @Test func herWakingUpLineIsRelayedAsHersNotAsAnOutage() {
        var reply = TalkResponse.lite("I'm still waking up. Give me a minute.")
        reply.fallback = true
        reply.error = "warming"
        #expect(BridgeOutcome.of(reply) == .answered)
        reply.error = "openamika_timeout"
        #expect(BridgeOutcome.of(reply) == .brainDown)
    }

    @Test func warmingIsNotADownBrainForLite() {
        var lite = LiteSwitch()
        let ended = lite.recordHealth(reachable: true, openamika: "warming", now: 0)
        #expect(!ended && lite.mode != .lite)
    }
}
