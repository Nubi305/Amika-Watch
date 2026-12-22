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

    /// Round 34 (34-1, 34-4): the Watch takes the crisis card, and the reply's mode, from the reply (any part, the
    /// whole text), never from the one chunk that completed her text or ended the turn.
    @Test func theCardIsTheReplysNotOneChunks() throws {
        let model = Self.code(try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift"))
        let oneChunk = #"\br\??\.(care|mode)\b"#
        #expect(!model.contains { $0.range(of: oneChunk, options: .regularExpression) != nil }, "a card from one chunk")
        #expect(!model.contains { $0.contains("lastReplyMode = r.mode") })
        let cards = model.filter { $0.contains("lastCare = ") }
        #expect(cards.contains("if !step.otherTurn, let care = receiver.care, lastCare != care { lastCare = care }"))  // 40-1
        #expect(cards.contains { $0.hasPrefix("if lastCare != receiver.care { lastCare = receiver.care }") })
        #expect(model.contains("showWholeText(end, mode: receiver.mode, care: receiver.care)  // 34-4: gone, or the unanswered ask"))
        #expect(model.contains("if let care { lastCare = care }  // even when this text is already shown (34-4)"))
    }

    /// Round 34-3 and 34-6 on the iPhone: a failed send tells the ledger whether it was the last part; her kept text
    /// lives in the private files (out of backups), not in UserDefaults, and Delete All lets it go.
    @Test func theIPhoneKeepsHerTextPrivatelyAndKnowsALastPartFailed() throws {
        let phone = try Self.source("AmikaPhone/Services/PhoneServices.swift")
        #expect(phone.contains("ledger.dropped(id: chunk.id, lastPart: chunk.lastPart, reachable: WCSession.default.isReachable)"))
        // Round 52: the reads and writes moved, unchanged, into AmikaCore's ReplyKeeper (Round52KeptReplyTests).
        #expect(phone.contains("ReplyKeeper(file: PhonePrivateFiles.file(PrivateFiles.replyKept), files: PhoneProtectedFolders(),\n                    migrating: .standard, key: keptKey)"))
        let core = try Self.source("AmikaCore/Sources/AmikaCore/ReplyParts.swift")
        #expect(core.contains("if let data = file.migrate(from: defaults, key: key, files: files),"))
        #expect(core.contains("file.write(ledger.kept.flatMap { try? JSONEncoder().encode($0) }, files: files)"))
        #expect(!Self.code(phone).contains { $0.contains("keptKey") && $0.contains("UserDefaults") })
        #expect(phone.contains("keeper.wipe()  // watch-real: no kept part of her reply survives Delete All"))
        #expect(core.contains("public mutating func wipe() {\n        ledger = ReplyLedger()\n        fixed = nil  // 53-C\n        keep()"))
        #expect(PrivateFiles.all.contains(PrivateFiles.replyKept))
    }

    /// Round 34-9: the open turn leaves disk before its confirm goes. 34-8: only a known interruption type counts.
    @Test func theConfirmGoesAfterTheTurnIsOffDiskAndOnlyKnownInterruptionsCount() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(model.contains("if let confirm = step.confirm {\n            keepOpenTurn()"))
        let manager = try Self.source("AmikaWatch/Services/AudioManager.swift")
        #expect(manager.contains("let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }\n            let began = type == .began"))
    }

    /// 38-8: the stop ending goes out like every ending, through PhoneConnectivityManager.send, which numbers and
    /// keeps it in the ledger (so a lost one is resent, or sent whole as the turn's last part). No reply part leaves
    /// PhoneModel any other way.
    @Test func theStopEndingGoesThroughTheLedgerLikeEveryEnding() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("connectivity.send(.talkReply(StopEnding.watchMessage(stop, id: id, sessionId: sessionId,"))
        let sends = Self.code(model).filter { $0.contains(".talkReply(") }
        #expect(!sends.isEmpty && sends.allSatisfy { $0.contains("connectivity.send(.talkReply(") })
        #expect(!model.contains("WCSession"))
        let phone = try Self.source("AmikaPhone/Services/PhoneServices.swift")
        #expect(phone.contains("guard case .talkReply(let chunk) = message else { return deliver(message) }\n        deliver(.talkReply(keeper.ledger.stamp(chunk).chunk))"))
    }

    /// 38-9: the stopped turn's end hands its phrase to Voice Chat, inside the branch that runs once per turn
    /// (`!replyTextFinal`), after the confirm for this turn has gone.
    @Test func theStopPhraseIsHandedToVoiceChatOnce() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(model.contains("if let r, r.error == \"interrupted\", r.textIsFinal, !replyTextFinal {"))
        #expect(model.contains("            event(.replyCancelled)\n            sendReplyLink(step)"))
        #expect(model.contains("            if let next = StopEnding.talkInput(after: r) { talkInput(next) }\n            return\n        }"))
        #expect(model.components(separatedBy: "StopEnding.talkInput(").count == 2)
    }

    /// Round 37-2: the mic pipeline asks the watchdog at every one of its checkpoints after the engine's start.
    @Test func theMicIsCheckedAtEveryWatchdogCheckpoint() throws {
        let manager = try Self.source("AmikaWatch/Services/AudioManager.swift")
        #expect(manager.contains("for delay in MicWatchdog.checkAfter {\n            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay) { [weak self] in\n                self?.check(run: id)"))
        #expect(!manager.contains("MicWatchdog.firstBufferDeadline + 0.05"))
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
