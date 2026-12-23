import Foundation
import Testing
@testable import AmikaCore

@Suite("Streamed talk: the iPhone's relay to the Watch, status bar and queue")
struct StreamRelayTests {
    private func pcm(_ bytes: Int, _ value: UInt8 = 1) -> String {
        Data(repeating: value, count: bytes).base64EncodedString()
    }

    private func run(_ events: [StreamEvent], into relay: inout StreamRelay) -> [TalkReplyChunk] {
        events.flatMap { relay.consume($0, now: 100) }
    }

    /// What today's Watch does with the messages (WatchViewModel.handle): text appended, audio through PlaybackBuffer.
    private func watch(_ chunks: [TalkReplyChunk]) -> (text: String, audio: Data, finished: Bool, finals: Int) {
        var text = "", audio = Data(), playback = PlaybackBuffer(), finals = 0
        for chunk in chunks {
            text += chunk.textChunk
            if let data = chunk.audioChunk {
                playback.add(index: chunk.audioChunkIndex, data: data, isFinal: chunk.audioIsFinal)
                for piece in playback.takePlayable() { audio.append(piece) }
            }
            if chunk.textIsFinal { finals += 1 }
        }
        return (text, audio, playback.isFinished, finals)
    }

    @Test("Crisis care rides on the last event and the relay keeps it; absent or unreadable costs nothing")
    func careOnTheLastEvent() throws {
        let care = #"{"kind":"crisis","categories":["self_harm"],"sources":["phrase"],"version":1,"notes":[]}"#
        func events(_ sse: String) -> [StreamEvent] {
            var parser = StreamEventParser()
            return parser.feed(Data(sse.utf8)) + parser.finish()
        }
        let expected = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["phrase"])

        var relay = StreamRelay(id: "t1", sessionId: "s")
        _ = run(events("event: text\ndata: {\"delta\":\"I'm here.\"}\n\nevent: done\ndata: {\"text\":\"I'm here.\",\"care\":\(care)}\n\n"), into: &relay)
        #expect(relay.care == expected && relay.text == "I'm here. " + BrainCrisisCare.flaggedHelp("").text)  // help is named (message E)

        var down = StreamRelay(id: "t2", sessionId: "s")
        _ = run(events("event: error\ndata: {\"error\":\"openamika_down\",\"fallback_text\":\"x\",\"care\":\(care)}\n\n"), into: &down)
        #expect(down.care == expected)  // her brain is down; his words were still screened

        var plain = StreamRelay(id: "t3", sessionId: "s")
        _ = run(events("event: done\ndata: {\"text\":\"Hi\"}\n\n"), into: &plain)
        #expect(plain.care == nil)

        var odd = StreamRelay(id: "t4", sessionId: "s")
        _ = run(events("event: done\ndata: {\"text\":\"Hi\",\"care\":\"nonsense\"}\n\n"), into: &odd)
        #expect(odd.care == nil && odd.text == "Hi")  // an unreadable care never costs him her reply

        let medical = try JSONDecoder().decode(StreamCare.self, from: Data(#"{"kind":"medical","notes":["medical"]}"#.utf8))
        #expect(medical == StreamCare(kind: "medical", notes: ["medical"]))
    }

    @Test("Stop with no word from the Bridge: the turn is closed here, also when nothing had gone out")
    func stoppedHere() {
        var relay = StreamRelay(id: "t1", sessionId: "s1")
        _ = relay.consume(.text("Hello "), now: 100)
        _ = relay.consume(.sentence(StreamSentence(index: 0, text: "Hello", audioBase64: pcm(20_000))), now: 100)
        let closing = relay.stoppedHere(now: 101)
        #expect(closing.count == 1)
        #expect(closing[0].textIsFinal && closing[0].audioIsFinal && closing[0].error == "interrupted")
        #expect(closing[0].audioChunk == nil)  // the held rest of her voice is dropped, not played
        #expect(relay.outcome == .interrupted(StreamDone(text: "Hello ", avatarState: "talking", error: "interrupted")))
        let again = relay.stoppedHere(now: 102)
        #expect(again.isEmpty)

        var early = StreamRelay(id: "t2", sessionId: "s1")
        let only = early.stoppedHere(now: 100)
        #expect(only.count == 1 && only[0].textIsFinal && only[0].error == "interrupted")
        #expect(early.hasSentAnything)  // so the caller does not answer the old way after a Stop
    }

    @Test("A chunk the Watch lost is sent again once, the last one still closing the reply; D-57 rides on every message")
    func resendsAndSpokenOnPhone() {
        var relay = StreamRelay(id: "t1", sessionId: "s1")
        relay.spokenOnPhone = true
        var sent = relay.consume(.text("Hello. "), now: 100)
        sent += relay.consume(.sentence(StreamSentence(index: 0, text: "Hello.", audioBase64: pcm(20_000))), now: 100)
        #expect(sent.compactMap(\.audioChunk).count == 2)  // the third piece is held back
        let held = relay.retransmit(index: 2)
        #expect(held == nil)                               // not sent yet: nothing to resend
        let first = relay.retransmit(index: 1)
        #expect(first?.audioChunkIndex == 1 && first?.audioChunk?.count == 9_600 && first?.textIsFinal == false)
        let twice = relay.retransmit(index: 1)
        #expect(twice == nil)
        sent += relay.consume(.done(StreamDone(text: "Hello. ")), now: 101)
        let last = relay.retransmit(index: 2)
        #expect(last?.audioIsFinal == true && last?.textIsFinal == true && last?.audioTotalChunks == 3)
        let never = relay.retransmit(index: 9)
        #expect(never == nil)
        #expect(sent.allSatisfy(\.spokenOnPhone) && first?.spokenOnPhone == true && last?.spokenOnPhone == true)

        var quiet = StreamRelay(id: "t2", sessionId: "s1")
        let plain = quiet.consume(.text("Hi"), now: 100)
        #expect(plain.allSatisfy { !$0.spokenOnPhone })
    }

    @Test("Her words go out at once, her voice sentence by sentence, and the last chunk closes text and audio")
    func streamsATurn() {
        var relay = StreamRelay(id: "t1", sessionId: "s1")
        var out = relay.consume(.status(StreamStatus(phase: "thinking")), now: 1)
        #expect(out.isEmpty && relay.phase == .thinking && !relay.hasSentAnything)
        out = relay.consume(.text("Hi! It is three."), now: 2)
        #expect(out.count == 1 && out[0].textChunk == "Hi! It is three." && !out[0].textIsFinal && out[0].audioChunk == nil)
        #expect(out[0].audioTotalChunks == -1 && out[0].id == "t1" && out[0].sessionId == "s1" && out[0].timestamp == 2)
        // 2.5 chunks of voice: two go now, the last is held for the next event.
        out = relay.consume(.sentence(StreamSentence(index: 0, text: "Hi!", avatarState: "happy", audioBase64: pcm(24_000))), now: 3)
        #expect(out.map(\.audioChunkIndex) == [0, 1] && out.allSatisfy { !$0.audioIsFinal && !$0.textIsFinal && $0.avatarState == "happy" })
        #expect(relay.phase == .speaking)
        out = relay.consume(.sentence(StreamSentence(index: 1, text: "It is three.", audioBase64: pcm(9_600, 2))), now: 4)
        #expect(out.map(\.audioChunkIndex) == [2] && out[0].audioChunk?.count == 4_800)
        out = relay.consume(.done(StreamDone(text: "Hi! It is three.", avatarState: "happy")), now: 5)
        #expect(out.count == 1 && out[0].audioChunkIndex == 3 && out[0].audioIsFinal && out[0].textIsFinal)
        #expect(out[0].audioTotalChunks == 4 && out[0].audioChunk == Data(repeating: 2, count: 9_600) && out[0].error == "")
        #expect(relay.outcome == .finished(StreamDone(text: "Hi! It is three.", avatarState: "happy")) && relay.phase == .idle)
        #expect(relay.spokenSeconds == 0.7)
        out = relay.consume(.text("late"), now: 6)
        #expect(out.isEmpty)
    }

    @Test("Today's Watch plays the relayed turn whole: all text, all audio in order, one end")
    func theWatchGetsEverything() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        let first = Data((0..<30_000).map { UInt8($0 % 251) }), second = Data((0..<12_345).map { UInt8($0 % 13) })
        let chunks = run([.transcript("what time is it"), .status(StreamStatus(phase: "thinking")), .text("One."),
                          .sentence(StreamSentence(index: 0, text: "One.", audioBase64: first.base64EncodedString())),
                          .text(" Two."),
                          .sentence(StreamSentence(index: 1, text: "Two.", audioBase64: second.base64EncodedString())),
                          .done(StreamDone(text: "One. Two.", transcript: "what time is it"))], into: &relay)
        let got = watch(chunks)
        #expect(got.text == "One. Two." && got.audio == first + second && got.finished && got.finals == 1)
        #expect(chunks.map(\.audioChunkIndex).filter { _ in true }.count == chunks.count)
        #expect(chunks.compactMap { $0.audioChunk == nil ? nil : $0.audioChunkIndex } == Array(0..<6))
        #expect(chunks.allSatisfy { ($0.audioChunk?.count ?? 0) <= wcMaxChunkBytes })
        #expect(relay.transcript == "what time is it" && relay.text == "One. Two.")
    }

    @Test("The Bridge's own stream fixtures relay cleanly")
    func fixturesRelay() throws {
        for name in ["talk_stream_live.sse", "talk_stream_mock.sse"] {
            var parser = StreamEventParser()
            let events = parser.feed(try fixture(name)) + parser.finish()
            var relay = StreamRelay(id: "t", sessionId: "s")
            let got = watch(run(events, into: &relay))
            guard case .finished(let done) = relay.outcome else {
                Issue.record("\(name): \(relay.outcome)")
                continue
            }
            #expect(got.text == done.text && got.finals == 1, "\(name)")
            #expect(got.finished || got.audio.isEmpty, "\(name)")
        }
        var parser = StreamEventParser()
        var relay = StreamRelay(id: "t", sessionId: "s")
        _ = run(parser.feed(try fixture("talk_stream_live.sse")), into: &relay)
        #expect(relay.approvals.map(\.id) == ["call-p9"] && relay.transcript == "What time is it?")
    }

    @Test("No voice from the Bridge: one closing message without audio, so the Watch reads the text itself")
    func noVoice() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        let chunks = run([.text("Hello."), .sentence(StreamSentence(index: 0, text: "Hello.")),
                          .done(StreamDone(text: "Hello.", error: "tts_failed"))], into: &relay)
        #expect(chunks.count == 2 && chunks[1].textIsFinal && chunks[1].audioIsFinal && chunks[1].audioChunk == nil)
        #expect(chunks[1].audioTotalChunks == 0 && chunks[1].error == "tts_failed" && watch(chunks).text == "Hello.")
    }

    @Test("A stream without text events shows the sentences; a whole reply only in done is shown too")
    func textFromSentencesOrDone() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        var chunks = run([.sentence(StreamSentence(index: 0, text: "One.", audioBase64: pcm(100))),
                          .sentence(StreamSentence(index: 1, text: "Two.")), .done(StreamDone(text: "One. Two."))], into: &relay)
        #expect(watch(chunks).text == "One. Two." && watch(chunks).finished)
        relay = StreamRelay(id: "t", sessionId: "s")
        chunks = run([.done(StreamDone(text: "Amika is thinking...", avatarState: "thinking", fallback: true, error: "openamika_timeout"))],
                     into: &relay)
        #expect(chunks.map(\.textChunk) == ["Amika is thinking...", ""] && chunks[1].fallback && chunks[1].avatarState == "thinking")
        relay = StreamRelay(id: "t", sessionId: "s")
        chunks = run([.text("Hi!"), .done(StreamDone(text: "Hi! More."))], into: &relay)
        #expect(watch(chunks).text == "Hi! More.")
    }

    @Test("Stopped: the held voice is dropped and the turn is closed as interrupted")
    func interrupted() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        let chunks = run([.text("The quick brown fox jumps."), .sentence(StreamSentence(index: 0, text: "The quick brown fox jumps.",
                                                                                      audioBase64: pcm(20_000))),
                          .done(StreamDone(text: "The quick brown", error: "interrupted"))], into: &relay)
        let last = chunks[chunks.count - 1]
        #expect(last.textIsFinal && last.audioIsFinal && last.audioChunk == nil && last.error == "interrupted")
        #expect(relay.outcome == .interrupted(StreamDone(text: "The quick brown", error: "interrupted")))
        #expect(chunks.compactMap(\.audioChunk).count == 2)
    }

    @Test("The Bridge has nothing of hers: no message goes out, the caller answers the old way")
    func nothingSent() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        let failure = StreamFailure(error: "openamika_down", fallbackText: "Amika is sleeping")
        let sent = run([.status(StreamStatus(phase: "thinking")), .error(failure)], into: &relay)
        #expect(sent.isEmpty)
        #expect(relay.outcome == .nothingSent(failure) && !relay.hasSentAnything)
        relay = StreamRelay(id: "t", sessionId: "s")
        _ = relay.consume(.status(StreamStatus(phase: "thinking")), now: 1)
        let afterBreak = relay.streamBroke(now: 2)
        #expect(afterBreak.isEmpty && relay.isRunning)
    }

    @Test("The stream breaks after part of her reply: the Watch gets an end and keeps what it has")
    func brokeOff() {
        for viaError in [true, false] {
            var relay = StreamRelay(id: "t", sessionId: "s")
            var chunks = run([.text("One. Two."), .sentence(StreamSentence(index: 0, text: "One.", audioBase64: pcm(12_000)))], into: &relay)
            chunks += viaError ? relay.consume(.error(StreamFailure(error: "openamika_down", fallbackText: "x")), now: 9)
                               : relay.streamBroke(now: 9)
            let got = watch(chunks)
            #expect(got.text == "One. Two." && got.finished && got.finals == 1 && got.audio.count == 12_000)
            #expect(chunks.last?.error == "stream_broke" && relay.outcome == .brokeOff)
            let again = relay.streamBroke(now: 10)
            #expect(again.isEmpty)
        }
    }

    @Test("Lite replies keep their mode on every message")
    func modeIsCarried() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.mode = .lite
        let chunks = run([.text("Hi."), .done(StreamDone(text: "Hi."))], into: &relay)
        #expect(chunks.count == 2 && chunks.allSatisfy { $0.mode == .lite })
    }

    @Test("A Watch says it can play a streamed reply with the optional streams key")
    func streamsKey() throws {
        var chunk = TalkChunk(id: "a", sessionId: "s", audioData: Data([1, 2]), chunkIndex: 0, totalChunks: 1, isFinal: true,
                              timestamp: 5, context: WatchContext())
        #expect(WCMessage.talkRequest(chunk).dictionary()["streams"] == nil)
        #expect(WCMessage(dictionary: WCMessage.talkRequest(chunk).dictionary()) == .talkRequest(chunk))
        chunk.streams = true
        #expect(WCMessage.talkRequest(chunk).dictionary()["streams"] as? Bool == true)
        #expect(WCMessage(dictionary: WCMessage.talkRequest(chunk).dictionary()) == .talkRequest(chunk))
        var typed = TextRequest(id: "b", sessionId: "s", text: "hi", timestamp: 5, context: WatchContext())
        #expect(WCMessage(dictionary: WCMessage.textRequest(typed).dictionary()) == .textRequest(typed))
        typed.streams = true
        #expect(WCMessage(dictionary: WCMessage.textRequest(typed).dictionary()) == .textRequest(typed))
    }

    @Test("Status bar: thinking, tool, speaking, N queued")
    func statusBar() {
        #expect(!ChatStatus().isVisible && ChatStatus().label == "")
        #expect(ChatStatus(phase: .thinking).label == "Amika is thinking...")
        #expect(ChatStatus(phase: .speaking, queued: 2).label == "Amika is speaking · 2 queued")
        #expect(ChatStatus(phase: .tool("Reading reviews")).label == "Reading reviews")
        #expect(ChatStatus(phase: .tool("  ")).label == "Amika is working on it...")
        #expect(ChatStatus(phase: .tool(String(repeating: "a", count: 200))).phaseLabel.count == ChatStatus.toolLineMax)
        #expect(ChatStatus(phase: .idle, queued: 1).isVisible && ChatStatus(phase: .idle, queued: 1).label == "1 queued")
        #expect(ChatStatus(phase: .thinking, queued: 1).accessibilityLabel == "Amika is thinking, 1 message waiting")
        #expect(ChatStatus(phase: .speaking, queued: 3).accessibilityLabel == "Amika is speaking, 3 messages waiting")
        #expect(ChatPhase(StreamStatus(phase: "tool", detail: "Searching Gmail")) == .tool("Searching Gmail"))
        #expect(ChatPhase(StreamStatus(phase: "speaking")) == .speaking && ChatPhase(StreamStatus(phase: "dreaming")) == .thinking)
        #expect(ChatStatus(phase: .thinking).isBusy && !ChatStatus(queued: 2).isBusy)
    }

    @Test("Typed messages wait in order; Send Now moves one to the front; Cancel removes it")
    func queue() {
        var queue = ChatQueue()
        let empty = queue.add("   \n", id: "0")
        #expect(!empty && queue.count == 0)
        let added = [queue.add("  first ", id: "1"), queue.add("second", id: "2"), queue.add("third", id: "3")]
        #expect(added == [true, true, true] && queue.items.map(\.text) == ["first", "second", "third"])
        let moved = queue.moveToFront("3"), unknown = queue.moveToFront("nope")
        #expect(moved && !unknown && queue.items.map(\.id) == ["3", "1", "2"])
        queue.cancel("1")
        let taken = [queue.next(), queue.next(), queue.next()]
        #expect(taken == [QueuedMessage(id: "3", text: "third"), QueuedMessage(id: "2", text: "second"), nil])
        for i in 0..<ChatQueue.limit { queue.add("m\(i)", id: "\(i)") }
        let tooMany = queue.add("one too many", id: "x")
        #expect(queue.isFull && !tooMany && queue.count == ChatQueue.limit)
        queue.removeAll()
        #expect(queue.count == 0)
        #expect(ChatQueue.clean(String(repeating: "a", count: 5_000))?.count == ChatQueue.textMax)
    }

    @Test("A call during Talk: banner with Resume; her voice resumes, a recording does not")
    func interruptions() {
        var state = TalkInterruption()
        let nothing = state.began(speaking: false, recording: false)
        #expect(!nothing && state.message == nil)
        let cut = state.began(speaking: true, recording: false)
        #expect(cut && state.message == "Call interrupted Amika")
        state.began(speaking: false, recording: true)
        #expect(state.interrupted == .speaking)  // the first one stands
        let first = state.resume(), second = state.resume()
        #expect(first == .speaking && second == .nothing && !state.isInterrupted)
        state.began(speaking: true, recording: true)
        let third = state.resume()
        #expect(third == .recording)
        state.began(speaking: true, recording: false)
        state.dismiss()
        #expect(!state.isInterrupted)
    }
}

/// Crisis audit 2026-12-20 hole 13: a streamed turn's care hold is set when its care event arrives, not at its end,
/// so her body does not gesture from her words in between.
@Suite("Stream care holds from its event")
struct StreamCareHoldTests {
    @Test func aCrisisCareEventAsksForTheHoldOnceAndAMedicalNoteDoesNot() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        let none = relay.takeCareHold(); #expect(!none)
        _ = relay.consume(.care(StreamCare(kind: "medical", notes: ["made-up note"])), now: 1)
        let medical = relay.takeCareHold(); #expect(!medical)
        _ = relay.consume(.care(StreamCare(kind: "crisis", categories: ["self_harm"])), now: 2)
        let crisis = relay.takeCareHold(); #expect(crisis)
        let again = relay.takeCareHold(); #expect(!again)
        _ = relay.consume(.care(StreamCare(kind: "crisis")), now: 3)
        let second = relay.takeCareHold(); #expect(!second, "one hold a turn")
    }
}
