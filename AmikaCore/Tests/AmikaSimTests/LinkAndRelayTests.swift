import AmikaCore
import Foundation
import Testing
@testable import AmikaSimKit

@Suite("Latency lab: link model")
struct LinkTests {
    @Test func serialLinkQueuesByThroughputThenAddsLatency() {
        var rng = SeededRandom(seed: 1)
        var link = SerialLink(model: LinkModel(latencyMs: 50, bytesPerSecond: 10_000, overheadBytes: 0))
        let a = link.send(at: 0, bytes: 1_000, rng: &rng)!  // 0.1 s on the wire + 0.05 s
        let b = link.send(at: 0, bytes: 1_000, rng: &rng)!  // waits for a
        #expect(abs(a - 0.15) < 1e-9)
        #expect(abs(b - 0.25) < 1e-9)
        let c = link.send(at: 5, bytes: 0, rng: &rng)!  // idle link: no queue
        #expect(abs(c - 5.05) < 1e-9)
    }

    @Test func seededRandomRepeatsAndLossFollowsTheRate() {
        var r1 = SeededRandom(seed: 42), r2 = SeededRandom(seed: 42)
        #expect((0..<5).map { _ in r1.next() } == (0..<5).map { _ in r2.next() })
        var rng = SeededRandom(seed: 7)
        var link = SerialLink(model: LinkModel(latencyMs: 1, bytesPerSecond: 1e9, loss: 0.1))
        let lost = (0..<10_000).filter { _ in link.send(at: 0, bytes: 1, rng: &rng) == nil }.count
        #expect((800...1_200).contains(lost))
    }
}

@Suite("Latency lab: relay simulation")
struct RelaySimTests {
    static let clean = LinkProfile.ci

    @Test func cleanUplinkIsReadyOneChunkAfterStop() {
        var rng = SeededRandom(seed: 1)
        let out = simulateUplink(seconds: 3, profile: Self.clean, policy: .current, rng: &rng)
        #expect(out.pcm.count == 3 * AudioFormat.bytesPerSecond)
        let ready = try! #require(out.phoneReadyAt)
        // 3 s is exactly 15 chunks: the last full one and the empty final one both leave at stop (120 KB/s, + 60 ms).
        #expect(abs((ready - 3) - (0.06 + Double(9_600 + 250 + 250) / 120_000)) < 1e-6)
        #expect(out.retransmits == 0)
    }

    @Test func slowLinkBuildsABacklogDuringRecording() {
        var rng = SeededRandom(seed: 1)
        let slow = LinkProfile(name: "t", up: LinkModel(latencyMs: 0, bytesPerSecond: 24_000, overheadBytes: 0),
                               down: LinkModel(latencyMs: 0, bytesPerSecond: 24_000), lanRttMs: 0,
                               lanUpBytesPerSecond: 1e9, lanDownBytesPerSecond: 1e9)
        // Half the mic's 48 KB/s: 2 s of speech needs 4 s on the link, from the first chunk at 0.2 s.
        let out = simulateUplink(seconds: 2, profile: slow, policy: .current, rng: &rng)
        let ready = try! #require(out.phoneReadyAt)
        #expect(abs(ready - 4.2) < 0.01, "ready at \(ready)")  // the first chunk fills at 0.2 s
    }

    static func lossyFirstChunk() -> LinkProfile {
        // Loss only on the uplink's first message: find a seed whose first draw is a loss.
        LinkProfile(name: "t", up: LinkModel(latencyMs: 10, bytesPerSecond: 1e6, loss: 0.5), down: LinkModel(latencyMs: 10, bytesPerSecond: 1e6),
                    lanRttMs: 0, lanUpBytesPerSecond: 1e9, lanDownBytesPerSecond: 1e9)
    }

    @Test func aLostChunkHangsWithoutATimerAndTheQuickGapRequestRecoversSooner() {
        // Search a seed where some chunk is lost, then compare the policies on the same seed.
        for seed in UInt64(1)...200 {
            var a = SeededRandom(seed: seed), b = SeededRandom(seed: seed), c = SeededRandom(seed: seed)
            let arrival = simulateUplink(seconds: 1, profile: Self.lossyFirstChunk(), policy: .arrivalOnly, rng: &a)
            let v1 = simulateUplink(seconds: 1, profile: Self.lossyFirstChunk(), policy: .v1, rng: &b)
            // The quick gap request alone (`reviewed`): `current` also sends talk_start, which shifts this seed's draws.
            let now = simulateUplink(seconds: 1, profile: Self.lossyFirstChunk(), policy: .reviewed, rng: &c)
            guard arrival.phoneReadyAt == nil, let slow = v1.phoneReadyAt, let fast = now.phoneReadyAt, v1.retransmits > 0 else { continue }
            #expect(slow - 1 >= ChunkAssembler.gapWait)  // v1 waits the full 2 s before asking
            #expect(fast < slow - 1)
            var d = SeededRandom(seed: seed)
            #expect(simulateUplink(seconds: 1, profile: Self.lossyFirstChunk(), policy: .current, rng: &d).phoneReadyAt != nil)
            return
        }
        Issue.record("no seed lost a middle chunk")
    }

    static let reply = TalkResponse(text: "Hi", audioBase64: Data(count: 48_000 * 2).base64EncodedString())

    @Test func firstVoiceWaitsForTwoChunks() {
        var rng = SeededRandom(seed: 1)
        let out = simulateDownlink(reply: Self.reply, start: 10, profile: Self.clean, policy: .current, rng: &rng)
        // Chunk 0 carries the text too; chunk 1 arrives after 2 x (9,600 + 250) B at 120 KB/s + 60 ms.
        let expected = 10 + 0.06 + Double(2 * (9_600 + 250) + 2) / 120_000
        #expect(abs(try! #require(out.firstVoiceAt) - expected) < 1e-6)
        #expect(out.stalls == 0)
    }

    @Test func lostReplyChunkHangsV1ButIsResentNow() {
        let lossy = LinkProfile(name: "t", up: LinkModel(latencyMs: 10, bytesPerSecond: 1e6),
                                down: LinkModel(latencyMs: 10, bytesPerSecond: 1e6, loss: 0.3),
                                lanRttMs: 0, lanUpBytesPerSecond: 1e9, lanDownBytesPerSecond: 1e9)
        for seed in UInt64(1)...200 {
            var a = SeededRandom(seed: seed), b = SeededRandom(seed: seed)
            let v1 = simulateDownlink(reply: Self.reply, start: 0, profile: lossy, policy: .v1, rng: &a)
            guard v1.firstVoiceAt == nil else { continue }
            let now = simulateDownlink(reply: Self.reply, start: 0, profile: lossy, policy: .current, rng: &b)
            #expect(now.retransmits >= 1)
            return
        }
        Issue.record("no seed lost an early reply chunk")
    }

    @Test func withTheWatchGapSkipHerVoiceAlwaysStarts() {
        // Downlink loses 60%: chunks and their resends are lost often; without a skip some turns stay silent.
        let lossy = LinkProfile(name: "t", up: LinkModel(latencyMs: 10, bytesPerSecond: 1e6),
                                down: LinkModel(latencyMs: 10, bytesPerSecond: 1e6, loss: 0.6),
                                lanRttMs: 0, lanUpBytesPerSecond: 1e9, lanDownBytesPerSecond: 1e9)
        var noSkip = RelayPolicy.current
        noSkip.watchGapSkip = nil
        var silentWithout = 0, silentWith = 0
        for seed in UInt64(1)...100 {
            var a = SeededRandom(seed: seed), b = SeededRandom(seed: seed)
            if simulateDownlink(reply: Self.reply, start: 0, profile: lossy, policy: noSkip, rng: &a).firstVoiceAt == nil { silentWithout += 1 }
            if simulateDownlink(reply: Self.reply, start: 0, profile: lossy, policy: .current, rng: &b).firstVoiceAt == nil { silentWith += 1 }
        }
        #expect(silentWithout > 0)
        #expect(silentWith < silentWithout)
    }
}

@Suite("Latency lab: event stream parsing")
struct SSEParserTests {
    @Test func eventsSplitAcrossReadsComeOutWhole() {
        var p = SSEParser()
        #expect(p.feed(Data("event: sentence\ndata: {\"index\"".utf8)).isEmpty)
        let out = p.feed(Data(": 0}\n\nevent: done\ndata: {}\n\nevent: par".utf8))
        #expect(out.map(\.name) == ["sentence", "done"])
        #expect(String(decoding: out[0].data, as: UTF8.self) == "{\"index\": 0}")
        #expect(p.feed(Data("tial\ndata: 1\n\n".utf8)).map(\.name) == ["partial"])
    }
}

/// The review's blocking findings, in the lab (docs/reviews/v15-perf.md). Each pairs the reviewed policy, which shows
/// the bug, with the current one, which ships.
@Suite("Review B1/B2 in the lab")
struct ReviewFindingsInTheLab {
    static let slowLossy = LinkProfile(name: "slow-lossy", up: LinkModel(latencyMs: 90, jitterMs: 30, bytesPerSecond: 40_000, loss: 0.02),
                                       down: LinkModel(latencyMs: 90, jitterMs: 30, bytesPerSecond: 40_000, loss: 0.02),
                                       lanRttMs: 4, lanUpBytesPerSecond: 2.5e6, lanDownBytesPerSecond: 2.5e6)
    static let sixSeconds = TalkResponse(text: "Hi", audioBase64: Data(count: 48_000 * 6).base64EncodedString())

    func doubled(_ policy: RelayPolicy, seconds: Double) -> Int {
        (UInt64(1)...200).filter { seed in
            var rng = SeededRandom(seed: seed)
            return simulateUplink(seconds: seconds, profile: Self.slowLossy, policy: policy, rng: &rng).bridgeCalls > 1
        }.count
    }

    @Test func B1aLateResendNoLongerStartsASecondTurn() {
        #expect(doubled(.reviewed, seconds: 10) > 0)  // the bug, reproduced
        #expect(doubled(.current, seconds: 10) == 0)
        #expect(doubled(.current, seconds: 15) == 0)
    }

    @Test func B1theRngAfterTheFirstCallIsUnchanged() {
        // Looking for a second call must not shift the downlink's draws (the budget stays comparable).
        var a = SeededRandom(seed: 9), b = SeededRandom(seed: 9)
        _ = simulateUplink(seconds: 10, profile: .ciLossy, policy: .current, rng: &a)
        _ = simulateUplink(seconds: 10, profile: .ciLossy, policy: .current, rng: &b, horizon: 12)
        #expect(a.next() == b.next())
    }

    func unfinished(_ policy: RelayPolicy, profile: LinkProfile) -> (neverPlayed: Int, neverFinished: Int) {
        var never = 0, unfinished = 0
        for seed in UInt64(1)...500 {
            var rng = SeededRandom(seed: seed)
            let d = simulateDownlink(reply: Self.sixSeconds, start: 0, profile: profile, policy: policy, rng: &rng)
            if d.firstVoiceAt == nil { never += 1 }
            if !d.finished { unfinished += 1 }
        }
        return (never, unfinished)
    }

    @Test func B2everyReplyNowFinishes() {
        for profile in [LinkProfile.lossy, .ciLossy] {
            #expect(unfinished(.reviewed, profile: profile).neverFinished > 0, "the bug, reproduced on \(profile.name)")
            let now = unfinished(.current, profile: profile)
            #expect(now.neverPlayed == 0 && now.neverFinished == 0, "\(profile.name)")
        }
    }

    @Test func B2aLostFinalChunkIsAskedForAndResent() {
        // 2-chunk reply whose final is lost on the way: the Watch asks for it after tailWait and gets it.
        var found = false
        for seed in UInt64(1)...2_000 where !found {
            var rng = SeededRandom(seed: seed)
            let reply = TalkResponse(text: "Hi", audioBase64: Data(count: wcMaxChunkBytes * 2).base64EncodedString())
            let d = simulateDownlink(reply: reply, start: 0, profile: .ciLossy, policy: .current, rng: &rng)
            if d.retransmits > 0 { found = true; #expect(d.finished && d.firstVoiceAt != nil) }
        }
        #expect(found)
    }
}

/// Spec audit 22.3-u6 (docs/SPEC_STATUS.md on the lead): a turn whose chunks are all lost.
@Suite("Audit 22.3-u6: every upload chunk lost")
struct AllChunksLostTests {
    @Test func theWatchShowsTheTimeoutWithinSixSeconds() {
        for seconds in [1.0, 3.0, 10.0, 15.0] {
            var rng = SeededRandom(seed: 1)
            let up = simulateUplink(seconds: seconds, profile: .ci, policy: .current, rng: &rng, dropAudio: true)
            #expect(up.phoneReadyAt == nil && up.bridgeCalls == 0)
            let at = up.watchTimeoutAt
            #expect(at != nil && at! <= 6, "\(seconds) s: timeout at \(String(describing: at))")
        }
    }

    @Test func beforeTheAnnounceTheIPhoneNeverTimedOut() {
        var rng = SeededRandom(seed: 1)
        let up = simulateUplink(seconds: 3, profile: .ci, policy: .reviewed, rng: &rng, dropAudio: true)
        #expect(up.watchTimeoutAt == nil && up.phoneReadyAt == nil)  // the Watch waited for its own 30 s give-up
    }

    @Test func aNormalTurnIsNotTimedOut() {
        for seed in UInt64(1)...50 {
            var rng = SeededRandom(seed: seed)
            let up = simulateUplink(seconds: 15, profile: .ciLossy, policy: .current, rng: &rng)
            #expect(up.watchTimeoutAt == nil && up.phoneReadyAt != nil)
        }
    }
}

@Suite("Spec 17.6: 1 vs 3 upload gap requests, and asking for a lost end (measured, docs/PERF.md)")
struct GapRequestCountTests {
    struct Row { var lost = 0; var tails: [Double] = []; var turns = 0 }

    static func measure(_ policy: RelayPolicy, _ profile: LinkProfile, seconds: Double, seeds: Int = 500) -> Row {
        var row = Row()
        for seed in UInt64(1)...UInt64(seeds) {
            var rng = SeededRandom(seed: seed)
            let up = simulateUplink(seconds: seconds, profile: profile, policy: policy, rng: &rng)
            row.lost += up.missingChunks
            row.turns += 1
            if let ready = up.phoneReadyAt { row.tails.append((ready - seconds) * 1000) }
        }
        return row
    }

    static func line(_ name: String, _ r: Row) -> String {
        let v = r.tails.sorted()
        func p(_ q: Double) -> Int { Int(v[Int(Double(v.count - 1) * q)]) }
        return "\(name): lost chunks \(r.lost), tail p50/p95/max \(p(0.5))/\(p(0.95))/\(p(1)) ms"
    }

    @Test func threeRequestsAndTheEndProbeLoseLessSpeechAndWaitLess() {
        // docs/PERF.md has the 500-turn table for 3 s and 10 s; this keeps CI quick.
        for profile in [LinkProfile.lossy, .ciLossy] {
            let before = Self.measure(.auditBaseline, profile, seconds: 10, seeds: 150)
            let now = Self.measure(.current, profile, seconds: 10, seeds: 150)
            print("GAPREQ \(profile.name) 10 s, 150 turns, " + Self.line("before", before) + "; " + Self.line("current", now))
            func p95(_ r: Row) -> Double { let v = r.tails.sorted(); return v[Int(Double(v.count - 1) * 0.95)] }
            #expect(now.lost <= before.lost && p95(now) <= p95(before) && now.tails.count == 150)
        }
    }
}

@Suite("The lab's current policy is the iPhone's assembler")
struct CurrentPolicyMatchesTheApp {
    @Test func sameNumbers() {
        let p = RelayPolicy.current
        #expect(p.gapRequestAfter == ChunkAssembler.quickGapRequest && p.gapRequests == ChunkAssembler.iPhoneGapRequests
                && p.gapRetryBackoff == ChunkAssembler.gapWait && p.endProbeAfter == ChunkAssembler.quickEndProbe)
    }
}

/// Spec 16.11 "Audio chunk < 100KB per turn" against what one turn sends (audit 16.11-f), recorded in docs/PERF.md.
@Suite("Audit 16.11-f: bytes per Talk turn")
struct BytesPerTurnTests {
    @Test func oneTurnsBytes() throws {
        for seconds in [1.0, 3.0, 10.0, 15.0] {
            let pcm = Data(count: Int(seconds * Double(AudioFormat.bytesPerSecond)))
            let messages = AudioChunker.split(pcm).count
            let body = try JSONEncoder().encode(AudioRequest(sessionId: "s", pcm: pcm,
                                                             context: TalkContext(time: "t", timezone: "z", device: "watch")))
            print("BYTES \(Int(seconds)) s: Watch->iPhone \(pcm.count) B PCM in \(messages) messages; iPhone->Bridge /audio \(body.count) B")
            #expect(body.count > pcm.count * 4 / 3)  // base64 + JSON
        }
    }
}
