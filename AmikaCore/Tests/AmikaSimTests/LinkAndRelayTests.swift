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
        #expect(out.pcm.count == 3 * AudioFormat.uploadBytesPerSecond)  // D-47: 16 kHz
        let ready = try! #require(out.phoneReadyAt)
        // 3 s is exactly 15 chunks: the last full one and the empty final one both leave at stop (120 KB/s, + 60 ms).
        #expect(abs((ready - 3) - (0.06 + Double(AudioFormat.uploadChunkBytes + 250 + 250) / 120_000)) < 1e-6)
        #expect(out.retransmits == 0)
    }

    @Test func slowLinkBuildsABacklogDuringRecording() {
        var rng = SeededRandom(seed: 1)
        let slow = LinkProfile(name: "t", up: LinkModel(latencyMs: 0, bytesPerSecond: 24_000, overheadBytes: 0),
                               down: LinkModel(latencyMs: 0, bytesPerSecond: 24_000), lanRttMs: 0,
                               lanUpBytesPerSecond: 1e9, lanDownBytesPerSecond: 1e9)
        // Half the old 24 kHz mic's 48 KB/s: 2 s of speech needs 4 s on the link, from the first chunk at 0.2 s.
        let out = simulateUplink(seconds: 2, profile: slow, policy: .current, rng: &rng, bytesPerSecond: 48_000, chunkBytes: 9_600)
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

    /// `bytesPerSecond` 48,000: the review reproduced B1 with the 24 kHz upload of the time (before D-47).
    func doubled(_ policy: RelayPolicy, seconds: Double, bytesPerSecond: Int = 48_000) -> Int {
        (UInt64(1)...200).filter { seed in
            var rng = SeededRandom(seed: seed)
            return simulateUplink(seconds: seconds, profile: Self.slowLossy, policy: policy, rng: &rng,
                                  bytesPerSecond: bytesPerSecond, chunkBytes: bytesPerSecond / 5).bridgeCalls > 1
        }.count
    }

    @Test func B1aLateResendNoLongerStartsASecondTurn() {
        #expect(doubled(.reviewed, seconds: 10) > 0)  // the bug, reproduced
        #expect(doubled(.current, seconds: 10) == 0)
        #expect(doubled(.current, seconds: 15) == 0)
        // D-47's 16 kHz upload: never doubled either.
        #expect(doubled(.current, seconds: 10, bytesPerSecond: AudioFormat.uploadBytesPerSecond) == 0)
        #expect(doubled(.current, seconds: 15, bytesPerSecond: AudioFormat.uploadBytesPerSecond) == 0)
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

/// Lead's upload-format question (2026-12-02): end of speech -> last byte of the utterance at the Bridge, for today's
/// 24 kHz PCM16, 16 kHz PCM16 and a 32 kbit/s compressed stream, on the slow 40 KB/s link at 0/2/5% loss (both ways).
/// Simulated, not measured on devices. 0.2 s of audio per message in every format; the compressed rows assume an
/// encoder delay (AAC-LC ~150 ms: 2,112-sample priming + a 1,024-sample frame at 16 kHz; Opus ~30 ms: 20 ms frame +
/// 6.5 ms lookahead), not measured. The iPhone->Bridge hop is the lab's LAN model (2 ms + body / 2.5 MB/s), body =
/// base64 of the bytes + 166 B of JSON, as today's /audio.
@Suite("Upload format study")
struct UploadFormatTests {
    struct Format { var name: String; var bytesPerSecond: Int; var encoderDelay: Double }
    static let formats = [Format(name: "a 24 kHz PCM16", bytesPerSecond: 48_000, encoderDelay: 0),
                          Format(name: "b 16 kHz PCM16", bytesPerSecond: 32_000, encoderDelay: 0),
                          Format(name: "c 32 kbps AAC-LC", bytesPerSecond: 4_000, encoderDelay: 0.150),
                          Format(name: "c 32 kbps Opus", bytesPerSecond: 4_000, encoderDelay: 0.030)]

    static func profile(loss: Double) -> LinkProfile {
        var p = LinkProfile.slow
        p.up.loss = loss; p.down.loss = loss
        return p
    }

    /// p50, p95 in ms of end-of-speech -> at the Bridge, and how many turns never reached it within 30 s.
    /// 40 seeds by default (fast); `UPLOAD_SEEDS=500 swift test --filter UploadFormatTests` gives PERF.md's table.
    static let seeds = Int(ProcessInfo.processInfo.environment["UPLOAD_SEEDS"] ?? "") ?? 40

    static func run(_ f: Format, seconds: Double, loss: Double, seeds: Int = UploadFormatTests.seeds) -> (p50: Double, p95: Double, lost: Int) {
        let profile = profile(loss: loss)
        var ms: [Double] = [], lost = 0
        for seed in 0..<seeds {
            var rng = SeededRandom(seed: UInt64(seed) &* 7919 &+ 17)
            let out = simulateUplink(seconds: seconds, profile: profile, policy: .current, rng: &rng,
                                     bytesPerSecond: f.bytesPerSecond, chunkBytes: f.bytesPerSecond / 5, encoderDelay: f.encoderDelay)
            guard let ready = out.phoneReadyAt else { lost += 1; continue }
            let body = (out.pcm.count + 2) / 3 * 4 + 166
            let lan = profile.lanRttMs / 2000 + Double(body) / profile.lanUpBytesPerSecond
            ms.append((ready - seconds + lan) * 1000)
        }
        ms.sort()
        func q(_ x: Double) -> Double { ms.isEmpty ? .nan : ms[min(ms.count - 1, Int(Double(ms.count) * x))] }
        return (q(0.5), q(0.95), lost)
    }

    @Test func endOfSpeechToBridge() {
        for seconds in [3.0, 15.0] {
            for loss in [0.0, 0.02, 0.05] {
                let rows = Self.formats.map { ($0, Self.run($0, seconds: seconds, loss: loss)) }
                for (f, r) in rows {
                    print(String(format: "UPLOAD %2.0f s | %-17@ | loss %.0f%% | p50 %6.0f ms | p95 %6.0f ms | lost %d",
                                 seconds, f.name as NSString, loss * 100, r.p50, r.p95, r.lost))
                    #expect(r.lost == 0)
                }
                let pcm24 = rows[0].1, pcm16 = rows[1].1, aac = rows[2].1, opus = rows[3].1
                // Smaller streams reach the Bridge sooner; on 40 KB/s 24 kHz PCM (48 KB/s + per-message overhead)
                // falls behind the speaker, so its tail grows with the utterance.
                #expect(pcm16.p50 < pcm24.p50)
                #expect(aac.p50 <= pcm16.p50)
                #expect(opus.p50 <= aac.p50)
                if seconds == 15 && loss == 0 {
                    // 15 s x (48,000 + 5 x 250 B overhead) / 40,000 B/s = 18.5 s on the wire, so >= 3.5 s behind speech.
                    #expect(pcm24.p50 > 3_400)
                    #expect(aac.p50 < 600)
                }
            }
        }
    }
}

/// Re-review B1 in the lab: chunks of her voice cut although their resend came in time.
@Suite("Voice skipped in the lab")
struct VoiceSkippedTests {
    static let sixSeconds = TalkResponse(text: "Hi", audioBase64: Data(count: AudioFormat.replyBytesPerSecond * 6).base64EncodedString())

    static func run(_ policy: RelayPolicy, profile: LinkProfile, seeds: Int = 400) -> (skipped: Int, inTime: Int, firsts: [Double?], unfinished: Int) {
        var skipped = 0, inTime = 0, unfinished = 0
        var firsts: [Double?] = []
        for seed in 1...seeds {
            var rng = SeededRandom(seed: UInt64(seed))
            let out = simulateDownlink(reply: sixSeconds, start: 0, profile: profile, policy: policy, rng: &rng)
            skipped += out.voiceSkipped
            inTime += out.skippedInTime
            firsts.append(out.firstVoiceAt)
            if out.firstVoiceAt != nil && !out.finished { unfinished += 1 }
        }
        return (skipped, inTime, firsts, unfinished)
    }

    @Test func skippingOnlyWhenDryCutsNothingThatCameInTime() {
        for profile in [LinkProfile.lossy, .ciLossy] {
            let before = Self.run(.skipOnGapSeen, profile: profile)
            let after = Self.run(.current, profile: profile)
            print("SKIP \(profile.name): skipped \(before.skipped) -> \(after.skipped), cut in time \(before.inTime) -> \(after.inTime)")
            #expect(before.inTime > 0)  // the finding, reproduced
            #expect(after.inTime == 0)
            #expect(after.skipped < before.skipped)
            #expect(after.firsts == before.firsts)  // first voice unchanged, seed by seed
            #expect(after.unfinished == 0 && after.firsts.allSatisfy { $0 != nil })
        }
    }
}
