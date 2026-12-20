import Foundation
import Testing
@testable import AmikaCore

@Suite("Lite Amika voice: model files, lip-sync, barge-in, crash guard")
struct LiteVoiceTests {
    @Test func theBridgesModelManifestDecodes() throws {
        let manifest = try JSONDecoder().decode(LiteModelManifest.self, from: try fixture("model_manifest.json"))
        #expect(manifest.files.count == 3)
        #expect(manifest.readyBytes == 10_444_631)
        let lexicon = try #require(manifest.files.first { $0.group == "kokoro_lexicon" })
        #expect(lexicon.local == "kokoro/us_lexicon_cache.json")
        #expect(lexicon.ready)
        #expect(lexicon.sha256 == "6b36ba313202227d6914ad32cd684a0304bd2757e9ec4158ea7bc36ec40e224e")
        #expect(manifest.files.allSatisfy { LiteModelPlan.isSafe($0.local) })
    }

    private func file(_ local: String, group: String, sha: String, size: Int = 10) -> LiteModelFile {
        LiteModelFile(group: group, local: local, size: size, sha256: sha, repo: "r", revision: "v", path: local, ready: false)
    }

    @Test func thePlanFetchesOnlyWhatIsMissingOrChangedForTheAskedGroups() {
        let manifest = LiteModelManifest(files: [
            file("a", group: "kokoro_ane", sha: "1"), file("b", group: "kokoro_g2p", sha: "2", size: 5),
            file("c", group: "silero_vad", sha: "3"), file("d", group: "kokoro_lexicon", sha: "4", size: 7),
        ], totalBytes: 32, readyBytes: 0)
        let plan = LiteModelPlan(manifest: manifest, groups: LiteModelGroup.voice, verified: ["a": "1", "b": "old"])
        #expect(plan.missing.map(\.local) == ["b", "d"])
        #expect(plan.bytes == 12)
        #expect(!plan.isComplete)
        let vad = LiteModelPlan(manifest: manifest, groups: LiteModelGroup.vad, verified: ["c": "3"])
        #expect(vad.isComplete)
    }

    @Test func pathsLeavingTheModelsFolderAreRefused() {
        #expect(LiteModelPlan.isSafe("kokoro-82m-coreml/ANE/vocab.json"))
        for bad in ["/etc/passwd", "../x", "a/../../x", "a//b", "", "a/./b", "a/"] {
            #expect(!LiteModelPlan.isSafe(bad), "\(bad)")
        }
    }

    @Test func vowelsOpenLipsCloseConsonantsHalfPausesShut() {
        #expect(LipSync.openness(of: "ə") == 1)
        #expect(LipSync.openness(of: "A") == 1)  // Misaki diphthong
        #expect(LipSync.openness(of: "m") == 0)
        #expect(LipSync.openness(of: "b") == 0)
        #expect(LipSync.openness(of: "k") == 0.4)
        #expect(LipSync.openness(of: " ") == 0)
        #expect(LipSync.openness(of: ",") == 0)
        #expect(LipSync.openness(of: "") == 0)
    }

    @Test func theTimelineFollowsEachTokensDuration() throws {
        // pad, "h"(2 frames), "ɛ"(3), "l"(1), "O"(4), pad
        let sync = LipSync(tokens: ["", "h", "ɛ", "l", "O", ""], durations: [1, 2, 3, 1, 4, 1])
        #expect(sync.frames == [0, 4, 4, 10, 10, 10, 4, 10, 10, 10, 10, 0])
        #expect(abs(sync.duration - 0.3) < 1e-9)
        #expect(sync.openness(at: 0) == 0)
        #expect(sync.openness(at: 0.026) == 0.4)
        #expect(sync.openness(at: 0.08) == 1)
        #expect(sync.openness(at: 0.31) == nil)
        #expect(sync.openness(at: -0.1) == nil)
    }

    @Test func theTimelineIsStretchedToTheRealAudio() {
        let sync = LipSync(tokens: ["a", "m"], durations: [2, 2], audioSeconds: 0.2)
        #expect(sync.frames == [10, 10, 10, 10, 0, 0, 0, 0])
        let shorter = LipSync(tokens: ["a", "m"], durations: [2, 2], audioSeconds: 0.05)
        #expect(shorter.frames == [10, 0])
    }

    @Test func lipSyncRidesTheFirstReplyChunkToTheWatch() throws {
        var chunk = TalkReplyChunk(id: "t", sessionId: "s", textChunk: "Hi", textIsFinal: true, audioChunk: Data([1, 2]),
                                   audioChunkIndex: 0, audioTotalChunks: 1, audioIsFinal: true, avatarState: "talking",
                                   fallback: true, error: "", timestamp: 1)
        chunk.mode = ReplyMode.lite
        chunk.mouth = LipSync(frames: [0, 4, 10, 12])
        let back = try #require(WCMessage(dictionary: WCMessage.talkReply(chunk).dictionary()))
        guard case .talkReply(let decoded) = back else { Issue.record("not a reply"); return }
        #expect(decoded.mouth?.frames == [0, 4, 10, 10])  // clamped to 0...10
        #expect(decoded.mode == .lite)
        var plain = chunk
        plain.mouth = nil
        #expect(WCMessage.talkReply(plain).dictionary()["mouth"] == nil)
    }

    /// Voice barge-in ships off until its false stops are back to the earlier trial's (review-53): the switch stays,
    /// a saved choice is kept, and the footer says it is off at first.
    @Test func bargeInIsOffUnlessTurnedOn() throws {
        let voice = try WatchRealSourceTests.source("AmikaPhone/Services/LiteVoice.swift")
        #expect(voice.contains("var bargeIn = UserDefaults.standard.object(forKey: Keys.bargeIn) as? Bool ?? false {"))
        #expect(voice.contains("guard bargeIn, vadReady, seconds > 0 else { return }"))
        let view = try WatchRealSourceTests.source("AmikaPhone/Views/LiteViews.swift")
        #expect(view.contains("Toggle(\"Stop her when I talk\", isOn: Bindable(voice).bargeIn)"))
        #expect(view.contains("It is off at first"))
        let known = try WatchRealSourceTests.source("docs/KNOWN_ISSUES.md")
        #expect(known.contains("Voice barge-in is off by default"))
    }

    @Test func bargeInStopsHerOnlyWhileHerReplyShouldBePlaying() {
        var gate = BargeInGate(grace: 0.4, tail: 1)
        let r1 = gate.speechStarted(now: 10)
        #expect(r1 == nil)  // nothing playing
        gate.replySent(id: "r1", seconds: 3, now: 100)
        #expect(gate.isListening)
        let r2 = gate.speechStarted(now: 100.2)
        #expect(r2 == nil)  // the Watch hasn't started yet
        #expect(gate.isListening)
        let r3 = gate.speechStarted(now: 101)
        #expect(r3 == "r1")
        #expect(!gate.isListening)
        let r4 = gate.speechStarted(now: 101.5)
        #expect(r4 == nil)  // once per reply
        gate.replySent(id: "r2", seconds: 2, now: 200)
        let r5 = gate.stillNeeded(now: 202.5)
        #expect(r5)
        let r6 = gate.stillNeeded(now: 203.1)
        #expect(!r6)
        let r7 = gate.speechStarted(now: 203.2)
        #expect(r7 == nil)
        gate.replySent(id: "r3", seconds: 2, now: 300)
        let r8 = gate.speechStarted(now: 303.5)
        #expect(r8 == nil)  // past its end
        gate.replySent(id: "silent", seconds: 0, now: 400)
        #expect(!gate.isListening)
        gate.replySent(id: "r4", seconds: 2, now: 500)
        gate.reset()
        let r9 = gate.speechStarted(now: 501)
        #expect(r9 == nil)
    }

    @Test func aCrashMidSynthesisSwitchesKokoroOffUntilTheUserTurnsItBackOn() throws {
        var guardState = LiteVoiceGuard()
        guardState.launched()
        let r10 = guardState.begin()
        #expect(r10)
        guardState.end()
        guardState.launched()
        #expect(!guardState.disabled)  // finished cleanly
        let r11 = guardState.begin()
        #expect(r11)
        // the app dies here; next launch:
        var reloaded = try JSONDecoder().decode(LiteVoiceGuard.self, from: try JSONEncoder().encode(guardState))
        reloaded.launched()
        #expect(reloaded.disabled)
        #expect(reloaded.crashes == 1)
        let r12 = reloaded.begin()
        #expect(!r12)
        reloaded.reenable()
        let r13 = reloaded.begin()
        #expect(r13)
    }

    @Test func overlappingSynthesesKeepTheMarkUntilTheLastEnds() throws {
        var g = LiteVoiceGuard()
        let a = g.begin(), b = g.begin()
        #expect(a && b)
        g.end()  // the timed-out one finishes first
        #expect(g.inProgress)
        g.end()
        #expect(!g.inProgress)
        g.end()  // an extra end never goes below zero
        #expect(g.running == 0)
        let earlier = Data(#"{"inProgress":true,"crashes":0,"disabled":false}"#.utf8)
        var old = try JSONDecoder().decode(LiteVoiceGuard.self, from: earlier)
        old.launched()
        #expect(old.disabled && old.crashes == 1)
    }

    @Test func aDeadlineReturnsTheValueOrNilWhenLate() async {
        // A bound no stall reaches: under a full run the work's task waited past 2 s for the pool (check_all on 23a5b37).
        let fast = await Deadline.value(within: 600) { 7 }
        #expect(fast == 7)
        let slow: Int? = await Deadline.value(within: 0.05) {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            return 7
        }
        #expect(slow == nil)
    }
}

@Suite("Lite Amika voice: model files from the Bridge")
struct LiteModelClientTests {
    let base = URL(string: "http://192.168.1.10:8000")!

    @Test func fetchesTheManifestWithTheKey() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("model_manifest.json"))])
        let manifest = try await BridgeClient(baseURL: base, apiKey: "KEY", transport: transport).modelManifest()
        #expect(manifest.files.count == 3)
        let request = try #require(transport.sent.first)
        #expect(request.url.absoluteString == "http://192.168.1.10:8000/models/manifest")
        #expect(request.headers["X-API-Key"] == "KEY")
    }

    @Test func fetchesOneFileBySha256WithALongTimeoutAndChecksItsSize() async throws {
        let sha = String(repeating: "ab", count: 32)
        let file = LiteModelFile(group: "silero_vad", local: "x/y", size: 3, sha256: sha, repo: "r", revision: "v", path: "y", ready: true)
        let transport = FakeTransport([HTTPResponse(status: 200, body: Data([1, 2, 3])), HTTPResponse(status: 200, body: Data([1]))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        #expect(try await client.modelFile(file) == Data([1, 2, 3]))
        #expect(transport.sent.first?.url.absoluteString == "http://192.168.1.10:8000/models/files/\(sha)")
        #expect(transport.sent.first?.timeout == 300)
        await #expect(throws: BridgeError.self) { try await client.modelFile(file) }  // short body
        var bad = file
        bad.sha256 = "../../health"
        await #expect(throws: BridgeError.self) { try await client.modelFile(bad) }
        #expect(transport.sent.count == 2)  // the bad name never went out
    }
}
