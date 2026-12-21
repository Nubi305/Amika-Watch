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

    /// Review-56 MUST 1: the SHOWN state, not the flag. Her voice's largest file is 48.9 MB and the stall limit is
    /// 20 s, so below about 2.4 MB/s no byte reports for longer than the limit: the card must not say nothing has come
    /// in, nor read "Paused: Low Power Mode".
    @Test func herVoicesPartIsNeverShownAsStalledOrPaused() {
        var speed = MindSpeed()
        speed.started(at: 0)
        speed.add(bytes: 48_900_000, at: 1)
        let quiet = 1 + MindSpeed.stallAfter + 5
        let voice = MindDownloadStateTests.state(done: 48_900_000, speed: speed, now: quiet, inVoicePart: true)
        #expect(voice == .downloading(done: 48_900_000, total: MindDownloadStateTests.total, bytesPerSecond: nil, secondsLeft: nil,
                                      stalled: false))
        #expect(MindDownloadStateText.detail(voice)?.hasPrefix("Nothing has come in") != true)
        let lowPower = MindDownloadStateTests.state(lowPower: true, done: 48_900_000, speed: speed, now: quiet, inVoicePart: true)
        if case .downloading(_, _, _, _, false) = lowPower {} else { Issue.record("her voice in Low Power Mode: \(lowPower)") }
        #expect(!MindDownloadStateText.line(lowPower).contains("Low Power Mode"))
        // Her mind's part, which reports as it comes, still says so.
        let mind = MindDownloadStateTests.state(done: 48_900_000, speed: speed, now: quiet, inVoicePart: false)
        #expect(MindDownloadStateText.detail(mind)?.hasPrefix("Nothing has come in") == true)
    }

    /// The shown state hears which part runs: ModelDownloads.state(spaceShortBy:) passes inVoicePart.
    @Test func theShownStateKnowsHerVoicesPart() throws {
        let source = EasySetupSourceTests.source("AmikaPhone/Services/ModelDownloads.swift")
        let state = try #require(source.components(separatedBy: "func state(spaceShortBy: Int64?)").dropFirst().first)
        #expect(state.prefix(400).contains("inVoicePart: inVoicePart"))
    }

    /// The app follows both: a paused voice part with the cellular restart asked starts again, and the tick asks
    /// MindVoicePhase before it calls the run stalled.
    @Test func theAppFollowsBoth() throws {
        let source = EasySetupSourceTests.source("AmikaPhone/Services/ModelDownloads.swift")
        let voicePaused = try #require(source.components(separatedBy: "if case .paused = voice.state").dropFirst().first)
        #expect(voicePaused.prefix(400).contains("MindVoicePhase.afterPause(restartForCellular: restartAfterStop)"))
        #expect(source.contains("MindVoicePhase.stalled(inVoicePart: inVoicePart"))
    }

    /// Lead be1084391's Release probe set `network = .wifi`, but on this branch the network is read from NWPathMonitor's
    /// path (`network` is computed from `path`): Compile 50876251572 stopped on it. The probe sets the path, and
    /// nothing assigns the computed property.
    @Test func theReleaseProbeSetsThePathNotTheComputedNetwork() throws {
        let source = EasySetupSourceTests.source("AmikaPhone/Services/ModelDownloads.swift")
        #expect(source.contains("var network: NetworkKind { path.kind }"))
        let probe = try #require(source.components(separatedBy: "if ReleaseProbe.mind != nil {").dropFirst().first)
        #expect(probe.prefix(200).contains("path = .wifi"))
        let assigns = source.split(separator: "\n").filter {
            $0.trimmingCharacters(in: .whitespaces).hasPrefix("network = ") || $0.contains("self.network = ")
        }
        #expect(assigns.isEmpty, "\(assigns)")
    }
}
