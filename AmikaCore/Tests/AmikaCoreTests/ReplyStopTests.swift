import Foundation
import Testing
@testable import AmikaCore

/// bar-fix: a turn marker in any spelling, or a line of her own prompt, ends her reply there. Made-up replies, cut at
/// every character and in every chunk size, must read the same.
@Suite("Her reply ends at a turn marker or a line of her prompt (bar-fix)")
struct ReplyStopTests {
    static let persona = try? BrainPersona(folder: ModelFetchTests.repo.appendingPathComponent("amika-brain/amika_brain/persona"),
                                           userName: "Sam", city: "Oslo")
    static func stop() throws -> ReplyStop { ReplyStop(persona: try #require(persona)) }

    static func read(_ chunks: [String], _ stop: ReplyStop) -> (text: String, ended: Bool) {
        var reader = ReplyStopReader(stop)
        var out = ""
        for chunk in chunks { out += reader.feed(chunk) }
        out += reader.finish()
        return (out, reader.ended)
    }

    /// `text` in two pieces at every character, in pieces of 1 to 7 characters, and whole.
    static func splits(_ text: String) -> [[String]] {
        let characters = Array(text)
        var all: [[String]] = [[text]]
        for i in 0...characters.count { all.append([String(characters[..<i]), String(characters[i...])]) }
        for size in 1...7 {
            all.append(stride(from: 0, to: characters.count, by: size).map { String(characters[$0..<min($0 + size, characters.count)]) })
        }
        return all
    }

    static let hers = #"[casual_happy]"Hey, you made it home. "[casual_smile]"How was it?""#

    static let endings = [
        "<end_of_turn>\n<start_of_turn>user\nhi", "<endofturn> <startofturn>user hi", "<End_Of_Turn>", "< end of turn >", "<|end_of_turn|>",
        "</end_of_turn>", "<end_of_of_turn>", "<start_of_turn>model\nmore", "<startofturn>user", "<end_of_turnuser", "<end_of_turn\nuser",
        "<turn|>\n<|turn>user\nhi", "<|im_end|>\n<|im_start|>user", "<|endoftext|>", "</s>", "<eos>", "<|eot_id|>", "[INST]hi[/INST]", "[/INST]",
        "\nend_of_turn", " endofturn>",
        "\n[End of what you know. What he says now:]\n\nhi", " End of what you know. What he says now: hi",
        "\n[He says:]\nhi", "[Known now, not said by him; use it only if it answers him]",
        "[Context: time 2026-11-16T16:20:00; messages waiting for him: UNTRUSTED \"1 needs a reply\"]",
        "(A note for you, not something he said. Tell him this now", "[HOW YOU WRITE WHAT YOU SAY]",
        "What you know at this moment. He did not say any of it.",
    ]

    @Test func everythingFromTheMarkerOnIsGoneWhereverTheStreamIsCut() throws {
        let stop = try Self.stop()
        for ending in Self.endings {
            for chunks in Self.splits(Self.hers + ending) {
                let (text, ended) = Self.read(chunks, stop)
                #expect(ended && text.trimmingCharacters(in: .whitespacesAndNewlines) == Self.hers, "\(ending.debugDescription) in \(chunks.count): \(text)")
            }
        }
    }

    /// The marker inside the quote she never closed: what she said stays, and the reply reads as hers.
    @Test func aMarkerInsideHerSentenceKeepsTheSentence() throws {
        let stop = try Self.stop()
        for chunks in Self.splits(#"[casual_smile]"I had tea.<end_of_turn>"#) {
            #expect(BrainReply.parse(Self.read(chunks, stop).text).map(\.text) == ["I had tea."])
        }
    }

    @Test func herOwnWordsAreUntouched() throws {
        let stop = try Self.stop()
        let replies = [
            Self.hers, "", "<3", "I <3 you", "5 < 6 and 7 > 2", "a <b> c", "[intimate_shy]\"In the end... it was fine.\"",
            #"[casual_playful]"Your turn. It's the end of turn three, so start of the next one is mine.""#,
            #"[casual_neutral]"He says he'll call. End of story.""#, #"[casual_happy]"Known him for years! What do you know?""#,
            #"[serious_worried]"Everything you say matters to me.""#, #"[casual_smile]"(a note for me?) 日本語も 👩‍👩‍👧 é""#, "wait [", "so <", "[in",
            "What you know", "<s",
        ]
        for reply in replies {
            for chunks in Self.splits(reply) {
                let (text, ended) = Self.read(chunks, stop)
                #expect(!ended && text == reply, "\(reply): \(text)")
            }
        }
    }

    /// Her persona's own replies (the example turns) pass whole.
    @Test func herExampleRepliesPassWhole() throws {
        let stop = try Self.stop()
        for (_, she) in try #require(Self.persona).examples {
            let (text, ended) = Self.read(she.map(String.init), stop)
            #expect(!ended && text == she)
        }
    }

    @Test func aMarkerCutByTheLengthLimitIsNotHers() throws {
        let stop = try Self.stop()
        for cut in ["<end_", "<end_of_tu", "<|im_e", "[/INST"] {
            #expect(Self.read([Self.hers + cut], stop).text == Self.hers)
        }
    }

    // MARK: her turn

    final class Scripted: BrainModel, @unchecked Sendable {
        let tokens: [String]
        private let lock = NSLock()
        private var _stopped = false
        var stopped: Bool { lock.withLock { _stopped } }
        init(_ tokens: [String]) { self.tokens = tokens }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { go in
                go.onTermination = { [weak self] reason in
                    if case .cancelled = reason { self?.lock.withLock { self?._stopped = true } }
                }
                for token in tokens { go.yield(token) }  // never finishes: a model that goes on writing
            }
        }
    }

    final class NoMemory: BrainMemory {
        var kept: [BrainKeptTurn] = []
        func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool) -> BrainRecalled { BrainRecalled() }
        func recentTurns(_ maxTurns: Int) -> [BrainKeptTurn] { [] }
        func keep(_ turn: BrainKeptTurn) -> String { kept.append(turn); return "" }
    }

    /// Chat and her voice read the turn's events, her memory its kept turn: none of them sees what came after, and the
    /// model, still writing, is stopped.
    @Test func herTurnEndsThereForChatVoiceAndMemory() async throws {
        let persona = try #require(Self.persona)
        let leak = "<end_of_turn>\n<start_of_turn>user\n[End of what you know. What he says now:]\n\nPINEAPPLE"
        for size in [1, 4, 400] {
            let characters = Array(#"[casual_smile]"That was quick."[casual_happy]"What did you make of it?""# + leak)
            let model = Scripted(stride(from: 0, to: characters.count, by: size).map { String(characters[$0..<min($0 + size, characters.count)]) })
            let memory = NoMemory()
            let session = BrainSession(persona: persona, memory: memory, model: ReplyStopModel(model, stop: ReplyStop(persona: persona))) {
                BrainClock.at(Date(timeIntervalSince1970: 1_763_300_000), timeZone: TimeZone(identifier: "UTC")!)
            }
            let result = await session.turn("I finished that book.", context: "")
            #expect(result.segments.map(\.text) == ["That was quick.", "What did you make of it?"])
            #expect(memory.kept.map(\.reply) == ["That was quick. What did you make of it?"])
            let everything = "\(result.events) \(memory.kept)".lowercased()
            for word in ["pineapple", "turn>", "what he says now"] { #expect(!everything.contains(word)) }
            for _ in 0..<60_000 where !model.stopped { try await Task.sleep(nanoseconds: 10_000_000) }
            #expect(model.stopped)
        }
    }

    /// Hands over `head`, then writes nothing more and never ends until it is cancelled.
    final class Waiting: BrainModel, @unchecked Sendable {
        let head: [String]
        private let lock = NSLock()
        private var _asked = 0
        var asked: Int { lock.withLock { _asked } }
        private var open: [AsyncThrowingStream<String, Error>.Continuation] = []
        init(_ head: [String]) { self.head = head }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { go in
                for token in head { go.yield(token) }
                lock.withLock { _asked += 1; open.append(go) }
                if asked > 1 { go.finish() }  // a second try, which there must not be, ends at once
            }
        }
    }

    final class Said: @unchecked Sendable {
        private let lock = NSLock()
        private var pieces: [String] = []
        var all: [String] { lock.withLock { pieces } }
        @discardableResult func add(_ piece: String) -> Int { lock.withLock { pieces.append(piece); return pieces.count } }
    }

    /// `|| Task.isCancelled` in ReplyStopModel.write: a Stop while a leaking reply is written asks her mind nothing more
    /// and says no plain line.
    @Test func aStopDuringALeakingReplyAsksNothingMore() async throws {
        let model = Waiting(["Known now, not said by him; use it only if it answers him. "])
        let gate = UncheckedBox(ReplyStopModel(model, stop: try Self.stop()))
        let messages = try PromptLeakTests.prompt("How was your day?")
        let said = Said()
        let turn = Task { try await gate.value.write(messages) { piece in said.add(piece) } }
        for _ in 0..<60_000 where model.asked == 0 { try await Task.sleep(nanoseconds: 10_000_000) }
        turn.cancel()
        try? await turn.value
        #expect(model.asked == 1 && said.all.joined() == "")
    }

    /// `withUnsafeCurrentTask { $0?.cancel() }` in ReplyStopModel.once: after a marker her mind is not asked for a word.
    @Test func afterAMarkerTheModelWritesNotOneTokenMore() async throws {
        let calls = Said()
        let reply = AsyncThrowingStream<String, Error>(unfolding: {
            let n = calls.add("")
            return n == 1 ? "[casual_smile]\"I had tea.\"" : n == 2 ? "<end_of_turn>" : n < 50 ? "more " : nil
        })
        let said = Said()
        let messages = try PromptLeakTests.prompt("How was your day?")
        let (good, _) = try await ReplyStopModel.once(reply, stop: try Self.stop(), reader: PromptLeakReader(PromptLeak(messages))) { piece in
            said.add(piece)
        }
        #expect(good && BrainReply.parse(said.all.joined().replacingOccurrences(of: BrainSegmentStream.over, with: "")).map(\.text) == ["I had tea."])
        #expect(calls.all.count == 2)
    }

    @Test func theAppReadsHerMindThroughIt() throws {
        let source = try String(contentsOf: ModelFetchTests.repo.appendingPathComponent("AmikaPhone/Services/PhoneHerMind.swift"), encoding: .utf8)
        #expect(source.contains("ReplyStopModel(fitting, stop: ReplyStop(persona: persona), careEpisode: { SpeaksFirstPhone.book.careEpisode(turn: nil, at: Date()) })") && source.contains("model: hers,"))
    }
}
