import Foundation
import Testing
@testable import AmikaCore

/// Lead merge 51d2b28 into first-run: her voice comes first in her mind's download. A first launch that never dead-ends
/// (the lead's freeze, R-27801): "Download on cellular" during her voice's part starts the run again, and her voice's
/// part (bytes reported per whole file) never reads as a stall.
@Suite("Her mind's download: her voice's part first")
struct MindVoicePhaseTests {
    @Test func cellularAllowedDuringHerVoiceStartsTheRunAgain() {
        #expect(MindVoicePhase.afterPause(restartForCellular: true) == .startAgain)
        #expect(MindVoicePhase.afterPause(restartForCellular: false) == .stop)
    }

    @Test func herVoicesPartIsNeverCalledStalled() {
        #expect(!MindVoicePhase.stalled(inVoicePart: true, speedStalled: true))
        #expect(MindVoicePhase.stalled(inVoicePart: false, speedStalled: true))
        #expect(!MindVoicePhase.stalled(inVoicePart: false, speedStalled: false))
    }

    /// The app follows both: a paused voice part with the cellular restart asked starts again, and the tick asks
    /// MindVoicePhase before it calls the run stalled.
    @Test func theAppFollowsBoth() throws {
        let source = EasySetupSourceTests.source("AmikaPhone/Services/ModelDownloads.swift")
        let voicePaused = try #require(source.components(separatedBy: "if case .paused = voice.state").dropFirst().first)
        #expect(voicePaused.prefix(400).contains("MindVoicePhase.afterPause(restartForCellular: restartAfterStop)"))
        #expect(source.contains("MindVoicePhase.stalled(inVoicePart: inVoicePart"))
    }
}
