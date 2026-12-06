// watch-real (docs/briefs/watch-real.md), reviewer round 30: what the Watch app's sources must keep, checked here on
// Linux because the app itself is compiled only on a Mac. Every id is made up.
import Foundation
import Testing
@testable import AmikaCore

@Suite("watch-real: the Watch app's sources") struct WatchRealSourceTests {
    static func source(_ path: String) throws -> String {
        try String(contentsOf: WatchReplyFenceTests.root().appendingPathComponent(path), encoding: .utf8)
    }

    /// Code lines only (comments dropped), so a pin is about what runs.
    static func code(_ text: String) -> [String] {
        text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.hasPrefix("//") && !$0.hasPrefix("///") }
    }

    /// Nothing on the Watch waits for the session queue: no acquireNow, no onQueue, no main.sync. The one queue.sync
    /// left is the file path's own queue, waited on from the session queue (never the main actor).
    @Test func nothingOnTheMainActorWaitsForTheAudioQueue() throws {
        var syncs: [String] = []
        for (path, text) in try WatchReplyFenceTests.swiftFiles("AmikaWatch") {
            let lines = Self.code(text)
            #expect(!lines.contains { $0.contains("acquireNow(") }, "\(path) waits for the session")
            #expect(!lines.contains { $0.contains(".onQueue") }, "\(path) waits for the session queue")
            #expect(!lines.contains { $0.contains("DispatchQueue.main.sync") }, "\(path) waits for main")
            syncs += lines.filter { $0.contains("queue.sync") }.map { "\(path): \($0)" }
        }
        #expect(syncs == ["AmikaWatch/Services/AudioManager.swift: try queue.sync {"])
        let manager = try Self.source("AmikaWatch/Services/AudioManager.swift")
        let file = try #require(manager.range(of: "final class FileMicRecorder"))
        let sync = try #require(manager.range(of: "try queue.sync {"))
        #expect(sync.lowerBound > file.lowerBound, "the one queue.sync is the file path's")
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(model.contains("audio.enqueue {\n            do { try fileRecorder.start(run: run) }"), "the file path starts on the session queue")
    }

    /// Every engine starts on the session queue: the turn's mic and the Lab's in the driver's acquire, the wake mic in
    /// its acquire, her voice through its handle, a restart in the driver's restart hook.
    @Test func everyEngineStartsOffTheMainActor() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let starts = Self.code(model).filter { $0.contains("recorder.start(run:") }
        #expect(starts.count == 2 && starts.allSatisfy { $0.contains("audio.acquire(") })
        let wake = try Self.source("AmikaWatch/Services/AlwaysListeningEngine.swift")
        #expect(wake.contains("AudioSessionDriver.shared.acquire(.wakeMic, then: { [weak self] in try self?.startEngine() }, done: done)"))
        #expect(Self.code(wake).filter { $0.contains("engine.start()") } == ["try engine.start()"])
        let manager = try Self.source("AmikaWatch/Services/AudioManager.swift")
        #expect(manager.contains("AudioSessionDriver.shared.enqueue {\n            let started = handle.start()"))
        #expect(!manager.contains("if !engine.isRunning { try engine.start() }"), "her voice's engine never starts on main")
    }

    /// reviewer round 30-10: every mic callback carries its run, and the main actor drops one from a run that is over.
    @Test func everyMicCallbackChecksItsRun() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let start = try #require(model.range(of: "private func wireMic(_ pipeline: MicPipeline) {"))
        let end = try #require(model.range(of: "/// watch-real: the first real buffer came.", range: start.upperBound..<model.endIndex))
        let body = String(model[start.upperBound..<end.lowerBound])
        let callbacks = body.components(separatedBy: "pipeline.on").dropFirst()
        #expect(callbacks.count == 7)
        for callback in callbacks {
            #expect(callback.contains("run"), "a mic callback without its run: \(callback.prefix(40))")
            #expect(callback.contains("micRun == run") || callback.contains("run: run"), "not checked: \(callback.prefix(40))")
        }
        #expect(model.contains("guard micRun == run else { return }  // a fault of a run that is over"))
    }

    /// reviewer round 30-7: a hold for a playback outside a turn is let go on the player's finish, failure and reset.
    @Test func aPlaybackHoldIsLetGoOnFinishFailureAndReset() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(model.contains("player.onFinished = { [weak self] in\n            self?.releasePlayback()"))
        #expect(model.contains("player.onFailed = { [weak self] in\n            self?.releasePlayback()"))
        #expect(model.contains("player.onReset = { [weak self] in self?.playerWasReset() }"))
        let manager = try Self.source("AmikaWatch/Services/AudioManager.swift")
        #expect(manager.contains("VoiceMouth.shared.stop()  // alive (D-27): her mouth closes with her voice\n        onReset?()"))
    }

    /// The lead's ask 5: wrist down (scene inactive) is still "in front". Nothing ends a Talk turn on .inactive.
    @Test func wristDownKeepsTheTurnAndCountsAsInFront() throws {
        for (path, text) in try WatchReplyFenceTests.swiftFiles("AmikaWatch") {
            #expect(!Self.code(text).contains { $0.contains(".inactive") }, "\(path) acts on wrist down")
        }
        let app = try Self.source("AmikaWatch/AmikaWatchApp.swift")
        let phaseLines = Self.code(app).filter { $0.contains("scenePhase") && $0.contains("onChange") }
        #expect(phaseLines == [".onChange(of: scenePhase) { _, phase in if phase == .active { model.voiceRoutesRefresh() } }",
                               ".onChange(of: scenePhase) { _, phase in WatchResilience.shared.sceneChanged(phase) }"])
        let resilience = try Self.source("AmikaWatch/Services/WatchResilience.swift")
        #expect(resilience.contains("default: return  // inactive: still the frontmost app (wrist down, a system sheet)"))
    }

    /// Compile 47711530579: a trailing closure after `acquire(holder)` binds to `then:` (both are optional closures),
    /// not to `done:`. Every acquire names `done:`, or has its `then:` first.
    @Test func everyAcquireNamesItsCallback() throws {
        for (path, text) in try WatchReplyFenceTests.swiftFiles("AmikaWatch") {
            for line in Self.code(text) where line.range(of: #"\.acquire\([^,()]*\) \{"#, options: .regularExpression) != nil {
                Issue.record("\(path): a trailing closure after acquire(holder) is its `then:`: \(line)")
            }
        }
    }

    /// Talk holds the session once per turn and lets go once: every playback in a turn goes through holdTalk.
    @Test func talkHoldsTheSessionOncePerTurn() throws {
        let model = Self.code(try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift"))
        let acquires = model.filter { $0.contains("audio.acquire(.talk") }
        #expect(acquires.count == 2, "\(acquires)")  // the mic's start, and holdTalk
        #expect(model.filter { $0.contains("audio.release(.talk)") }.count == 1)
    }
}

@Suite("watch-real: wake_id for talk-flow") struct WakeIdWireTests {
    static func chunk(index: Int, wake: String?) -> TalkChunk {
        var c = TalkChunk(id: "turn-1", sessionId: "s", audioData: Data(count: 4), chunkIndex: index, totalChunks: -1,
                          isFinal: false, timestamp: 1, context: WatchContext())
        c.wakeId = wake
        return c
    }

    @Test func wakeIdRidesOnlyOnTheFirstChunk() throws {
        let first = WCMessage.talkRequest(Self.chunk(index: 0, wake: "snippet-1")).dictionary()
        #expect(first["wake_id"] as? String == "snippet-1")
        guard case .talkRequest(let back)? = WCMessage(dictionary: first) else { Issue.record("no talk_request"); return }
        #expect(back.wakeId == "snippet-1")
        let later = WCMessage.talkRequest(Self.chunk(index: 1, wake: "snippet-1")).dictionary()
        #expect(later["wake_id"] == nil)
        let none = WCMessage.talkRequest(Self.chunk(index: 0, wake: nil)).dictionary()
        #expect(none["wake_id"] == nil)
        var odd = first
        odd["wake_id"] = 7
        guard case .talkRequest(let oddBack)? = WCMessage(dictionary: odd) else { Issue.record("no talk_request"); return }
        #expect(oddBack.wakeId == nil, "not a string: absent")
        odd["wake_id"] = ""
        guard case .talkRequest(let emptyBack)? = WCMessage(dictionary: odd) else { Issue.record("no talk_request"); return }
        #expect(emptyBack.wakeId == nil, "empty: absent")
    }
}
