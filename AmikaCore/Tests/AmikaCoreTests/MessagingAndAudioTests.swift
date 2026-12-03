import Foundation
import Testing
@testable import AmikaCore

@Suite("WatchConnectivity messages (spec 22.2)")
struct WCMessageTests {
    static let item = DigestItem(id: "t1", senderName: "Sarah Lee", senderEmail: "s@example.com", subject: "dinner",
                                 snippet: "Still on?", urgency: .needsReply, urgencyReason: "question",
                                 suggestedReply: "Yes", receivedAt: "2026-12-01T14:25:00-05:00", source: .gmail)

    static let all: [WCMessage] = [
        .talkRequest(TalkChunk(id: "a", sessionId: "s", audioData: Data(repeating: 7, count: 9_600), chunkIndex: 2,
                               totalChunks: -1, isFinal: false, timestamp: 1_733_078_400,
                               context: WatchContext(heartRate: 92, workoutActive: true, workoutType: "Running", stepsToday: 6500))),
        .textRequest(TextRequest(id: "b", sessionId: "s", text: "hello", timestamp: 1, context: WatchContext())),
        .talkReply(TalkReplyChunk(id: "a", sessionId: "s", textChunk: "Hi, I'm Amika", textIsFinal: true, audioChunk: Data([1, 2]),
                                  audioChunkIndex: 0, audioTotalChunks: 12, audioIsFinal: false, avatarState: "talking",
                                  fallback: false, error: "", timestamp: 2)),
        .lookRequest(LookAsk(id: "c", timestamp: 3, source: .watchButton, camera: .front)),
        .lookReply(LookAnswer(id: "c", description: "Kitchen, coffee mug", timestamp: 4, photoTaken: true, error: "")),
        .digestRequest(id: "d", timestamp: 5),
        .digestPush(DigestPush(id: "e", digestId: "abc", timestamp: 6, needsReplyCount: 1, waitingCount: 0, items: [item],
                               summary: "1 needs you", moreCount: 3)),
        .settings(SettingsSync(id: "f", timestamp: 7, settings: { var s = AmikaSettings(); s.voiceSpeed = .fast; s.autoLook = true; return s }(),
                               bridgeURL: "http://192.168.1.10:8000", bridgeConnected: true)),
        .replyRequest(ReplyAsk(id: "g", timestamp: 8, threadId: "t1", source: .outlook, text: "On it", confirmed: true)),
        .replyResult(ReplyResult(id: "g", timestamp: 9, threadId: "t1", success: false, error: "confirmation_required")),
        .chunkMissing(id: "a", missingIndex: 3, timestamp: 10),
        .talkTimeout(id: "a", timestamp: 11),
        .talkInterrupted(id: "a", timestamp: 12),
        .healthUpdate(HealthUpdate(id: "h", timestamp: 13, heartRate: 80, stepsToday: nil, workoutActive: false, workoutType: nil)),
        .bridgeStatus(BridgeStatus(id: "i", timestamp: 14, bridgeConnected: true, openAmikaConnected: false)),
    ]

    @Test(arguments: all)
    func roundTripsThroughADictionary(message: WCMessage) {
        let d = message.dictionary()
        #expect(d["type"] as? String == message.type && d["protocol_version"] as? Int == 1)
        #expect(d["id"] is String && d["timestamp"] is TimeInterval, "22.2: every message has type + id + timestamp")
        #expect(WCMessage(dictionary: d) == message)
    }

    @Test func talkRequestUsesSpecKeys() {
        let d = Self.all[0].dictionary()
        for key in ["session_id", "audio_format", "audio_data", "chunk_index", "total_chunks", "is_final", "context"] {
            #expect(d[key] != nil, "missing \(key)")
        }
        #expect(d["audio_format"] as? String == "pcm16_16k_mono")  // D-47
        #expect((d["context"] as? [String: Any])?["heart_rate"] as? Int == 92)
    }

    @Test func aFullAudioChunkStillFitsInSendMessage() {
        #expect(Self.all[0].fitsInSendMessage())
        let tooBig = WCMessage.talkRequest(TalkChunk(id: "a", sessionId: "s", audioData: Data(count: 20_000), chunkIndex: 0,
                                                     totalChunks: 1, isFinal: true, timestamp: 0, context: WatchContext()))
        #expect(!tooBig.fitsInSendMessage())
    }

    @Test func unknownTypeAndNewerVersionDoNotCrash() {
        #expect(WCMessage(dictionary: ["type": "hologram", "id": "x", "protocol_version": 2]) == .unknown(type: "hologram"))
        let newer: [String: Any] = ["type": "talk_timeout", "id": "x", "timestamp": 1.0, "protocol_version": 2, "new_field": [1, 2]]
        #expect(WCMessage(dictionary: newer) == .talkTimeout(id: "x", timestamp: 1))
        #expect(WCMessage.protocolVersion(of: newer) == 2)
        #expect(WCMessage(dictionary: ["no": "type"]) == nil)
        #expect(WCMessage(dictionary: ["type": "talk_request", "id": "x"]) == nil)
    }

    @Test func numbersArriveAsAnyNumericType() {
        let d: [String: Any] = ["type": "chunk_missing", "id": "x", "missing_index": NSNumber(value: 3), "timestamp": 5]
        #expect(WCMessage(dictionary: d) == .chunkMissing(id: "x", missingIndex: 3, timestamp: 5))
    }

    @Test func watchDigestKeepsTenItems() {
        let many = (0..<14).map { i in
            var it = Self.item
            it.id = "t\(i)"
            return it
        }
        let digest = DigestResponse(digestId: "d", timestamp: "t", needsReplyCount: 14, waitingCount: 0, items: many, summary: "s", moreCount: 2)
        let push = DigestPush(id: "p", digest: digest, timestamp: 0)
        #expect(push.items.count == 10 && push.moreCount == 6)
    }

    @Test func watchSnippetsAreCutTo120Characters() {
        var long = Self.item
        long.snippet = String(repeating: "a", count: 118) + " 👩‍👩‍👧 tail of a 200-character Bridge snippet"
        var short = Self.item
        short.id = "s"
        short.snippet = "See you at 6"
        let digest = DigestResponse(digestId: "d", timestamp: "t", needsReplyCount: 2, waitingCount: 0, items: [long, short],
                                    summary: "s", moreCount: 0)
        let push = DigestPush(id: "p", digest: digest, timestamp: 0)
        #expect(push.items[0].snippet.count <= 120 && push.items[0].snippet.hasSuffix("…"))
        #expect(push.items[0].snippet.hasPrefix(String(repeating: "a", count: 118)))
        #expect(push.items[1].snippet == "See you at 6")
        #expect(DigestPush.watchSnippet(String(repeating: "b", count: 120)) == String(repeating: "b", count: 120))
        // What the Watch keeps is what the round trip gives back: the cut survives encoding.
        #expect(WCMessage(dictionary: WCMessage.digestPush(push).dictionary()) == .digestPush(push))
    }

    @Test func malformedSettingsKeepDefaults() {
        let s = AmikaSettings(wc: ["quiet_start": "25:99", "voice_speed": "warp", "voice_enabled": false])
        #expect(s.quietHours.start == ClockTime(hour: 23, minute: 0) && s.voiceSpeed == .normal && !s.voice)
    }
}

@Suite("Audio chunking (spec 22.3)")
struct AudioTests {
    func pcm(seconds: Double) -> Data {
        Data((0..<Int(seconds * Double(AudioFormat.bytesPerSecond))).map { UInt8($0 % 251) })
    }

    @Test func threeSecondsIsFifteenChunksUnderTenKB() {
        let chunks = AudioChunker.split(pcm(seconds: 3))
        #expect(chunks.count == 15 && chunks.allSatisfy { $0.count <= 9_600 })
        #expect(chunks.reduce(Data(), +) == pcm(seconds: 3))
        #expect(AudioChunker.split(Data()).isEmpty)
        #expect(AudioChunker.split(pcm(seconds: 10)).count == 50)
    }

    @Test func allChunksInAnyOrderComplete() {
        let audio = pcm(seconds: 1)
        let chunks = AudioChunker.split(audio)
        var assembler = ChunkAssembler(startedAt: 0)
        for (i, chunk) in chunks.enumerated().reversed() {
            assembler.add(index: i, data: chunk, isFinal: i == chunks.count - 1, total: -1, at: 1)
        }
        #expect(assembler.next(at: 1) == .complete(audio))
    }

    @Test func missingChunkIsAskedForOnceThenRecovered() {
        let chunks = AudioChunker.split(pcm(seconds: 1))
        var a = ChunkAssembler(startedAt: 0)
        for (i, c) in chunks.enumerated() where i != 3 { a.add(index: i, data: c, isFinal: i == chunks.count - 1, total: -1, at: 1) }
        #expect(a.next(at: 2) == .wait)
        #expect(a.next(at: 3.1) == .requestRetransmit([3]))
        #expect(a.next(at: 3.5) == .wait)
        a.add(index: 3, data: chunks[3], isFinal: false, total: -1, at: 3.6)
        #expect(a.next(at: 3.6) == .complete(pcm(seconds: 1)))
    }

    @Test func stillMissingAfterOneRetryProceedsWithAGap() {
        let chunks = AudioChunker.split(pcm(seconds: 1))
        var a = ChunkAssembler(startedAt: 0)
        for (i, c) in chunks.enumerated() where i != 3 { a.add(index: i, data: c, isFinal: i == chunks.count - 1, total: chunks.count, at: 1) }
        #expect(a.next(at: 3) == .requestRetransmit([3]))
        guard case .proceedWithGaps(let data, let missing) = a.next(at: 5.1) else { Issue.record("expected gaps"); return }
        #expect(missing == [3] && data.count == pcm(seconds: 1).count - chunks[3].count)
    }

    @Test func nothingWithinFiveSecondsTimesOut() {
        var a = ChunkAssembler(startedAt: 10)
        #expect(a.next(at: 14.9) == .wait)
        #expect(a.next(at: 15) == .timedOut)
    }

    @Test func lostFinalChunkDoesNotHangForever() {
        var a = ChunkAssembler(startedAt: 0)
        a.add(index: 0, data: Data([1]), isFinal: false, total: -1, at: 1)
        #expect(a.next(at: 3) == .wait)
        #expect(a.next(at: 6) == .proceedWithGaps(Data([1]), missing: []))
    }

    @Test func playbackWaitsForTwoChunksThenPlaysInOrder() {
        var p = PlaybackBuffer()
        p.add(index: 1, data: Data([1]), isFinal: false)
        #expect(p.takePlayable().isEmpty && p.gap == 0)
        p.add(index: 0, data: Data([0]), isFinal: false)
        #expect(p.takePlayable() == [Data([0]), Data([1])])
        p.add(index: 0, data: Data([9]), isFinal: false)  // duplicate of a played chunk
        p.add(index: 3, data: Data([3]), isFinal: true)
        #expect(p.takePlayable().isEmpty && p.gap == 2)
        p.add(index: 2, data: Data([2]), isFinal: false)
        #expect(p.takePlayable() == [Data([2]), Data([3])] && p.isFinished)
    }

    @Test func aSingleFinalChunkPlaysWithoutWaitingForASecond() {
        var p = PlaybackBuffer()
        p.add(index: 0, data: Data([5]), isFinal: true)
        #expect(p.takePlayable() == [Data([5])] && p.isFinished)
    }

    @Test func wavHeaderDescribes24kMono16bit() {
        let wav = WAV.wrap(pcm: Data(count: 48_000))
        #expect(wav.count == 48_044)
        #expect(String(decoding: wav[0..<4], as: UTF8.self) == "RIFF" && String(decoding: wav[8..<16], as: UTF8.self) == "WAVEfmt ")
        let rate = wav[24..<28].enumerated().reduce(0) { $0 | Int($1.element) << (8 * $1.offset) }
        let size = wav[40..<44].enumerated().reduce(0) { $0 | Int($1.element) << (8 * $1.offset) }
        #expect(rate == 24_000 && size == 48_000 && wav[22] == 1 && wav[34] == 16)
        #expect(WAV.duration(ofPCMBytes: 48_000) == 1.0)
    }
}

@Suite("Reply relay (spec 22.2, 22.3 Phone -> Watch)")
struct ReplyRelayTests {
    @Test func textRidesWithTheFirstChunkAndEachChunkIsResentOnce() {
        let pcm = Data(count: 9_600 * 2 + 100)
        var relay = ReplyRelay(reply: TalkResponse(text: "Hello", audioBase64: pcm.base64EncodedString()), id: "t", sessionId: "s", timestamp: 1)
        #expect(relay.messages.count == 3)
        #expect(relay.messages[0].textChunk == "Hello" && relay.messages[0].textIsFinal)
        #expect(relay.messages[1].textChunk.isEmpty && !relay.messages[1].textIsFinal)
        #expect(relay.messages.map(\.audioIsFinal) == [false, false, true])
        #expect(relay.messages.allSatisfy { $0.audioTotalChunks == 3 })
        #expect(relay.retransmit(index: 1)?.audioChunkIndex == 1)
        #expect(relay.retransmit(index: 1) == nil)
        #expect(relay.retransmit(index: 7) == nil)
    }

    @Test func theCrisisCardRidesWithTheTextOfARelayedReply() {
        var reply = TalkResponse(text: "I'm here.", audioBase64: Data(count: 9_600 * 2 + 100).base64EncodedString())
        reply.care = CareNotice(categories: [.selfHarm])
        let voiced = ReplyRelay(reply: reply, id: "t", sessionId: "s", timestamp: 1).messages
        #expect(voiced.count > 1 && voiced[0].care == reply.care && voiced.dropFirst().allSatisfy { $0.care == nil })
        reply.audioBase64 = nil
        let textOnly = ReplyRelay(reply: reply, id: "t", sessionId: "s", timestamp: 1, mode: .lite).messages
        #expect(textOnly.count == 1 && textOnly[0].care == reply.care)
    }

    @Test func noAudioIsOneTextMessage() {
        var relay = ReplyRelay(reply: TalkResponse(text: "Asleep", fallback: true), id: "t", sessionId: "s", timestamp: 1)
        #expect(relay.messages.count == 1 && relay.messages[0].audioChunk == nil && relay.messages[0].fallback)
        #expect(relay.retransmit(index: 0) == nil)
    }

    /// D-57: when the iPhone says the reply, every message says so, and so does a resend: a resent chunk without the
    /// flag would make the Watch play her voice over the iPhone's.
    @Test func spokenOnPhoneIsOnEveryMessageAndEveryResend() {
        let pcm = Data(count: 9_600 * 2 + 100)
        var onPhone = ReplyRelay(reply: TalkResponse(text: "Hi", audioBase64: pcm.base64EncodedString()), id: "t", sessionId: "s",
                                 timestamp: 1, spokenOnPhone: true)
        #expect(onPhone.messages.allSatisfy { $0.spokenOnPhone })
        #expect(onPhone.retransmit(index: 2)?.spokenOnPhone == true)
        let textOnly = ReplyRelay(reply: TalkResponse(text: "Asleep", fallback: true), id: "t", sessionId: "s", timestamp: 1,
                                  spokenOnPhone: true)
        #expect(textOnly.messages.count == 1 && textOnly.messages[0].spokenOnPhone)
        var onWatch = ReplyRelay(reply: TalkResponse(text: "Hi", audioBase64: pcm.base64EncodedString()), id: "t", sessionId: "s",
                                 timestamp: 1)
        #expect(!onWatch.messages.contains { $0.spokenOnPhone })
        #expect(onWatch.retransmit(index: 1)?.spokenOnPhone == false)
    }
}

@Suite("Chunk reassembly: quick gap requests (docs/PERF.md)")
struct QuickGapRequestTests {
    @Test func defaultStillWaitsTheFullGapWait() {
        var a = ChunkAssembler(startedAt: 0)
        a.add(index: 0, data: Data([1]), isFinal: false, total: -1, at: 0)
        a.add(index: 2, data: Data([3]), isFinal: true, total: 3, at: 0.1)
        #expect(a.next(at: 0.5) == .wait)
        #expect(a.next(at: 2.1) == .requestRetransmit([1]))
    }

    @Test func quickRequestAsksSoonAfterTheGapOpensThenCompletes() {
        var a = ChunkAssembler(startedAt: 0, gapRequestAfter: ChunkAssembler.quickGapRequest)
        a.add(index: 0, data: Data([1]), isFinal: false, total: -1, at: 0)
        a.add(index: 2, data: Data([3]), isFinal: true, total: 3, at: 0.1)
        #expect(a.next(at: 0.1) == .wait)  // a reordered chunk 1 may still be in flight
        #expect(a.next(at: 0.3) == .wait)
        #expect(a.next(at: 0.45) == .requestRetransmit([1]))
        #expect(a.next(at: 0.6) == .wait)  // asked once; no second request
        a.add(index: 1, data: Data([2]), isFinal: false, total: -1, at: 0.7)
        #expect(a.next(at: 0.7) == .complete(Data([1, 2, 3])))
    }

    @Test func quickRequestWorksWhileStillRecording() {
        var a = ChunkAssembler(startedAt: 0, gapRequestAfter: ChunkAssembler.quickGapRequest)
        a.add(index: 0, data: Data([1]), isFinal: false, total: -1, at: 0)
        a.add(index: 2, data: Data([3]), isFinal: false, total: -1, at: 0.4)
        #expect(a.next(at: 0.4) == .wait)
        a.add(index: 3, data: Data([4]), isFinal: false, total: -1, at: 0.6)
        #expect(a.next(at: 0.75) == .requestRetransmit([1]))  // the end is not known yet
    }

    @Test func quickRequestGivesUpAfterOneRetryWithTheEndKnown() {
        var a = ChunkAssembler(startedAt: 0, gapRequestAfter: ChunkAssembler.quickGapRequest)
        a.add(index: 0, data: Data([1]), isFinal: false, total: -1, at: 0)
        a.add(index: 2, data: Data([3]), isFinal: true, total: 3, at: 0.1)
        _ = a.next(at: 0.1)
        #expect(a.next(at: 0.5) == .requestRetransmit([1]))
        #expect(a.next(at: 2.0) == .wait)
        #expect(a.next(at: 2.6) == .proceedWithGaps(Data([1, 3]), missing: [1]))
    }

    @Test func quickRequestNeverHangsWhenTheRequestAndTheFinalChunkAreBothLost() {
        var a = ChunkAssembler(startedAt: 0, gapRequestAfter: ChunkAssembler.quickGapRequest)
        a.add(index: 0, data: Data([1]), isFinal: false, total: -1, at: 0)
        a.add(index: 2, data: Data([3]), isFinal: false, total: -1, at: 0.2)  // then nothing: final lost
        #expect(a.next(at: 0.2) == .wait)
        #expect(a.next(at: 0.5) == .requestRetransmit([1]))  // and this request is lost
        #expect(a.next(at: 2.0) == .wait)
        #expect(a.next(at: 2.6) == .proceedWithGaps(Data([1, 3]), missing: [1]))
    }
}

@Suite("Playback skips a gap that is not coming (spec 22.3 'plays with gap', docs/PERF.md)")
struct PlaybackGapSkipTests {
    static func chunk(_ n: UInt8) -> Data { Data([n, n]) }

    @Test func aMissingMiddleChunkIsSkippedAfterTheTimeout() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Self.chunk(0), isFinal: false)
        b.add(index: 1, data: Self.chunk(1), isFinal: false)
        #expect(b.takePlayable(at: 0) == [Self.chunk(0), Self.chunk(1)])
        b.add(index: 3, data: Self.chunk(3), isFinal: true)
        #expect(b.takePlayable(at: 0.1).isEmpty && b.gap == 2)
        #expect(b.takePlayable(at: 0.9).isEmpty)  // still waiting for the resend
        #expect(b.takePlayable(at: 1.1) == [Self.chunk(3)])
        #expect(b.isFinished)
    }

    @Test func aLostFirstChunkDoesNotKeepHerSilent() {
        var b = PlaybackBuffer()
        b.add(index: 1, data: Self.chunk(1), isFinal: false)
        b.add(index: 2, data: Self.chunk(2), isFinal: false)
        #expect(b.takePlayable(at: 0).isEmpty)
        #expect(b.takePlayable(at: 1.0) == [Self.chunk(1), Self.chunk(2)])
    }

    @Test func aResendInTimeIsPlayedInOrder() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Self.chunk(0), isFinal: false)
        b.add(index: 1, data: Self.chunk(1), isFinal: false)
        #expect(b.takePlayable(at: 0).count == 2)
        b.add(index: 3, data: Self.chunk(3), isFinal: true)
        #expect(b.takePlayable(at: 0.1).isEmpty)
        b.add(index: 2, data: Self.chunk(2), isFinal: false)
        #expect(b.takePlayable(at: 0.6) == [Self.chunk(2), Self.chunk(3)])
    }

    @Test func theOldCallNeverSkips() {
        var b = PlaybackBuffer()
        b.add(index: 1, data: Self.chunk(1), isFinal: false)
        b.add(index: 2, data: Self.chunk(2), isFinal: false)
        #expect(b.takePlayable().isEmpty && b.gap == 0)
    }

    @Test func aLostSecondChunkIsAskedForAndSkippedBeforeStart() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Self.chunk(0), isFinal: false)
        b.add(index: 2, data: Self.chunk(2), isFinal: false)
        #expect(b.takePlayable(at: 0).isEmpty)
        #expect(b.gap == 1)  // v1 reported no gap here, so the Watch never asked for chunk 1
        #expect(b.takePlayable(at: 1.0) == [Self.chunk(0), Self.chunk(2)])
    }
}

@Suite("Watch voice resends keep is_final (docs/PERF.md)")
struct SentVoiceChunksTests {
    @Test func theLastChunkIsResentAsFinal() throws {
        var sent = SentVoiceChunks()
        sent.record(index: 0, data: Data([0]), isFinal: false)
        sent.record(index: 1, data: Data([1]), isFinal: true)
        let last = try #require(sent.resend(index: 1, id: "t", sessionId: "s", timestamp: 5, context: WatchContext()))
        #expect(last.isFinal && last.totalChunks == 2 && last.audioData == Data([1]) && last.chunkIndex == 1)
        let first = try #require(sent.resend(index: 0, id: "t", sessionId: "s", timestamp: 5, context: WatchContext()))
        #expect(!first.isFinal && first.totalChunks == -1)
    }

    @Test func aChunkNeverSentIsNotResent() {
        var sent = SentVoiceChunks()
        sent.record(index: 0, data: Data([0]), isFinal: false)
        #expect(sent.resend(index: 3, id: "t", sessionId: "s", timestamp: 0, context: WatchContext()) == nil)
        #expect(sent.finalIndex == nil)
    }

    @Test func aResentFinalChunkEndsTheIPhonesTurn() throws {
        var sent = SentVoiceChunks()
        sent.record(index: 0, data: Data(repeating: 1, count: 4), isFinal: false)
        sent.record(index: 1, data: Data(repeating: 2, count: 4), isFinal: true)
        var assembler = ChunkAssembler(startedAt: 0)
        assembler.add(index: 0, data: Data(repeating: 1, count: 4), isFinal: false, total: -1, at: 0)
        let last = try #require(sent.resend(index: 1, id: "t", sessionId: "s", timestamp: 0, context: WatchContext()))
        assembler.add(index: last.chunkIndex, data: last.audioData, isFinal: last.isFinal, total: last.totalChunks, at: 0.1)
        #expect(assembler.next(at: 0.1) == .complete(Data(repeating: 1, count: 4) + Data(repeating: 2, count: 4)))  // no wait
    }
}

@Suite("Reply relay carries Lite mode")
struct ReplyRelayModeTests {
    @Test func everyMessageCarriesTheMode() {
        let audio = Data(count: wcMaxChunkBytes * 2 + 10)
        let relay = ReplyRelay(reply: TalkResponse(text: "hi", audioBase64: audio.base64EncodedString()), id: "t", sessionId: "s", timestamp: 0, mode: .lite)
        #expect(relay.messages.count == 3 && relay.messages.allSatisfy { $0.mode == .lite })
        let quiet = ReplyRelay(reply: TalkResponse(text: "hi"), id: "t", sessionId: "s", timestamp: 0, mode: .lite)
        #expect(quiet.messages.count == 1 && quiet.messages[0].mode == .lite)
        #expect(ReplyRelay(reply: TalkResponse(text: "hi"), id: "t", sessionId: "s", timestamp: 0).messages[0].mode == .full)
    }
}

@Suite("Review B1: a finished turn is never started again by a late resend")
struct FinishedTalksTests {
    @Test func aFinishedIdIsRemembered() {
        var done = FinishedTalks()
        #expect(!done.contains("a"))
        done.insert("a")
        #expect(done.contains("a"))
    }

    @Test func itIsBounded() {
        var done = FinishedTalks(capacity: 3)
        for id in ["a", "b", "c", "d"] { done.insert(id) }
        #expect(!done.contains("a") && done.contains("b") && done.contains("d") && done.count == 3)
        done.insert("d")  // again: no growth, no eviction
        #expect(done.count == 3 && done.contains("b"))
    }
}

@Suite("Review B2: a lost final voice chunk is asked for and the reply always finishes")
struct PlaybackEndTests {
    static func chunk(_ i: Int) -> Data { Data([UInt8(i), UInt8(i)]) }

    @Test func aLostFinalOfThreeIsAskedForAfterTheTailWait() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Self.chunk(0), isFinal: false, total: 3, at: 0)
        b.add(index: 1, data: Self.chunk(1), isFinal: false, total: 3, at: 0.1)
        #expect(b.takePlayable(at: 0.1).count == 2)
        #expect(b.missingChunks(at: 0.2).isEmpty)  // chunk 2 may still be on its way
        #expect(b.missingChunks(at: 0.1 + PlaybackBuffer.tailWait) == [2])
        #expect(b.missingChunks(at: 1.0).isEmpty)  // asked once
    }

    @Test func aLostFinalOfThreeEndsTheReply() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Self.chunk(0), isFinal: false, total: 3, at: 0)
        b.add(index: 1, data: Self.chunk(1), isFinal: false, total: 3, at: 0)
        _ = b.takePlayable(at: 0)
        _ = b.takePlayable(at: 0.5)  // the end is missing from here (tailWait)
        #expect(!b.isFinished)
        _ = b.takePlayable(at: 0.5 + PlaybackBuffer.gapSkipAfter)  // held that long: skipped, the reply is over
        #expect(b.isFinished)
    }

    @Test func aLostFinalOfTwoStillPlaysTheFirstAndEnds() {
        var c = PlaybackBuffer()
        c.add(index: 0, data: Self.chunk(0), isFinal: false, total: 2, at: 0)
        #expect(c.takePlayable(at: 0).isEmpty)  // spec 22.3: wait for 2 chunks
        let out = c.takePlayable(at: 0.5) + c.takePlayable(at: 100)
        #expect(out == [Self.chunk(0)] && c.isFinished)
    }

    @Test func aResentFinalInTimeIsPlayed() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Self.chunk(0), isFinal: false, total: 3, at: 0)
        b.add(index: 1, data: Self.chunk(1), isFinal: false, total: 3, at: 0)
        _ = b.takePlayable(at: 0)
        #expect(b.missingChunks(at: 0.5) == [2])
        b.add(index: 2, data: Self.chunk(2), isFinal: true, total: 3, at: 0.8)
        #expect(b.takePlayable(at: 0.8) == [Self.chunk(2)] && b.isFinished)
    }

    @Test func holesBelowTheHighestAreAskedForAtOnceEachOnce() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Self.chunk(0), isFinal: false, total: 6, at: 0)
        b.add(index: 2, data: Self.chunk(2), isFinal: false, total: 6, at: 0)
        b.add(index: 4, data: Self.chunk(4), isFinal: false, total: 6, at: 0)
        #expect(b.missingChunks(at: 0) == [1, 3])  // every hole, not only the lowest
        #expect(b.missingChunks(at: 0.1).isEmpty)
    }

    @Test func withoutATotalTheOldRulesHold() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Self.chunk(0), isFinal: false, total: -1, at: 0)
        b.add(index: 1, data: Self.chunk(1), isFinal: false, total: -1, at: 0)
        _ = b.takePlayable(at: 0)
        #expect(b.missingChunks(at: 100).isEmpty && !b.isFinished)
    }
}

@Suite("Review B2: Talk leaves Speaking when her voice stops coming")
struct SpeakingStallTests {
    @Test func speakingEndsOnceThePlayedAudioRanOutAndNothingCame() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.audioProgress(playsUntil: 2.6), now: 2)
        m.handle(.reply(text: "Hi", hasAudio: true, fallback: false), now: 2)
        #expect(!m.audioStalled(at: 4))
        m.handle(.audioProgress(playsUntil: 5), now: 4)
        #expect(!m.audioStalled(at: 5 + TalkMachine.speakingGrace - 0.1))
        #expect(m.audioStalled(at: 5 + TalkMachine.speakingGrace))
        m.handle(.audioFinished, now: 9)
        #expect(m.state == .idle && !m.audioStalled(at: 100))
    }

    @Test func theSystemVoiceIsNeverCutByTheStallRule() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.reply(text: "Hi", hasAudio: false, fallback: true), now: 2)
        #expect(!m.audioStalled(at: 100))
    }

    @Test func aStaleClockNeverCutsTheSystemVoice() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.audioProgress(playsUntil: 1.5), now: 1.5)
        m.handle(.reply(text: "Hi", hasAudio: false, fallback: true), now: 2)
        #expect(!m.audioStalled(at: 100))
    }

    @Test func aNewTurnForgetsTheLastOnesAudio() {
        var m = TalkMachine()
        m.handle(.audioProgress(playsUntil: 1), now: 0)
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 50)
        m.handle(.recordingEnded(hadAudio: true), now: 51)
        m.handle(.reply(text: "Hi", hasAudio: false, fallback: true), now: 52)
        #expect(!m.audioStalled(at: 100))
    }
}

@Suite("Spec 22.3-u6: a turn whose chunks are all lost times out in 5 s")
struct TalkStartTimeoutTests {
    @Test func talkStartRoundTrips() {
        let m = WCMessage.talkStart(id: "t", sessionId: "s", timestamp: 3)
        #expect(m.type == "talk_start")
        #expect(WCMessage(dictionary: m.dictionary()) == m)
    }

    @Test func theWatchAcceptsTheTimeoutWhileStillListening() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        let stopRecorder = m.handle(.timeoutFromPhone, now: 5.1)
        #expect(stopRecorder && m.state == .failed(.didNotHear))
    }

    @Test func anAnnouncedTurnWithNoChunkTimesOut() {
        var a = ChunkAssembler(startedAt: 0, gapRequestAfter: ChunkAssembler.quickGapRequest)
        #expect(a.next(at: 4.9) == .wait)
        #expect(a.next(at: ChunkAssembler.startTimeout) == .timedOut)
    }
}

@Suite("Spec 17.6: up to 3 gap requests, 2 s apart")
struct GapRetryTests {
    static func c(_ i: Int) -> Data { Data([UInt8(i)]) }

    @Test func aGapIsAskedForAgainAfterTheBackoffUpToThreeTimes() {
        var a = ChunkAssembler(startedAt: 0, gapRequestAfter: 0.3, maxRequests: 3)
        a.add(index: 0, data: Self.c(0), isFinal: false, total: -1, at: 0)
        a.add(index: 2, data: Self.c(2), isFinal: true, total: 3, at: 0.1)
        #expect(a.next(at: 0.1) == .wait)  // PhoneModel checks on every chunk: the gap is seen here
        #expect(a.next(at: 0.4) == .requestRetransmit([1]))
        #expect(a.next(at: 2.3) == .wait)
        #expect(a.next(at: 2.4) == .requestRetransmit([1]))  // 2 s after the first
        #expect(a.next(at: 4.4) == .requestRetransmit([1]))  // third and last
        #expect(a.next(at: 6.3) == .wait)
        #expect(a.next(at: 6.4) == .proceedWithGaps(Self.c(0) + Self.c(2), missing: [1]))
    }

    @Test func oneRequestStaysTheDefault() {
        var a = ChunkAssembler(startedAt: 0, gapRequestAfter: 0.3)
        a.add(index: 0, data: Self.c(0), isFinal: false, total: -1, at: 0)
        a.add(index: 2, data: Self.c(2), isFinal: true, total: 3, at: 0.1)
        #expect(a.next(at: 0.1) == .wait)  // PhoneModel checks on every chunk: the gap is seen here
        #expect(a.next(at: 0.4) == .requestRetransmit([1]))
        #expect(a.next(at: 2.4) == .proceedWithGaps(Self.c(0) + Self.c(2), missing: [1]))
    }

    @Test func aResentChunkEndsTheRetries() {
        var a = ChunkAssembler(startedAt: 0, gapRequestAfter: 0.3, maxRequests: 3)
        a.add(index: 0, data: Self.c(0), isFinal: false, total: -1, at: 0)
        a.add(index: 2, data: Self.c(2), isFinal: true, total: 3, at: 0.1)
        _ = a.next(at: 0.1)
        _ = a.next(at: 0.4)
        a.add(index: 1, data: Self.c(1), isFinal: false, total: -1, at: 1)
        #expect(a.next(at: 1) == .complete(Self.c(0) + Self.c(1) + Self.c(2)))
    }
}

@Suite("Spec 17.6: a voice message fits WatchConnectivity's limits")
struct MessageSizeTests {
    @Test func theLargestTalkMessagesSerializeWellUnderTheLimit() throws {
        let chunk = WCMessage.talkRequest(TalkChunk(id: UUID().uuidString, sessionId: UUID().uuidString,
                                                    audioData: Data(count: wcMaxChunkBytes), chunkIndex: 74, totalChunks: 75,
                                                    isFinal: true, timestamp: 1_764_000_000, context: WatchContext()))
        let reply = WCMessage.talkReply(TalkReplyChunk(id: UUID().uuidString, sessionId: UUID().uuidString,
                                                       textChunk: String(repeating: "word ", count: 120), textIsFinal: true,
                                                       audioChunk: Data(count: wcMaxChunkBytes), audioChunkIndex: 0, audioTotalChunks: 30,
                                                       audioIsFinal: false, avatarState: "talking", fallback: false, error: "",
                                                       timestamp: 1_764_000_000))
        for message in [chunk, reply] {
            let bytes = try PropertyListSerialization.data(fromPropertyList: message.dictionary(), format: .binary, options: 0).count
            print("SIZE \(message.type): \(bytes) bytes as a binary plist")
            #expect(bytes < 65_536, "sendMessage's limit (spec 17.6)")
        }
    }
}

/// D-47: the mic upload is 16 kHz, her replies stay 24 kHz.
@Suite("Upload and reply formats (D-47)")
struct UploadReplyFormatTests {
    @Test func theTwoFormats() {
        #expect(AudioFormat.uploadSampleRate == 16_000 && AudioFormat.uploadBytesPerSecond == 32_000)
        #expect(AudioFormat.replySampleRate == 24_000 && AudioFormat.replyBytesPerSecond == 48_000)
        #expect(AudioFormat.sampleRate == AudioFormat.replySampleRate && AudioFormat.bytesPerSecond == AudioFormat.replyBytesPerSecond)
        #expect(AudioFormat.uploadChunkBytes == 6_400 && wcMaxChunkBytes == 9_600)  // both 0.2 s
        #expect(AudioFormat.maxUploadBytes == 480_000)
        #expect(AudioFormat.uploadSeconds(ofBytes: 480_000) == 15)
        #expect(WAV.duration(ofPCMBytes: 48_000) == 1)  // playback durations are reply-rate
    }

    @Test func formatNames() {
        #expect(AudioFormat.pcmFormatName(sampleRate: 16_000) == "pcm16_16k_mono")
        #expect(AudioFormat.pcmFormatName(sampleRate: 24_000) == "pcm16_24k_mono")
        #expect(AudioFormat.sampleRate(ofFormatName: "pcm16_16k_mono") == 16_000)
        #expect(AudioFormat.sampleRate(ofFormatName: "pcm16_24k_mono") == 24_000)
        #expect(AudioFormat.sampleRate(ofFormatName: "aac_32k") == nil)
        #expect(AudioFormat.sampleRate(ofFormatName: "pcm16_xk_mono") == nil)
    }

    @Test func audioRequestSaysItsRate() throws {
        let ctx = TalkContext(time: "t", timezone: "z", device: "watch")
        let now = AudioRequest(sessionId: "s", pcm: Data(count: 4), context: ctx)
        #expect(now.audioFormat == "pcm16_16k_mono" && now.sampleRate == 16_000)
        let old = AudioRequest(sessionId: "s", pcm: Data(count: 4), context: ctx, sampleRate: 24_000)
        #expect(old.audioFormat == "pcm16_24k_mono")
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(now)) as! [String: Any]
        #expect(json["audio_format"] as? String == "pcm16_16k_mono")
    }

    @Test func talkRequestCarriesTheRate() throws {
        let chunk = TalkChunk(id: "a", sessionId: "s", audioData: Data(count: AudioFormat.uploadChunkBytes), chunkIndex: 0,
                              totalChunks: -1, isFinal: false, timestamp: 1, context: WatchContext())
        #expect(chunk.sampleRate == 16_000)
        var d = WCMessage.talkRequest(chunk).dictionary()
        #expect(d["audio_format"] as? String == "pcm16_16k_mono")
        #expect(WCMessage(dictionary: d) == .talkRequest(chunk))
        // An older Watch: "pcm16_24k_mono", or no audio_format at all, is 24 kHz.
        d["audio_format"] = "pcm16_24k_mono"
        guard case .talkRequest(let old)? = WCMessage(dictionary: d) else { Issue.record("not a talk_request"); return }
        #expect(old.sampleRate == 24_000)
        d.removeValue(forKey: "audio_format")
        guard case .talkRequest(let older)? = WCMessage(dictionary: d) else { Issue.record("not a talk_request"); return }
        #expect(older.sampleRate == 24_000)
    }

    @Test func aFullUploadChunkStillFitsOneMessage() throws {
        let chunk = TalkChunk(id: UUID().uuidString, sessionId: UUID().uuidString, audioData: Data(count: AudioFormat.uploadChunkBytes),
                              chunkIndex: 74, totalChunks: 75, isFinal: true, timestamp: 1_764_600_000, context: WatchContext())
        let size = try PropertyListSerialization.data(fromPropertyList: WCMessage.talkRequest(chunk).dictionary(),
                                                      format: .binary, options: 0).count
        #expect(size < 10_240)
    }

    @Test func aRecorderAtTheUploadRateCapsAtTenSecondsOf16k() {
        var r = UtteranceRecorder(sampleRate: AudioFormat.uploadSampleRate)
        let loud = [Int16](repeating: 0, count: 0) + (0..<16_000).map { Int16(8_000 * sin(Double($0) * 0.3)) }
        var outcome = UtteranceRecorder.Outcome.recording
        for _ in 0..<11 where outcome == .recording { outcome = r.feed(loud) }
        guard case .done(let samples) = outcome else { Issue.record("not done: \(outcome)"); return }
        #expect(samples.count == AudioFormat.uploadSampleRate * 10)
    }
}

/// Re-review B1: the skip clock starts once her queued voice runs out, not when the gap shows in the buffer.
@Suite("Voice gap skip waits for the player to run dry")
struct SkipWhenDryTests {
    static let chunk = Data(count: wcMaxChunkBytes)  // 0.2 s of her voice
    static let total = 30

    /// The reviewer's probe: chunks 0-19 arrive with 10 lost; 0-9 (2.0 s) are handed to the player at 1.71 s.
    func buffer() -> PlaybackBuffer {
        var b = PlaybackBuffer()
        for i in 0..<20 where i != 10 { b.add(index: i, data: Self.chunk, isFinal: false, total: Self.total, at: 1.71) }
        return b
    }

    @Test func aResendThatComesWhileSheStillSpeaksIsPlayed() {
        var b = buffer()
        var playsUntil: TimeInterval = 0
        func drain(_ now: TimeInterval) -> [Data] {
            let out = b.takePlayable(at: now, playsUntil: playsUntil)
            playsUntil = max(playsUntil, now) + Double(out.reduce(0) { $0 + $1.count }) / Double(AudioFormat.replyBytesPerSecond)
            return out
        }
        #expect(drain(1.71).count == 10)
        #expect(abs(playsUntil - 3.71) < 1e-9)
        #expect(drain(2.72).isEmpty)  // 1 s after the gap showed, but she speaks until 3.71: no skip
        b.add(index: 10, data: Self.chunk, isFinal: false, total: Self.total, at: 2.9)
        #expect(drain(2.9).count == 10)  // 10-19, nothing cut
        #expect(b.skipped.isEmpty && b.skippedThenArrived == 0)
    }

    @Test func theOldClockCutsThatResend() {
        var b = buffer()
        #expect(b.takePlayable(at: 1.71).count == 10)
        #expect(b.takePlayable(at: 2.72).count == 9)  // skipped 10 while 0-9 still play
        b.add(index: 10, data: Self.chunk, isFinal: false, total: Self.total, at: 2.9)
        #expect(b.skipped == [10] && b.skippedThenArrived == 1)
    }

    @Test func aGapThatNeverComesIsSkippedOneSecondAfterTheVoiceRanOut() {
        var b = buffer()
        _ = b.takePlayable(at: 1.71, playsUntil: nil)
        #expect(b.takePlayable(at: 3.71, playsUntil: 3.71).isEmpty)  // dry now: the clock starts
        #expect(b.takePlayable(at: 4.6, playsUntil: 3.71).isEmpty)
        #expect(b.takePlayable(at: 4.71, playsUntil: 3.71).count == 9)
        #expect(b.skipped == [10])
    }

    @Test func beforeAnythingPlaysTheClockStartsWhenTheGapShows() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Self.chunk, isFinal: false, total: 3, at: 0)
        b.add(index: 2, data: Self.chunk, isFinal: true, total: 3, at: 0.1)
        #expect(b.takePlayable(at: 0.1, playsUntil: nil).count == 1)  // the end is known: 0 plays, until 0.3
        #expect(b.takePlayable(at: 1.2, playsUntil: 0.3).isEmpty)  // gap seen at 0.1, dry at 0.3: skip at 1.3
        #expect(b.takePlayable(at: 1.3, playsUntil: 0.3).count == 1)  // 2, after skipping 1
        #expect(b.skipped == [1] && b.isFinished)
    }

    @Test func aLostEndIsStillSkippedSoTheReplyFinishes() {
        var b = PlaybackBuffer()
        for i in 0..<2 { b.add(index: i, data: Self.chunk, isFinal: false, total: 3, at: 0) }
        let out = b.takePlayable(at: 0, playsUntil: nil)
        #expect(out.count == 2 && !b.isFinished)
        #expect(b.takePlayable(at: 0.5, playsUntil: 0.4).isEmpty)  // dry at 0.4; the end counts as missing at tailWait
        #expect(b.takePlayable(at: 1.4, playsUntil: 0.4).isEmpty)
        _ = b.takePlayable(at: 1.5, playsUntil: 0.4)
        #expect(b.isFinished && b.skipped == [2])
    }
}

/// v1.5 streaming: text that arrives in parts keeps Thinking alive; silence still gives up after 30 s.
@Suite("A streamed reply is not too slow")
struct ReplyProgressTests {
    @Test func partsOfHerTextRestartTheGiveUpClock() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.tick, now: 12)
        #expect(m.state == .thinking(since: 1, slow: true))
        m.handle(.replyProgress, now: 25)
        #expect(m.state == .thinking(since: 25, slow: true))  // the label does not flip back
        m.handle(.tick, now: 40)  // 39 s after the turn, 15 s after her last words
        #expect(m.state == .thinking(since: 25, slow: true))
        m.handle(.replyProgress, now: 50)
        m.handle(.reply(text: "A long answer.", hasAudio: false, fallback: false), now: 70)
        #expect(m.state == .speaking(text: "A long answer.", fallback: true))
    }

    @Test func aStreamThatGoesQuietStillGivesUp() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.replyProgress, now: 5)
        m.handle(.tick, now: 5 + TalkMachine.giveUpAfter - 0.1)
        #expect(m.state == .thinking(since: 5, slow: true))
        m.handle(.tick, now: 5 + TalkMachine.giveUpAfter)
        #expect(m.state == .failed(.tooSlow))
    }

    @Test func aTurnStoppedBeforeAnythingCameEndsThinkingQuietly() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.replyCancelled, now: 3)
        #expect(m.state == .idle)
        m.handle(.tick, now: 60)
        #expect(m.state == .idle)
        // Only Thinking: a reply that is showing or playing is not cleared by it.
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 61)
        m.handle(.replyCancelled, now: 62)
        #expect(m.state == .listening(startedAt: 61))
        m.handle(.recordingEnded(hadAudio: true), now: 63)
        m.handle(.reply(text: "Hi", hasAudio: true, fallback: false), now: 64)
        m.handle(.replyCancelled, now: 65)
        #expect(m.state == .idle)  // a stopped turn that was already speaking ends too
    }

    @Test func partOfHerTextThenStopOnTheWatchIsOver() {
        // Review r2 B1: tapTalk, recordingEnded, replyProgress, stop; the iPhone's closing message must not speak.
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.replyProgress, now: 3)
        m.handle(.stop, now: 4)
        #expect(m.state == .idle)
        m.handle(.replyCancelled, now: 4.5)  // what the Watch fires for a final message with error "interrupted"
        #expect(m.state == .idle)
        m.handle(.reply(text: "Hi! It is", hasAudio: false, fallback: false), now: 5)  // even a stray reply: no Speaking
        #expect(m.state == .idle)
        m.handle(.tick, now: 60)
        #expect(m.state == .idle)
    }

    @Test func partOfHerTextThenAnInterruptedEndIsOverWithoutSpeech() {
        // Stopped on the iPhone after some text reached the Watch and before any voice.
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.replyProgress, now: 3)
        #expect(m.state == .thinking(since: 3, slow: false))
        m.handle(.replyCancelled, now: 4)
        #expect(m.state == .idle)
        // And with her voice already playing (Thinking became Speaking with the first audio).
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 10)
        m.handle(.recordingEnded(hadAudio: true), now: 11)
        m.handle(.audioPlaying(playsUntil: 14), now: 12)
        m.handle(.replyCancelled, now: 13)
        #expect(m.state == .idle && !m.audioStalled(at: 30))
    }

    @Test func progressOutsideThinkingChangesNothing() {
        var m = TalkMachine()
        m.handle(.replyProgress, now: 1)
        #expect(m.state == .idle)
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 2)
        m.handle(.replyProgress, now: 3)
        #expect(m.state == .listening(startedAt: 2))
        m.handle(.recordingEnded(hadAudio: true), now: 4)
        m.handle(.audioPlaying(playsUntil: 8), now: 5)
        m.handle(.replyProgress, now: 6)
        #expect(m.state == .speaking(text: "", fallback: false))
    }
}

/// Re-review N1: her voice playing moves Thinking to Speaking even if the chunk with her text never comes.
@Suite("Speaking starts with her voice")
struct SpeakingStartsWithVoiceTests {
    @Test func voiceBeforeTextIsSpeaking() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.audioPlaying(playsUntil: 4), now: 3)
        #expect(m.state == .speaking(text: "", fallback: false))
        m.handle(.tick, now: 40)  // no "taking too long" while she speaks
        #expect(m.state == .speaking(text: "", fallback: false))
        m.handle(.reply(text: "Hi there", hasAudio: true, fallback: false), now: 3.5)  // her text, late
        #expect(m.state == .speaking(text: "Hi there", fallback: false))
        #expect(!m.audioStalled(at: 6.9) && m.audioStalled(at: 7))
        m.handle(.audioFinished, now: 7)
        #expect(m.state == .idle)
    }

    @Test func textNeverComingStillEnds() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.audioPlaying(playsUntil: 4), now: 3)
        #expect(m.audioStalled(at: 7))  // the 3 s grace after her voice ran out
    }

    @Test func playingWhileIdleChangesNothing() {
        var m = TalkMachine()
        m.handle(.audioPlaying(playsUntil: 4), now: 3)
        #expect(m.state == .idle)
    }

    @Test func aSecondReplyDoesNotReplaceShownText() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.reply(text: "One", hasAudio: true, fallback: false), now: 2)
        m.handle(.reply(text: "OneOne", hasAudio: true, fallback: false), now: 2.5)
        #expect(m.state == .speaking(text: "One", fallback: false))
    }
}

/// docs/reviews/v15-perf-r3.md B1: the Watch's own drain loop (ReplyVoiceQueue, called by WatchViewModel on every
/// chunk and on its 0.5 s timer), driven here the way the app drives it.
@Suite("Review r3 B1: the shipped Watch loop skips a chunk that never comes")
struct ReplyVoiceQueueTests {
    static func chunk(_ i: Int) -> Data { Data(repeating: UInt8(i), count: wcMaxChunkBytes) }  // 0.2 s of her voice

    /// Runs the app's loop: chunks arrive at their times, the timer fires every 0.5 s for `seconds`.
    static func run(arrivals: [(at: Double, index: Int)], total: Int, seconds: Double = 60,
                    tickPhase: Double = 0.13) -> (played: [Int], asked: [Int], queue: ReplyVoiceQueue, endedAt: Double?, firstAt: Double?) {
        var queue = ReplyVoiceQueue()
        var played: [Int] = [], asked: [Int] = []
        var endedAt: Double?, firstAt: Double?
        func apply(_ step: ReplyVoiceQueue.Step, _ t: Double) {
            if step.isFirstVoice { firstAt = t }
            played += step.play.map { Int($0[0]) }
            asked += step.ask
            if step.endedNow { endedAt = t }
        }
        var events: [(t: Double, index: Int?)] = arrivals.map { ($0.at, $0.index) }
        var t = tickPhase
        while t <= seconds { events.append((t, nil)); t += 0.5 }
        for event in events.sorted(by: { $0.t < $1.t }) {
            if let index = event.index {
                queue.receive(index: index, data: chunk(index), isFinal: index == total - 1, total: total, at: event.t)
                apply(queue.drain(at: event.t), event.t)
            } else if let step = queue.tick(at: event.t) {
                apply(step, event.t)
            }
        }
        return (played, asked, queue, endedAt, firstAt)
    }

    /// 20 chunks, 0.1 s apart from 1.0 s on; `lost` never arrive (their one resend is lost too).
    static func reply(lost: Set<Int>, total: Int = 20) -> [(at: Double, index: Int)] {
        (0..<total).filter { !lost.contains($0) }.map { (1.0 + Double($0) * 0.1, $0) }
    }

    @Test func aLostMiddleChunkIsSkippedAndTheRestOfHerReplyPlays() {
        let r = Self.run(arrivals: Self.reply(lost: [10]), total: 20)
        #expect(r.played == Array(0..<10) + Array(11..<20))
        #expect(r.queue.buffer.skipped == [10] && r.queue.isFinished && r.asked == [10])
        // Chunks 0-9 (2.0 s) start at 1.1 s and run out at 3.1 s; the skip comes 1 s after that, on the next 0.5 s tick.
        let resumedAt = r.endedAt ?? .infinity
        #expect(resumedAt >= 3.1 + PlaybackBuffer.gapSkipAfter && resumedAt <= 3.1 + PlaybackBuffer.gapSkipAfter + 0.5)
    }

    @Test func aLostFirstChunkStillLetsHerBeHeard() {
        let r = Self.run(arrivals: Self.reply(lost: [0]), total: 20)
        #expect(r.played == Array(1..<20) && r.queue.buffer.skipped == [0] && r.queue.isFinished)
        let first = r.firstAt ?? .infinity
        #expect(first <= 1.2 + PlaybackBuffer.gapSkipAfter + 0.5)  // gap seen at 1.2 s, nothing queued: 1 s, next tick
    }

    @Test func aLostLastChunkEndsTheReplyByTheSkipNotTheStallRule() {
        let r = Self.run(arrivals: Self.reply(lost: [19]), total: 20)
        #expect(r.played == Array(0..<19) && r.queue.buffer.skipped == [19] && r.queue.isFinished && r.asked == [19])
        // 19 chunks (3.8 s) from 1.1 s run out at 4.9 s: over within 1.5 s of that, before TalkMachine's 3 s stall rule.
        let ended = r.endedAt ?? .infinity
        #expect(ended <= 4.9 + PlaybackBuffer.gapSkipAfter + 0.5 && ended < 4.9 + TalkMachine.speakingGrace)
    }

    @Test func everyTimerPhaseSkips() {
        for phase in stride(from: 0.01, to: 0.5, by: 0.07) {
            let r = Self.run(arrivals: Self.reply(lost: [3, 10]), total: 20, tickPhase: phase)
            #expect(r.played == [0, 1, 2] + Array(4..<10) + Array(11..<20), "phase \(phase)")
            #expect(r.queue.isFinished)
        }
    }

    @Test func aResendThatComesWhileSheStillSpeaksIsPlayedInOrder() {
        // r2 B1 must stay fixed: chunk 10's resend lands at 2.9 s, while chunks 0-9 play until 3.1 s.
        let r = Self.run(arrivals: Self.reply(lost: [10]) + [(2.9, 10)], total: 20)
        #expect(r.played == Array(0..<20) && r.queue.buffer.skipped.isEmpty && r.queue.isFinished)
    }

    @Test func playsUntilMovesOnlyWhenVoiceIsHandedOver() {
        var q = ReplyVoiceQueue()
        q.receive(index: 0, data: Self.chunk(0), isFinal: false, total: 4, at: 1)
        q.receive(index: 1, data: Self.chunk(1), isFinal: false, total: 4, at: 1)
        let first = q.drain(at: 1)
        #expect(first.play.count == 2 && first.isFirstVoice && abs(first.playsUntil - 1.4) < 1e-9)
        for t in [1.5, 2.0, 2.3] {  // dry, nothing more came: the estimate stays where her voice ended
            let step = q.tick(at: t)
            #expect(step?.play.isEmpty == true && abs(q.playsUntil - 1.4) < 1e-9)
        }
        q.receive(index: 2, data: Self.chunk(2), isFinal: false, total: 4, at: 2.35)
        let late = q.drain(at: 2.35)
        #expect(late.play.count == 1 && !late.isFirstVoice && abs(q.playsUntil - 2.55) < 1e-9)  // from now, not from 1.4
    }

    @Test func theTimerDoesNothingBeforeVoiceComesOrAfterTheEnd() {
        var q = ReplyVoiceQueue()
        #expect(q.tick(at: 5) == nil && !q.hasAudio)
        q.receive(index: 0, data: Self.chunk(0), isFinal: true, total: 1, at: 6)
        let only = q.drain(at: 6)
        #expect(only.play.count == 1 && only.finished && only.endedNow && only.isFirstVoice)
        #expect(q.tick(at: 6.5) == nil)
    }
}

@Suite("Review r3 B2: a talk_timeout while listening stops the mic")
struct RecorderStopTests {
    static func listening() -> TalkMachine {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        return m
    }

    @Test func aTimeoutFromTheIPhoneWhileListeningStopsTheRecorderAndSendsNothingMore() {
        var m = Self.listening()
        let mustStop = m.handle(.timeoutFromPhone, now: 5.2)
        #expect(mustStop && m.state == .failed(.didNotHear))
        #expect(m.recorderStop(mustStop: mustStop) == .discard)
    }

    @Test func theFifteenSecondCapStopsAndSendsTheRest() {
        var m = Self.listening()
        let mustStop = m.handle(.tick, now: TalkMachine.maxListen)
        #expect(m.recorderStop(mustStop: mustStop) == .sendTheRest)
    }

    @Test func stopWhileListeningDiscards() {
        var m = Self.listening()
        let mustStop = m.handle(.stop, now: 2)
        #expect(m.state == .idle && m.recorderStop(mustStop: mustStop) == .discard)
    }

    @Test func nothingStopsWhenHandleDidNotAsk() {
        var m = Self.listening()
        #expect(m.recorderStop(mustStop: m.handle(.tick, now: 1)) == .no)
        m.handle(.recordingEnded(hadAudio: true), now: 2)
        #expect(m.recorderStop(mustStop: m.handle(.timeoutFromPhone, now: 3)) == .no)  // the recorder already stopped
    }
}

@Suite("Review r3: an unknown audio_format on talk_request is refused")
struct TalkRequestFormatTests {
    static func wire(_ format: String?) -> [String: Any] {
        var d = WCMessage.talkRequest(TalkChunk(id: "t", sessionId: "s", audioData: Data([1, 0]), chunkIndex: 0, totalChunks: -1,
                                                isFinal: false, timestamp: 1, context: WatchContext())).dictionary()
        d["audio_format"] = format
        return d
    }

    @Test func aFormatThisBuildDoesNotKnowIsNotATalkRequest() {
        for name in ["opus_32k", "pcm16_xk_mono", "aac", ""] {
            if case .talkRequest = WCMessage(dictionary: Self.wire(name)) { Issue.record("\(name) was taken as PCM") }
        }
    }

    /// Review r4: only the two rates the apps send are known. Any other pcm16_<N>k_mono was taken at its word, and a
    /// huge N overflowed `k * 1_000` and trapped inside WCMessage(dictionary:) on a message from outside.
    @Test func onlySixteenAndTwentyFourKilohertzAreKnown() {
        #expect(AudioFormat.sampleRate(ofFormatName: "pcm16_16k_mono") == 16_000)
        #expect(AudioFormat.sampleRate(ofFormatName: "pcm16_24k_mono") == 24_000)
        for name in ["pcm16_8k_mono", "pcm16_48k_mono", "pcm16_1k_mono", "pcm16_016k_mono", "pcm16_+16k_mono", "pcm16_-16k_mono",
                     "pcm16_9223372036854775k_mono", "pcm16_9223372036854775807k_mono", "PCM16_16K_MONO", "pcm16_16k_mono ", "pcm16_k_mono", "k_mono"] {
            #expect(AudioFormat.sampleRate(ofFormatName: name) == nil, "\(name)")
            if case .talkRequest = WCMessage(dictionary: Self.wire(name)) { Issue.record("\(name) was taken as a talk_request") }
        }
    }

    @Test func knownFormatsAndAMissingOneStillParse() {
        for (name, rate) in [("pcm16_16k_mono", 16_000), ("pcm16_24k_mono", 24_000), (nil, 24_000)] as [(String?, Int)] {
            guard case .talkRequest(let chunk) = WCMessage(dictionary: Self.wire(name)) else {
                Issue.record("\(name ?? "missing") did not parse")
                continue
            }
            #expect(chunk.sampleRate == rate)
        }
    }
}
