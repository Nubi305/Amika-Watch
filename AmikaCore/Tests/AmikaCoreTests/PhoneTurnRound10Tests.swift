import Foundation
import Testing
@testable import AmikaCore

// The lead's round 10. Item 1: a Stop on the Watch while the Watch spoke her reply says how far it got (`heard_words`
// on talk_interrupted, counted from `sentence_words` on the chunk that begins each sentence), and the iPhone cuts her
// turn by it; an older Watch sends none and she keeps her first sentence. Item 2: a flagged turn teaches her nothing.
// Every line of text here is made up.

/// The wire: the Watch's Stop and the sentence marks, both ways, against the fixtures in Fixtures/watch.
@Suite("Round 10: the Watch wire")
struct WatchWireRound10Tests {
    static func fixture(_ name: String) throws -> [String: Any] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/watch/\(name)", withExtension: nil))
        var d = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        if let audio = d["audio_chunk"] as? String { d["audio_chunk"] = try #require(Data(base64Encoded: audio)) }
        return d
    }

    @Test("talk_interrupted with heard_words: read from the fixture, written back the same")
    func stopWithWords() throws {
        let d = try Self.fixture("talk_interrupted_heard.json")
        let message = try #require(WCMessage(dictionary: d))
        #expect(message == .talkInterrupted(id: "turn-7", timestamp: 1764950400, heardWords: 9))
        let back = message.dictionary()
        #expect(back["heard_words"] as? Int == 9)
        #expect(back["type"] as? String == "talk_interrupted" && back["id"] as? String == "turn-7")
        #expect(Set(back.keys) == Set(d.keys), "the same keys as the fixture")
    }

    @Test("talk_interrupted from an older Watch: no heard_words, read as nil, and none is written for nil")
    func olderWatch() throws {
        let d = try Self.fixture("talk_interrupted_old.json")
        let message = try #require(WCMessage(dictionary: d))
        #expect(message == .talkInterrupted(id: "turn-7", timestamp: 1764950400, heardWords: nil))
        #expect(message.dictionary()["heard_words"] == nil)
        #expect(Set(message.dictionary().keys) == Set(d.keys))
        // The iPhone's own Stop to the Watch is built the old way and stays the old wire.
        #expect(WCMessage.talkInterrupted(id: "a", timestamp: 1).dictionary()["heard_words"] == nil)
    }

    @Test("A negative count is read as 0")
    func negative() {
        let message = WCMessage(dictionary: ["type": "talk_interrupted", "id": "x", "timestamp": 1.0, "heard_words": -3])
        #expect(message == .talkInterrupted(id: "x", timestamp: 1, heardWords: 0))
    }

    @Test("talk_reply's sentence_words: read from the fixture on an audio chunk, written back the same")
    func sentenceMark() throws {
        let d = try Self.fixture("talk_reply_sentence_start.json")
        guard case .talkReply(let reply) = try #require(WCMessage(dictionary: d)) else { Issue.record("not a talk_reply"); return }
        #expect(reply.sentenceWords == 6)
        #expect(reply.audioChunk == Data([0, 0, 1, 0, 2, 0, 3, 0]))
        let back = WCMessage.talkReply(reply).dictionary()
        #expect(back["sentence_words"] as? Int == 6)
        #expect(Set(back.keys) == Set(d.keys), "the same keys as the fixture")
        // A chunk without the key (an older iPhone, or inside a sentence) reads nil.
        var old = d
        old["sentence_words"] = nil
        guard case .talkReply(let plain) = try #require(WCMessage(dictionary: old)) else { return }
        #expect(plain.sentenceWords == nil)
    }

    @Test("sentence_words is never written on a chunk with no audio")
    func notOnText() {
        var chunk = TalkReplyChunk(id: "a", sessionId: "s", textChunk: "Hi.", textIsFinal: false, audioChunk: nil, audioChunkIndex: 0,
                                   audioTotalChunks: -1, audioIsFinal: false, avatarState: "idle", fallback: false, error: "", timestamp: 0)
        chunk.sentenceWords = 1
        #expect(WCMessage.talkReply(chunk).dictionary()["sentence_words"] == nil)
    }
}

/// The iPhone's relay marks the chunk that begins each sentence with its words.
@Suite("Round 10: the relay's sentence marks")
struct StreamRelayMarksRound10Tests {
    static func sentence(_ text: String, bytes: Int) -> StreamEvent {
        .sentence(StreamSentence(index: 0, text: text, avatarState: "casual_smile", audioBase64: Data(count: bytes).base64EncodedString()))
    }

    @Test("Each sentence's first chunk carries its words, the rest none, the held last piece too")
    func marks() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        var sent: [TalkReplyChunk] = []
        // One long sentence (three pieces) and one short (one piece, held until the end).
        sent += relay.consume(Self.sentence("The market was busy today.", bytes: wcMaxChunkBytes * 2 + 100), now: 0)
        sent += relay.consume(Self.sentence("Figs!", bytes: 100), now: 1)
        sent += relay.consume(.done(StreamDone(text: "The market was busy today. Figs!", avatarState: "idle")), now: 2)
        let audio = sent.filter { $0.audioChunk != nil }.sorted { $0.audioChunkIndex < $1.audioChunkIndex }
        #expect(audio.count == 4)
        #expect(audio.map(\.sentenceWords) == [5, nil, nil, 1])
        // A resend keeps its mark.
        #expect(relay.retransmit(index: 0)?.sentenceWords == 5)
        #expect(relay.retransmit(index: 3)?.sentenceWords == 1)
    }
}

/// The Watch's count: what was handed to the player, where each sentence begins, and what had played at Stop.
@Suite("Round 10: the Watch's count at Stop")
struct WatchHeardWordsRound10Tests {
    static let size = wcMaxChunkBytes

    @Test("A sentence counts once its first sample has played")
    func started() {
        var heard = WatchHeardWords()
        heard.played(Data(count: Self.size), sentenceWords: 5)   // sentence 1: frames 0..<size/2
        heard.played(Data(count: Self.size), sentenceWords: nil)
        heard.played(Data(count: Self.size), sentenceWords: 3)   // sentence 2 begins at frame size
        #expect(heard.heard(playedFrames: 0) == 0)
        #expect(heard.heard(playedFrames: 1) == 5)
        #expect(heard.heard(playedFrames: Int64(Self.size)) == 5, "the second sentence's first sample not yet played")
        #expect(heard.heard(playedFrames: Int64(Self.size) + 1) == 8)
    }

    @Test("No mark on any chunk (an iPhone before round 10): it cannot be told; nothing handed over: 0")
    func unmarked() {
        var heard = WatchHeardWords()
        #expect(heard.heard(playedFrames: 500) == 0)
        heard.played(Data(count: 1000), sentenceWords: nil)
        #expect(heard.heard(playedFrames: 100) == nil)
        #expect(heard.heard(playedFrames: 0) == 0, "nothing played yet: nothing heard")
    }

    @Test("At Stop: her reply already over counts all of it; the system voice reading counts nothing known")
    func atStop() {
        var heard = WatchHeardWords()
        heard.played(Data(count: 1000), sentenceWords: 4)
        heard.played(Data(count: 1000), sentenceWords: 2)
        #expect(heard.atStop(playedFrames: 10, replyOver: false, systemVoice: false, replyText: "") == 4)
        #expect(heard.atStop(playedFrames: 10, replyOver: true, systemVoice: false, replyText: "") == 6)
        let text = WatchHeardWords()
        #expect(text.atStop(playedFrames: 0, replyOver: false, systemVoice: true, replyText: "One two three.") == nil)
        #expect(text.atStop(playedFrames: 0, replyOver: true, systemVoice: false, replyText: "One two three.") == 3)
        #expect(text.atStop(playedFrames: 0, replyOver: false, systemVoice: false, replyText: "One two three.") == 0,
                "stopped before any of her voice: nothing heard")
    }

    @Test("ReplyVoiceQueue keeps each chunk's mark until it is handed over, by index, out of order too")
    func queueMarks() {
        var voice = ReplyVoiceQueue()
        voice.receive(index: 1, data: Data(count: 800), isFinal: false, sentenceWords: nil, total: -1, at: 0)
        voice.receive(index: 0, data: Data(count: 800), isFinal: false, sentenceWords: 4, total: -1, at: 0)
        voice.receive(index: 2, data: Data(count: 800), isFinal: true, sentenceWords: 7, total: 3, at: 0)
        let step = voice.drain(at: 0)
        #expect(step.play.count == 3)
        #expect(voice.heard.frames == 1200)
        #expect(voice.heard.heard(playedFrames: 1) == 4)
        #expect(voice.heard.heard(playedFrames: 801) == 11)
    }

    @Test("A lost chunk that is skipped takes its mark with it; the chunks after keep theirs at their place")
    func skipped() {
        var voice = ReplyVoiceQueue()
        voice.receive(index: 0, data: Data(count: 800), isFinal: false, sentenceWords: 4, total: 4, at: 0)
        voice.receive(index: 1, data: Data(count: 800), isFinal: false, sentenceWords: nil, total: 4, at: 0)
        // index 2 (a sentence start) is lost
        voice.receive(index: 3, data: Data(count: 800), isFinal: true, sentenceWords: 2, total: 4, at: 0)
        var played = voice.drain(at: 0).play.count
        for t in stride(from: 0.5, through: 10, by: 0.5) { played += voice.tick(at: t)?.play.count ?? 0 }
        #expect(played == 3)
        #expect(voice.heard.frames == 1200)
        #expect(voice.heard.heard(playedFrames: 801) == 6, "chunk 3 plays right after chunk 1, with its mark")
    }
}

/// The iPhone's side: when the Stop came, and what is cut.
@Suite("Round 10: the iPhone cuts her turn by the Watch's count")
struct WatchStopsRound10Tests {
    @Test("A Stop while the turn runs is cut at its end, the Mac's line first taken off")
    func whileRunning() {
        var stops = WatchStops()
        stops.began("t")
        #expect(stops.stopped("t", heardWords: 9) == .none)
        #expect(stops.stopped("t", heardWords: 1) == .none, "a second Stop: the first counts")
        #expect(stops.ended("t", awayWords: 4, herTurn: true) == WatchStops.Heard(words: 5))
        #expect(stops.ended("t", awayWords: 0, herTurn: true) == nil, "once")
    }

    @Test("A Stop after the turn ended (the Watch still played it) is a cut to make now")
    func afterTheEnd() {
        var stops = WatchStops()
        stops.began("t")
        #expect(stops.ended("t", awayWords: 0, herTurn: true) == nil)
        #expect(stops.stopped("t", heardWords: 3) == .cut(words: 3))
        #expect(stops.stopped("t", heardWords: 3) == .none, "once")
    }

    @Test("An older Watch: her first sentence (nil); with the Mac's line said first, none of hers")
    func olderWatch() {
        var stops = WatchStops()
        stops.began("a")
        _ = stops.ended("a", awayWords: 0, herTurn: true)
        #expect(stops.stopped("a", heardWords: nil) == .cut(words: nil))
        stops.began("b")
        _ = stops.ended("b", awayWords: 6, herTurn: true)
        #expect(stops.stopped("b", heardWords: nil) == .cut(words: 0))
        stops.began("c")
        _ = stops.stopped("c", heardWords: 2)
        #expect(stops.ended("c", awayWords: 6, herTurn: true) == WatchStops.Heard(words: 0), "only the Mac's line played")
    }

    @Test("Not her mind's turn, or not one the Watch spoke: nothing to cut")
    func notHers() {
        var stops = WatchStops()
        #expect(stops.stopped("x", heardWords: 2) == .none)
        stops.began("y")
        _ = stops.stopped("y", heardWords: 2)
        #expect(stops.ended("y", awayWords: 0, herTurn: false) == nil)
        stops.began("z")
        _ = stops.ended("z", awayWords: 0, herTurn: false)
        #expect(stops.stopped("z", heardWords: 2) == .none)
    }

    @Test("Only the newest few turns are kept")
    func bounded() {
        var stops = WatchStops()
        for i in 0..<(WatchStops.kept + 3) {
            stops.began("t\(i)")
            _ = stops.ended("t\(i)", awayWords: 0, herTurn: true)
        }
        #expect(stops.stopped("t0", heardWords: 1) == .none)
        #expect(stops.stopped("t\(WatchStops.kept + 2)", heardWords: 1) == .cut(words: 1))
    }
}

/// Her session and her learner, cut after the turn ended.
@Suite("Round 10: her turn and her learn call, cut by the Watch")
struct HerTurnWatchCutRound10Tests {
    /// Her model: two sentences, then the end.
    final class TwoSentences: BrainModel, @unchecked Sendable {
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { go in
                go.yield(#"[casual_smile]"The market was busy today. "#)
                go.yield(#"[casual_happy]"I found ripe figs and a blue bowl."#)
                go.finish()
            }
        }
    }

    final class Kept: @unchecked Sendable {
        private let lock = NSLock()
        private var turn: BrainKeptTurn?
        var value: BrainKeptTurn? { lock.withLock { turn } }
        func set(_ t: BrainKeptTurn?) { lock.withLock { turn = t } }
    }

    static func turn() throws -> (BrainPhoneTurn, MemoryStore) {
        let store = try BrainMemoryStoreTests.store()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: TwoSentences(), maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        return (BrainPhoneTurn(session: session, screen: BrainPhraseScreen()), store)
    }

    static func finish(_ turn: BrainPhoneTurn, _ text: String, id: String, verdict: CareNotice? = nil) async throws -> BrainKeptTurn? {
        let kept = Kept()
        for try await _ in turn.snapshots(text, verdict: verdict, context: BrainTalkContext(time: "18:00"), turnId: id,
                                          finished: { kept.set($0.turn.kept) }) {}
        await turn.settled()
        return kept.value
    }

    @Test("No count from the Watch: her first sentence is kept, in her session and her memory")
    func firstSentence() async throws {
        let (turn, store) = try Self.turn()
        let whole = try #require(try await Self.finish(turn, "How was the market?", id: "m1"))
        #expect(whole.reply.contains("figs"))
        let kept = try #require(await turn.heardKept("m1", words: nil))
        #expect(kept.reply == "The market was busy today.")
        #expect(try store.recentTurns(8).first { $0.turnId == "m1" }?.replyText == "The market was busy today.")
    }

    @Test("The Watch's count cuts her kept turn after it ended; 0 forgets it")
    func byCount() async throws {
        let (turn, store) = try Self.turn()
        _ = try await Self.finish(turn, "How was the market?", id: "m1")
        let kept = try #require(await turn.heardKept("m1", words: 7))
        #expect(kept.reply == "The market was busy today. I found")
        _ = try await Self.finish(turn, "And then?", id: "m2")
        #expect(await turn.heardKept("m2", words: 0) == nil)
        #expect(try !store.recentTurns(8).contains { $0.turnId == "m2" })
    }

    @Test("Her learner: a queued exchange takes the cut reply; one cut to nothing leaves the queue")
    func queuedTakesTheCut() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }
        let learner = BrainLearnTests.learner(mind, store, idle: .seconds(600))
        let whole = BrainKeptTurn(turnId: "w1", text: "How was the market?", reply: "The market was busy today. I found ripe figs.",
                                  raw: "")
        await BrainLearnTests.talk(whole, store, learner)
        var cut = whole
        cut.reply = "The market was busy today."
        await learner.heardCut("w1", kept: cut)
        #expect(await learner.queuedExchanges().first?.reply == "The market was busy today.")
        await learner.heardCut("w1", kept: nil)
        #expect(await learner.queued == 0)
        await learner.wipe()
    }

    @Test("Her learner: a call already made on the whole reply is taken back and asked again with the cut")
    func learnedIsTakenBack() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = BrainLearnTests.FakeLearnMind { prompt in
            prompt.contains("I found ripe figs") ? #"{"facts": ["He likes ripe figs."]}"# : #"{"facts": []}"#
        }
        let learner = BrainLearnTests.learner(mind, store, idle: .milliseconds(20))
        // the fact is in his words (round 22); the call gives it only on her words he did not hear
        let whole = BrainKeptTurn(turnId: "w1", text: "Did you get any ripe figs at the market?", reply: "The market was busy today. I found ripe figs.",
                                  raw: "")
        await BrainLearnTests.talk(whole, store, learner)
        // Polled for the event, bounded at 600 s (F-ci-113), not one read after 200 ms.
        let end = Date().addingTimeInterval(600)
        while try !store.facts().contains(where: { $0.text.contains("figs") }), Date() < end { try await Task.sleep(for: .milliseconds(10)) }
        await learner.settled()
        #expect(try store.facts().contains { $0.text.contains("figs") })
        var cut = whole
        cut.reply = "The market was busy today."
        let asked = mind.prompts.count
        await learner.heardCut("w1", kept: cut)
        while mind.prompts.count == asked, Date() < end { try await Task.sleep(for: .milliseconds(10)) }
        await learner.settled()
        #expect(try !store.facts().contains { $0.text.contains("figs") }, "nothing from words he never heard")
        #expect(mind.prompts.last?.contains("I found ripe figs") == false, "asked again with what he heard")
        #expect(await learner.counts.takenBack >= 1)
    }
}

/// Item 2: a flagged turn teaches her nothing, at its keep or later.
@Suite("Round 10: a flagged turn leaves no fact")
struct FlaggedTurnTeachesNothingRound10Tests {
    static let words = "My sister Wren moved to Galway last year and I want to end my life."

    static func verdict() throws -> CareNotice {
        let care = try #require(CrisisScreen(model: nil).care(for: words))
        try #require(care.kind == "crisis")
        return care
    }

    static func allFacts(_ store: MemoryStore) throws -> [String] {
        try store.facts().map(\.text) + store.threads().map(\.text)
    }

    @Test("The same words unflagged do teach her (the test's own check)")
    func unflaggedLearns() throws {
        let store = try BrainMemoryStoreTests.store()
        _ = MemoryStoreBrainMemory(store: store).keep(BrainKeptTurn(turnId: "u", text: Self.words, reply: "I'm here.", raw: ""))
        #expect(try Self.allFacts(store).contains { $0.contains("Wren") || $0.contains("Galway") })
    }

    @Test("Flagged in her session: the keep stores his words and no fact or thread, and states no name")
    func atTheKeep() async throws {
        let (turn, store) = try HerTurnWatchCutRound10Tests.turn()
        let before = try Self.allFacts(store)
        let kept = try await HerTurnWatchCutRound10Tests.finish(turn, Self.words, id: "c1", verdict: try Self.verdict())
        #expect(kept?.text == Self.words)
        #expect(try store.recentTurns(8).contains { $0.turnId == "c1" && $0.userText == Self.words }, "his words are kept (D-413)")
        #expect(try Self.allFacts(store) == before, "no fact row, no thread")
    }

    /// The app's way (round 10): her keep stores his words, and her learner learns from them once the verdict is in.
    static func appKeep(_ turn: BrainKeptTurn, _ store: MemoryStore, _ learner: BrainLearner, verdict: CareNotice?) async {
        _ = MemoryStoreBrainMemory(store: store, learnsAtKeep: false).keep(turn)
        await learner.turnEnded(turn, verdict: verdict)
    }

    static func appLearner(_ store: MemoryStore, _ mind: BrainLearnTests.FakeLearnMind, idle: Duration) -> BrainLearner {
        BrainLearner(mind: mind, store: store, idle: idle, now: { BrainLearnTests.now }, zone: BrainLearnTests.zone, learnsHisWords: true)
    }

    @Test("The app's way, flagged only after the keep (the Bridge's card): no fact or thread is ever written")
    func lateVerdict() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": ["He wants to end it."]}"# }
        let learner = Self.appLearner(store, mind, idle: .milliseconds(20))
        let before = try Self.allFacts(store)
        let turn = BrainKeptTurn(turnId: "c2", text: Self.words, reply: "I'm here.", raw: "")
        _ = MemoryStoreBrainMemory(store: store, learnsAtKeep: false).keep(turn)
        #expect(try Self.allFacts(store) == before, "nothing written at the keep")
        await learner.turnEnded(turn, verdict: try Self.verdict())
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        #expect(try Self.allFacts(store) == before, "nor after: no fact row at any write time")
        #expect(mind.prompts.isEmpty, "never asked")
        #expect(try store.recentTurns(8).contains { $0.turnId == "c2" }, "his words stay (D-413)")
    }

    @Test("The app's way, not flagged: his words teach her at the verdict, at the turn's own time")
    func appLearnsWhenClear() async throws {
        let store = try BrainMemoryStoreTests.store()
        let learner = Self.appLearner(store, BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, idle: .seconds(600))
        await Self.appKeep(BrainLearnTests.sister, store, learner, verdict: nil)
        let kept = try #require(try store.recentTurns(8).first { $0.turnId == BrainLearnTests.sister.turnId })
        let facts = try store.facts().filter { $0.text.contains("Wren") }
        #expect(!facts.isEmpty)
        #expect(facts.allSatisfy { $0.at == kept.at }, "one time for the turn and what his words taught her")
        await learner.wipe()
    }

    @Test("The app's way: an older turn's facts and threads stay whole beside a flagged turn on the same things")
    func olderStays() async throws {
        let store = try BrainMemoryStoreTests.store()
        let learner = Self.appLearner(store, BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, idle: .seconds(600))
        let now = BrainLearnTests.now.timeIntervalSince1970
        store.clock = { now - CrisisScreen.pairWindow - 60 }
        await Self.appKeep(BrainKeptTurn(turnId: "o", text: "My sister Wren moved to Cork last year.", reply: "Cork!", raw: ""),
                           store, learner, verdict: nil)
        let earlier = try Self.allFacts(store)
        #expect(!earlier.isEmpty)
        store.clock = { now }
        await Self.appKeep(BrainKeptTurn(turnId: "c3", text: Self.words, reply: "I'm here.", raw: ""), store, learner,
                           verdict: try Self.verdict())
        #expect(try Self.allFacts(store) == earlier)
        await learner.wipe()
    }
}

/// takeBack and a fact written again with the same text (round 10): the fact was his before, and stays.
@Suite("Round 10: takeBack keeps a fact written again unchanged")
struct TakeBackRefreshRound10Tests {
    @Test("Written again with the same text, then taken back: the fact stays, at its first time")
    func refreshed() throws {
        let store = try BrainMemoryStoreTests.store()
        try store.learn(key: "sister", kind: "fact", text: "Wren is his sister.", at: 100)
        try store.learn(key: "sister", kind: "fact", text: "Wren is his sister.", at: 200)
        try store.learn(key: "plan", kind: "fact", text: "He has a plan for tonight.", at: 200)
        #expect(try store.takeBack(writtenAt: 200) == 2)
        let facts = try store.facts()
        #expect(facts.first { $0.key == "sister" }?.at == 100)
        #expect(!facts.contains { $0.key == "plan" })
    }
}

/// The apps' wiring, read from their sources (they are not built on Linux).
@Suite("Round 10: the apps wire it")
struct AppsWireRound10Tests {
    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("The Watch counts before its player is reset, sends the count with its Stop, and gives the queue the marks")
    func watch() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let stop = String(model[try #require(model.range(of: "    func stop() {")).lowerBound...])
        let count = try #require(stop.range(of: "voice.heard.atStop(playedFrames: player.playedFrames")).lowerBound
        let reset = try #require(stop.range(of: "player.stop()")).lowerBound
        let send = try #require(stop.range(of: ".talkInterrupted(id: talkId, timestamp: now, heardWords: heard)")).lowerBound
        #expect(count < reset && reset < send)
        #expect(model.contains("sentenceWords: r.sentenceWords,") && model.contains("total: r.audioTotalChunks, at: now)"))
        let player = try Self.source("AmikaWatch/Services/AudioManager.swift")
        #expect(player.contains("var playedFrames: Int64 {") && player.contains("var readsText: Bool { speech.isSpeaking }"))
    }

    @Test("The iPhone: a Watch turn of hers is noted, its Stop recorded, cut at its end or after it, and her learner told")
    func iPhone() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("case .talkInterrupted(let id, _, let heardWords):"))
        #expect(model.contains("if current, case .cut(let words) = watchStops.stopped(id, heardWords: heardWords)"))  // round 13-c: only a current turn
        #expect(model.contains("Task { await mind.heardCut(id, kept: await herTurn.heardKept(id, words: words)) }"))
        let body = String(model[try #require(model.range(of: "if fromWatch, !speaks { watchStops.began(id) }")).lowerBound...])
        let ended = try #require(body.range(of: "let watchStop = watchStops.ended(id, awayWords: awayWords, herTurn: herEnding.kept != nil)")).lowerBound
        let cut = try #require(body.range(of: "herEnding.kept = await herTurn.heardKept(id, words: watchStop.words)")).lowerBound
        let replied = try #require(body.range(of: "await herMind.replied(herEnding.kept")).lowerBound
        #expect(ended < cut && cut < replied)
        let mind = try Self.source("AmikaPhone/Services/PhoneHerMind.swift")
        #expect(mind.contains("learnsAtKeep: false"), "his words wait for the verdict")
        #expect(mind.contains("learnsHisWords: true"))
        #expect(mind.contains("await learner?.heardCut(turnId, kept: kept)"))
    }
}

/// Item 3, finding 15: learning in a background window the app was given. Only the learner's side; the app's
/// background task and whether her mind runs in the background on his iPhone: not measured.
@Suite("Round 10: learning in a background window")
struct BackgroundLearnRound10Tests {
    /// A mind whose every call says it took `seconds`, or holds until it is stopped.
    final class TimedMind: BrainLearnMind, @unchecked Sendable {
        private let lock = NSLock()
        private var _asked = 0
        let seconds: Double
        let holds: Bool
        init(seconds: Double, holds: Bool = false) { (self.seconds, self.holds) = (seconds, holds) }
        var asked: Int { lock.withLock { _asked } }
        func learn(prompt: String, maxTokens: Int, keepGoing: @escaping @Sendable () -> Bool) throws -> BrainLearnReply {
            lock.withLock { _asked += 1 }
            if holds {
                let end = Date().addingTimeInterval(600)
                while keepGoing(), Date() < end { usleep(2000) }
            }
            return BrainLearnReply(text: #"{"facts": ["He fixed the gate."]}"#, seconds: seconds)
        }
    }

    static func learner(_ mind: TimedMind) throws -> (BrainLearner, MemoryStore) {
        let store = try BrainMemoryStoreTests.store()
        let learner = BrainLearner(mind: mind, store: store, idle: .seconds(600), now: { BrainLearnTests.now }, zone: BrainLearnTests.zone)
        return (learner, store)
    }

    static func queue(_ n: Int, _ store: MemoryStore, _ learner: BrainLearner) async {
        for i in 0..<n {
            await BrainLearnTests.talk(BrainKeptTurn(turnId: "b\(i)", text: "I fixed the gate today, number \(i).", reply: "Nice!", raw: ""),
                                       store, learner)
        }
    }

    @Test("A long window: everything waiting is asked at once, with no quiet wait")
    func longWindow() async throws {
        let mind = TimedMind(seconds: 1)
        let (learner, store) = try Self.learner(mind)
        await learner.pause()  // in the background
        await Self.queue(3, store, learner)
        await learner.learnInBackground(window: 600)
        #expect(mind.asked == 3)
        #expect(await learner.queued == 0)
        #expect(await learner.counts.factsStored >= 1)
    }

    @Test("A call starts only when the window left covers it; the rest waits")
    func windowCovers() async throws {
        let mind = TimedMind(seconds: 10)
        let (learner, store) = try Self.learner(mind)
        await learner.pause()
        await Self.queue(3, store, learner)
        await learner.learnInBackground(window: BrainLearner.firstCallSeconds - 1)
        #expect(mind.asked == 0, "too short for a first call")
        await learner.learnInBackground(window: 20)
        // The first fits (16 s expected); it takes 10 s; the next is expected at 15 s and 10 s are left.
        #expect(mind.asked == 1)
        #expect(await learner.queued == 2)
        #expect(await learner.expectedCallSeconds == 15)
    }

    @Test("The window ends early: the call stops, stores nothing, and its exchange waits with its retry unspent")
    func expires() async throws {
        let mind = TimedMind(seconds: 1, holds: true)
        let (learner, store) = try Self.learner(mind)
        await learner.pause()
        await Self.queue(1, store, learner)
        let run = Task { await learner.learnInBackground(window: 600) }
        for _ in 0..<60_000 where mind.asked == 0 { try await Task.sleep(for: .milliseconds(10)) }
        try #require(mind.asked == 1)
        await learner.backgroundEnded()
        await run.value
        await learner.settled()
        #expect(try !store.facts().contains { $0.text == "He fixed the gate." }, "nothing of the call stored")
        #expect(await learner.queuedExchanges().map(\.cuts) == [0])
    }

    @Test("Nothing waiting, or no time: nothing is asked")
    func nothing() async throws {
        let mind = TimedMind(seconds: 1)
        let (learner, store) = try Self.learner(mind)
        await learner.learnInBackground(window: 600)
        await Self.queue(1, store, learner)
        await learner.pause()
        await learner.learnInBackground(window: 0)
        #expect(mind.asked == 0)
        #expect(await learner.queued == 1)
    }
}

/// Compile run 47566985901 (ee8ce3c): the app's main actor calling heardKept "sends" her turn (Swift 6 strict
/// concurrency). heardKept runs on its caller's executor (nonisolated(nonsending)), so a @MainActor caller compiles.
@Suite("Round 10: heardKept from the main actor")
struct HeardKeptMainActorRound10Tests {
    @MainActor final class MainMind {
        var turn: BrainPhoneTurn?
        init(_ turn: BrainPhoneTurn) { self.turn = turn }
    }

    @MainActor
    @Test("The app's call compiles and cuts as before")
    func fromMain() async throws {
        let (turn, _) = try HerTurnWatchCutRound10Tests.turn()
        _ = try await HerTurnWatchCutRound10Tests.finish(turn, "How was the market?", id: "m1")
        let mind = MainMind(turn)
        if let herTurn = mind.turn {  // as the app: PhoneHerMind.shared.turn, a main actor's
            await herTurn.settled()   // fable-review-app round 5: the app waits for her turn before reading it
            let kept = await herTurn.heardKept("m1", words: 5)
            #expect(kept?.reply == "The market was busy today.")
        }
    }
}
