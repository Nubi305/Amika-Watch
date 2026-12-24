import AmikaCore
import Foundation
import Testing
@testable import MindLlama

// MindLlamaEngine on llama.cpp itself (Linux: built from the pinned source by tools/mind/build_llama_linux.sh).
// The models come from tools/mind/fetch_test_models.sh, each pinned by SHA-256, into AmikaCore/MindLlama/.models:
// - stories260K.gguf (1.2 MB): a tiny public model, for the engine's mechanics;
// - gemma3-vocab.gguf (6.5 MB): her GGUF's tokenizer and chat template, no weights, for token parity with Ollama;
// - gemma4-vocab.gguf, qwen35-vocab.gguf: the same cut of the candidates' GGUFs (mind-next), for their templates.
// Without them these tests are skipped, unless AMIKA_MIND_REQUIRE_MODELS=1 (mind.yml), where that fails.

enum TestModels {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent(".models")
    static let tiny = folder.appendingPathComponent("stories260K.gguf").path
    static let tinySHA = "270cba1bd5109f42d03350f60406024560464db173c0e387d91f0426d3bd256d"
    static let gemmaVocab = folder.appendingPathComponent("gemma3-vocab.gguf").path
    /// Her GGUF (tools/mind/fetch_test_models.sh full; mind.yml's linux job), for the tests that need her weights.
    static let her = folder.appendingPathComponent("gemma-3-4b-it-Q4_K_M.gguf").path
    static let herSHA = "882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863"
    static let gemma4Vocab = folder.appendingPathComponent("gemma4-vocab.gguf").path
    static let qwen35Vocab = folder.appendingPathComponent("qwen35-vocab.gguf").path
    static var present: Bool { FileManager.default.fileExists(atPath: tiny) && FileManager.default.fileExists(atPath: gemmaVocab) }
    static var candidatesPresent: Bool {
        FileManager.default.fileExists(atPath: gemma4Vocab) && FileManager.default.fileExists(atPath: qwen35Vocab)
    }
    static var required: Bool { ProcessInfo.processInfo.environment["AMIKA_MIND_REQUIRE_MODELS"] == "1" }

    static func fixture(_ name: String) -> URL? { Bundle.module.url(forResource: "Fixtures/\(name)", withExtension: nil) }
}

struct EvalTurns: Decodable {
    struct Turn: Decodable { let call: Int; let tail: [MindMessage] }
    let prefix: [MindMessage]
    let turns: [Turn]

    static func load() throws -> EvalTurns {
        try JSONDecoder().decode(EvalTurns.self, from: Data(contentsOf: #require(TestModels.fixture("eval_turns.json"))))
    }
}

/// tools/mind/ollama_tokens.py's output: what Ollama fed gemma3:4b for each recorded turn.
struct OllamaTokens: Decodable {
    struct Turn: Decodable {
        let call: Int
        let rendered_sha256: String
        let response: String
        let prompt_eval_count: Int
        let ids_after_prefix: [Int32]
    }
    let ollama: String?
    let prefix_ids: [Int32]
    let turns: [Turn]
}

/// gemma-3's reference tokenizer (Hugging Face tokenizers, a pinned tokenizer.json) on the same 50 rendered
/// prompts: each turn's id count and SHA-256 of its ids as little-endian int32.
struct ReferenceTokens: Decodable {
    struct Turn: Decodable { let call: Int; let count: Int; let ids_sha256: String }
    let source: String
    let turns: [Turn]
}

@Suite("MindLlama: models are there when CI says they must be")
struct MindLlamaModelsTests {
    @Test func modelsArePresentWhenRequired() {
        if TestModels.required {
            #expect(TestModels.present, "run tools/mind/fetch_test_models.sh")
            #expect(TestModels.candidatesPresent, "run tools/mind/fetch_test_models.sh")
        }
    }
}

@Suite("MindLlama: her prompt, token for token", .enabled(if: TestModels.present))
struct MindLlamaTokenTests {
    @Test func eachRecordedTurnRendersAsOllamaAndTokenizesAsTheReference() throws {
        // The lead's bar (R-006 decision): her prompt's text byte for byte as Ollama rendered it, and its ids as
        // gemma-3's reference tokenizer (Hugging Face) gives them. Ollama's own ids (mind.yml ollama-ids) are not the
        // reference: it reads each piece between control tokens as if it began with a space (F-mind-14).
        guard let url = TestModels.fixture("ollama_tokens.json"), let refURL = TestModels.fixture("hf_reference_tokens.json") else {
            Issue.record("Fixtures/ollama_tokens.json or hf_reference_tokens.json is missing")
            return
        }
        let ollama = try JSONDecoder().decode(OllamaTokens.self, from: Data(contentsOf: url))
        let reference = try JSONDecoder().decode(ReferenceTokens.self, from: Data(contentsOf: refURL))
        let turns = try EvalTurns.load()
        let vocab = try MindLlamaVocab(vocabOnlyFrom: TestModels.gemmaVocab)
        #expect(ollama.turns.count == 50 && reference.turns.count == 50 && turns.turns.count == 50)
        var sameText = 0, sameAsReference = 0, sameAsOllama = 0
        var ollamaLonger: [Int] = []
        for ((turn, theirs), ref) in zip(zip(turns.turns, ollama.turns), reference.turns) {
            #expect(turn.call == theirs.call && turn.call == ref.call)
            let rendered = try vocab.render(turns.prefix + turn.tail, addAssistant: true)
            if MindHash.sha256Hex(Array(rendered.utf8)) == theirs.rendered_sha256 { sameText += 1 }
            let ours = vocab.tokenize(rendered)
            let bytes = ours.flatMap { withUnsafeBytes(of: $0.littleEndian) { Array($0) } }
            if ours.count == ref.count && MindHash.sha256Hex(bytes) == ref.ids_sha256 { sameAsReference += 1 }
            // Ollama's `context` is its prompt and its one-token answer without BOS; it read the prompt and BOS.
            if theirs.prompt_eval_count == ours.count && Array(ours.dropFirst()) == Array((ollama.prefix_ids + theirs.ids_after_prefix).prefix(ours.count - 1)) {
                sameAsOllama += 1
            }
            ollamaLonger.append(theirs.prompt_eval_count - ours.count)
        }
        #expect(sameText == 50, "rendered text byte-equal to Ollama's on \(sameText)/50")
        #expect(sameAsReference == 50, "ids equal to the reference tokenizer's on \(sameAsReference)/50")
        // Recorded, not a bar: Ollama 0.40.21 reads 26 to 50 more tokens per turn (run 47497508108).
        #expect(sameAsOllama == 0 && ollamaLonger.min() == 26 && ollamaLonger.max() == 50)
    }

    @Test func herPrefixIsATokenPrefixOfEveryTurn() throws {
        // The prefix cache relies on it: the prompt's ids start with the prefix's ids exactly.
        let turns = try EvalTurns.load()
        let vocab = try MindLlamaVocab(vocabOnlyFrom: TestModels.gemmaVocab)
        let prefix = vocab.tokenize(try vocab.render(turns.prefix, addAssistant: false))
        #expect(prefix.count > 2000)
        for turn in turns.turns {
            let prompt = vocab.tokenize(try vocab.render(turns.prefix + turn.tail, addAssistant: true))
            #expect(MindPrefixCache.plan(prompt: prompt, prefix: prefix).restore, "call \(turn.call)")
        }
    }

    @Test func gemmaTemplateShapesHerTurns() throws {
        let vocab = try MindLlamaVocab(vocabOnlyFrom: TestModels.gemmaVocab)
        let text = try vocab.render([MindMessage(role: "system", content: "Be brief."), MindMessage(role: "user", content: "Hi"),
                                     MindMessage(role: "assistant", content: "Hey."), MindMessage(role: "user", content: "Again")],
                                    addAssistant: true, template: .gguf)
        #expect(text == "<start_of_turn>user\nBe brief.\n\nHi<end_of_turn>\n<start_of_turn>model\nHey.<end_of_turn>\n<start_of_turn>user\nAgain<end_of_turn>\n<start_of_turn>model\n")
        let ids = vocab.tokenize(text)
        #expect(ids.first == 2)  // <bos>, added once
        #expect(ids.filter { $0 == 2 }.count == 1)
        #expect(ids[1] == 105)   // <start_of_turn> read as itself
    }

    @Test func ollamaTemplateIsTheDefaultAndKeepsTheSystemTurn() throws {
        let vocab = try MindLlamaVocab(vocabOnlyFrom: TestModels.gemmaVocab)
        let text = try vocab.render([MindMessage(role: "system", content: "Be brief."), MindMessage(role: "user", content: "Hi")],
                                    addAssistant: true)
        #expect(text == "<start_of_turn>user\nBe brief.<end_of_turn>\n<start_of_turn>user\nHi<end_of_turn>\n<start_of_turn>model\n")
        let ids = vocab.tokenize(text)
        #expect(ids.first == 2 && ids.filter { $0 == 2 }.count == 1 && ids[1] == 105)
    }
}

@Suite("MindLlama: the engine on a tiny model", .enabled(if: TestModels.present), .serialized)
struct MindLlamaEngineTests {
    let prefix = [MindMessage(role: "system", content: "Once upon a time there was a little cat named Tom. Tom liked to play in the sun with his friends."),
                  MindMessage(role: "user", content: "Tell me about Tom."),
                  MindMessage(role: "assistant", content: "Tom was a happy cat who liked the sun.")]

    func request(_ tail: String, max: Int = 24) -> MindRequest {
        MindRequest(messages: prefix + [MindMessage(role: "user", content: tail)], prefixCount: prefix.count, sampling: .greedy(maxTokens: max))
    }

    func folder() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("mindllama-\(UUID().uuidString)") }

    /// An engine on the tiny model. Reuse is off here (on by default since D-403): these tests are about the prefix's
    /// restore and save, which a reused KV would skip; the reuse tests set it themselves.
    func engine(_ folder: URL?, sha: String = TestModels.tinySHA, reuse: Bool = false) throws -> MindLlamaEngine {
        var config = MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: sha, stateFolder: folder, contextTokens: 512, batchTokens: 64)
        config.reuseAcrossTurns = reuse
        let e = MindLlamaEngine(config: config)
        try e.load(compute: .cpu, threads: 2)
        return e
    }

    func say(_ e: MindLlamaEngine, _ r: MindRequest) throws -> (String, MindCounts, MindStop) {
        var text = ""
        let (counts, stop) = try e.reply(r) { text += $0; return true }
        return (text, counts, stop)
    }

    /// A made-up 14-turn chat laid out as BrainSession lays it out: her prefix, the history window
    /// (brainHistoryWindow, 12 turns, then the newest 6), then the message with a made-up now-block before it.
    /// Returns each turn's reply, counts, prefix use, kept tokens and whether the KV held what the test predicts.
    struct ChatTurn { var text: String; var counts: MindCounts; var use: MindPrefixUse; var kept: Int; var expectedKept: Int; var window: Int
                      var record: MindTurnRecord?; var kvBytes: Int64 }

    func chat(reuse: Bool, turns: Int = 14, changePrefixAt: Int? = nil) throws -> [ChatTurn] {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        var config = MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: dir,
                                     contextTokens: 2048, batchTokens: 64)
        config.reuseAcrossTurns = reuse
        let e = MindLlamaEngine(config: config)
        try e.load(compute: .cpu, threads: 2)
        let vocab = try #require(e.tokenizer)
        let messages = ["Hi, I walked to the park.", "The dog ran after a ball.", "Then it rained a little.",
                        "We went home for soup.", "Tom the cat was asleep.", "I read a book about boats.",
                        "My friend Sam came by.", "We played a card game.", "Sam won twice.", "Then we had tea.",
                        "The sun came out again.", "We saw a rainbow.", "Sam went home.", "Now I am tired."]
        var kept: [(user: String, reply: String)] = []
        var first: Int? = nil
        var held: [Int32] = []  // what the engine's KV should hold after each reply: its prompt and the words it read
        var out: [ChatTurn] = []
        for turn in 0..<turns {
            let window = brainHistoryWindow(kept, first: first, maxTurns: 12)
            first = window.first
            var system = prefix
            if let at = changePrefixAt, turn >= at { system[0].content += " Tom also liked fish." }
            let history = window.turns.flatMap { [MindMessage(role: "user", content: $0.user), MindMessage(role: "assistant", content: $0.reply)] }
            let now = "[Now: day \(turn + 1), 10:\(String(format: "%02d", turn * 3)), a walk of \(turn * 400) steps]"
            let message = MindMessage(role: "user", content: now + "\n\n" + messages[turn % messages.count])
            let request = MindRequest(messages: system + history + [message], prefixCount: system.count, sampling: .greedy(maxTokens: 16))
            let prompt = vocab.tokenize(try vocab.render(request.messages, addAssistant: true))
            var expected = 0
            let limit = min(held.count, prompt.count - 1)
            while expected < limit && held[expected] == prompt[expected] { expected += 1 }
            let prefixCount = vocab.tokenize(try vocab.render(system, addAssistant: false)).count
            if !reuse || expected < prefixCount { expected = 0 }
            let (text, counts, stop) = try say(e, request)
            out.append(ChatTurn(text: text, counts: counts, use: e.lastPrefixUse, kept: e.lastReusedTokens, expectedKept: expected,
                                window: window.turns.count, record: e.lastTurn, kvBytes: e.budget?.kvBytes ?? -1))
            // Held after the reply: the prompt and each word read back; a reply cut at its length never reads its last.
            held = prompt + (stop == .length ? Array(e.lastReplyTokens.dropLast()) : e.lastReplyTokens)
            kept.append((messages[turn % messages.count], text))
        }
        return out
    }

    @Test func reuseAcrossTurnsIsOnByDefault() {  // D-403
        #expect(MindLlamaConfig(modelPath: "m", modelSHA256: "s", stateFolder: nil).reuseAcrossTurns)
    }

    @Test func crossTurnReuseRepliesTheSameAndReadsOnlyTheSuffix() throws {
        let off = try chat(reuse: false)
        let on = try chat(reuse: true)
        #expect(on.map(\.text) == off.map(\.text))  // greedy, the same words with and without reuse
        #expect(off.allSatisfy { $0.kept == 0 && $0.use != .reused })
        #expect(on[0].use == .built && on[0].kept == 0)
        for (i, t) in on.enumerated().dropFirst() {
            #expect(t.use == .reused, "turn \(i + 1)")
            #expect(t.kept == t.expectedKept, "turn \(i + 1): kept \(t.kept), predicted \(t.expectedKept)")
            #expect(t.counts.cachedTokens == t.kept && t.counts.readTokens == t.counts.promptTokens - t.kept, "turn \(i + 1)")
            // The per-turn record (MindTurnRecord) says the same as the counts and the engine, for the app's readouts.
            let r = try #require(t.record)
            #expect(r.prefixUse == t.use && r.cachedTokens == t.kept && r.readTokens == t.counts.readTokens
                    && r.promptTokens == t.counts.promptTokens && r.generatedTokens == t.counts.generatedTokens
                    && r.firstTokenMs == t.counts.firstTokenMs && r.decodeTokensPerSecond == t.counts.decodeTokensPerSecond, "turn \(i + 1)")
            #expect(r.isTalk && !r.sideSequence && r.compute == .cpu && r.metal == false && r.kvBytes == t.kvBytes && r.kvBytes > 0, "turn \(i + 1)")
            #expect(r.keepMs >= 0 && r.restoreMs == 0 && r.prefillMs > 0 && r.llamaPrefillMs > 0 && r.stop == .length, "turn \(i + 1)")
        }
        // The window cut (12 turns, then the newest 6) rereads the history it keeps, once, and still reuses her prefix.
        let cut = try #require(on.indices.dropFirst().first { on[$0].window < on[$0 - 1].window })
        print("reuse per turn (window, kept, read): " + on.map { "(\($0.window), \($0.kept), \($0.counts.readTokens))" }.joined(separator: " "))
        #expect(on[cut].use == .reused && on[cut].counts.readTokens > 2 * on[cut - 1].counts.readTokens)
        // Reuse reads fewer tokens than restoring her prefix each turn.
        #expect(on.dropFirst().map(\.counts.readTokens).reduce(0, +) < off.dropFirst().map(\.counts.readTokens).reduce(0, +))
    }

    /// The lead, D-27835. The app ends every reply of hers by cancelling it once her line is whole (BrainMindModel's
    /// stream ends, MindGovernor.stop(ticket), cancel), and the cut lands while the token after her last word is being
    /// read. That emptied what the engine held, so no turn of hers reused the one before: every turn restored her
    /// prefix and read the whole conversation again (product bar 51292323551: prefix=restored on 42 of 42 turns, 241 to
    /// 670 tokens read again each turn). llama.cpp takes an aborted token out of the context itself (b13004,
    /// llama-context.cpp: "the last ubatch failed or was aborted -> remove all positions of that ubatch"), so what
    /// is held after the cut is exactly the prompt and the words read before it.
    @Test func aReplyCutWhileItsNextTokenIsReadIsReusedByTheNextTurnAndSaysTheSame() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let e = try engine(dir, reuse: true)
        // Cut as the app cuts: cancel from the token's own callback, so the abort lands in that token's read.
        var said = 0
        var cutText = ""
        let (cutCounts, cutStop) = try e.reply(request("Who was Tom?")) { piece in
            cutText += piece
            said += 1
            if said == 3 { e.cancel() }
            return true
        }
        #expect(cutStop == .stopped && cutCounts.generatedTokens == 3)
        // Her prompt and the two words read back before the cut; the third was never read.
        #expect(e.heldTokens == cutCounts.promptTokens + 2)
        let next = MindRequest(messages: prefix + [MindMessage(role: "user", content: "Who was Tom?"),
                                                   MindMessage(role: "assistant", content: cutText),
                                                   MindMessage(role: "user", content: "Where was the sun?")],
                               prefixCount: prefix.count, sampling: .greedy(maxTokens: 12))
        let (text, counts, _) = try say(e, next)
        #expect(e.lastPrefixUse == .reused && e.lastReusedTokens >= cutCounts.promptTokens - 1)
        #expect(counts.cachedTokens == e.lastReusedTokens && counts.readTokens == counts.promptTokens - e.lastReusedTokens)
        // The same prompt read from nothing by another engine: the same words, so the cut left nothing wrong behind.
        let cleanDir = folder()
        defer { try? FileManager.default.removeItem(at: cleanDir) }
        let clean = try engine(cleanDir, reuse: false)
        let (cleanText, cleanCounts, _) = try say(clean, next)
        #expect(text == cleanText && !text.isEmpty)
        #expect(counts.readTokens < cleanCounts.readTokens)
        print("cut reuse: held \(cutCounts.promptTokens + 2), kept \(e.lastReusedTokens), read \(counts.readTokens) against \(cleanCounts.readTokens) from her prefix")
        // A second cut straight after, at the first token: still whole.
        var again = 0
        _ = try e.reply(request("Who was Tom?")) { _ in again += 1; if again == 1 { e.cancel() }; return true }
        #expect(e.heldTokens > 0)
        let (after, _, _) = try say(e, next)
        #expect(after == cleanText)
    }

    /// speed-root: a reply that builds her prefix says how long reading the prefix's own tokens took and how long
    /// its state took to save and read back, which `prefillMs` (the tokens after the prefix) never held: on the
    /// product bar's cold turns that was 41 s of 45 nothing named. The parts add up to the first token's time.
    @Test func aReplyThatBuildsHerPrefixSaysHowLongThePrefixTook() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let e = try engine(dir, reuse: true)
        _ = try say(e, request("Who was Tom?"))
        let built = try #require(e.lastTurn)
        let build = try #require(built.prefixBuildMs)
        let save = try #require(built.prefixSaveMs)
        #expect(built.prefixUse == .built && build > 0 && save >= built.restoreMs && built.restoreMs > 0)
        let named = build + save + built.prefillMs + built.keepMs
        #expect(named <= built.firstTokenMs && named >= built.firstTokenMs * 0.8,
                "named \(named) ms of \(built.firstTokenMs) ms to the first token")
        _ = try say(e, request("And who was Ann?"))
        let reused = try #require(e.lastTurn)
        #expect(reused.prefixUse == .reused && reused.prefixBuildMs == nil && reused.prefixSaveMs == nil)
        let later = try engine(dir, reuse: true)
        _ = try say(later, request("Who was Tom?"))
        let restored = try #require(later.lastTurn)
        #expect(restored.prefixUse == .restored && restored.prefixBuildMs == nil && restored.restoreMs > 0)
    }

    /// The lead, D-27836: her prefix read ahead of the first message (MindGovernor.prime: her prefix and one short
    /// message, one token, stopped at once). The first real message then reads only its own words and says what an
    /// engine that never primed says; a later launch restores the prefix the prime saved.
    @Test func herPrefixReadAheadLeavesTheFirstMessageOnlyItsOwnWordsToRead() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let prime = MindRequest(messages: prefix + [MindMessage(role: "user", content: "Hi")], prefixCount: prefix.count,
                                sampling: .greedy(maxTokens: 1))
        let e = try engine(dir, reuse: true)
        let (primeCounts, _) = try e.reply(prime) { _ in false }
        #expect(e.lastPrefixUse == .built && primeCounts.generatedTokens == 1)
        #expect(e.heldTokens == primeCounts.promptTokens && primeCounts.readTokens == primeCounts.promptTokens)  // her prefix and "Hi", read whole
        let first = request("Who was Tom?")
        let (text, counts, _) = try say(e, first)
        #expect(e.lastPrefixUse == .reused && counts.cachedTokens > 0)
        let cleanDir = folder()
        defer { try? FileManager.default.removeItem(at: cleanDir) }
        let clean = try engine(cleanDir, reuse: true)
        let (cleanText, cleanCounts, _) = try say(clean, first)
        #expect(clean.lastPrefixUse == .built && text == cleanText && !text.isEmpty)
        #expect(counts.readTokens < cleanCounts.readTokens / 2)
        print("prime: read \(primeCounts.readTokens) ahead; the first message read \(counts.readTokens) against \(cleanCounts.readTokens) unprimed")
        // The next launch: a new engine on the same state folder restores the prefix the prime saved.
        let later = try engine(dir, reuse: true)
        _ = try later.reply(prime) { _ in false }
        #expect(later.lastPrefixUse == .restored)
        let (laterText, laterCounts, _) = try say(later, first)
        #expect(later.lastPrefixUse == .reused && laterText == cleanText && laterCounts.readTokens == counts.readTokens)
    }

    @Test func aRewoundReuseReadsTheSameSuffixAgainAndAForgottenOneRestores() throws {
        // MindBench reusecost's trials: rewind to the common prefix and read the same suffix again; forget and restore.
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        var config = MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: dir, contextTokens: 512, batchTokens: 64)
        config.reuseAcrossTurns = true
        let e = MindLlamaEngine(config: config)
        try e.load(compute: .cpu, threads: 2)
        _ = try say(e, request("Who was Tom?"))
        let (first, counts, _) = try say(e, request("Where was the sun?", max: 1))
        let kept = e.lastReusedTokens
        #expect(e.lastPrefixUse == .reused && kept > 0 && e.lastKeepSeconds >= 0)
        #expect(e.rewind(to: kept) && e.heldTokens == kept)
        let (again, againCounts, _) = try say(e, request("Where was the sun?", max: 1))
        #expect(e.lastPrefixUse == .reused && e.lastReusedTokens == kept && againCounts.readTokens == counts.readTokens && again == first)
        #expect(!e.rewind(to: e.heldTokens + 1))
        e.forgetHeld()
        _ = try say(e, request("Where was the sun?", max: 1))
        #expect(e.lastPrefixUse == .restored && e.lastReusedTokens == 0 && e.lastLlamaPrefillMs > 0)
    }

    func sideEngine(_ dir: URL, side: Bool, sideContext: Int32 = 0) throws -> MindLlamaEngine {
        var config = MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: dir, contextTokens: 512, batchTokens: 64)
        config.reuseAcrossTurns = true
        config.sideSequence = side
        config.sideContextTokens = sideContext
        let e = MindLlamaEngine(config: config)
        try e.load(compute: .cpu, threads: 2)
        return e
    }

    func learn(max: Int = 16) -> MindRequest {
        MindRequest(messages: [MindMessage(role: "user", content: "Tom said he likes fish. Write what to remember.")], prefixCount: 0,
                    sampling: .greedy(maxTokens: max))
    }

    @Test func theSideSequenceIsOffByDefault() {
        #expect(!MindLlamaConfig(modelPath: "m", modelSHA256: "s", stateFolder: nil).sideSequence)
    }

    @Test func aLearnCallInTheSideSequenceLeavesHerConversationsKV() throws {
        let dir = folder(), plainDir = folder()
        defer { try? FileManager.default.removeItem(at: dir); try? FileManager.default.removeItem(at: plainDir) }
        let e = try sideEngine(dir, side: true)
        let plain = try sideEngine(plainDir, side: false)  // the same chat, no learn call in between
        for engine in [e, plain] { _ = try say(engine, request("Who was Tom?")); _ = try say(engine, request("Did Tom have a friend?")) }
        let held = e.heldTokens
        let (learned, learnCounts, _) = try say(e, learn())
        #expect(e.lastSideSequence && e.heldTokens == held && learnCounts.readTokens == learnCounts.promptTokens)
        let learnRecord = try #require(e.lastTurn)
        #expect(learnRecord.sideSequence && !learnRecord.isTalk && learnRecord.prefixUse == MindPrefixUse.none
                && learnRecord.keepMs == 0 && learnRecord.readTokens == learnCounts.readTokens)
        let (next, counts, _) = try say(e, request("What happened in the rain?"))
        let (plainNext, plainCounts, _) = try say(plain, request("What happened in the rain?"))
        #expect(e.lastPrefixUse == .reused && !e.lastSideSequence)
        #expect(e.lastReusedTokens == plain.lastReusedTokens && counts.readTokens == plainCounts.readTokens)
        #expect(next == plainNext)
        // The learn call's words are the same as on an engine with nothing else in its KV.
        let fresh = try sideEngine(folder(), side: false)
        let (freshLearned, _, _) = try say(fresh, learn())
        #expect(learned == freshLearned)
        // Without the side sequence the learn call clears her KV: the next turn restores her prefix.
        _ = try say(plain, learn())
        _ = try say(plain, request("Where was the sun?"))
        #expect(plain.lastPrefixUse == .restored && plain.lastReusedTokens == 0)
        let restored = try #require(plain.lastTurn)
        #expect(restored.prefixUse == .restored && restored.restoreMs > 0 && restored.cachedTokens > 0 && !restored.sideSequence)
        #expect(throws: MindError.self) { try plain.reply(MindRequest(messages: [MindMessage(role: "user", content: String(repeating: "word ", count: 3_000))],
                                                                      prefixCount: 0, sampling: .greedy())) { _ in true } }
        #expect(plain.lastTurn == nil)  // a reply that threw leaves no record
    }

    @Test func aLearnCallThatWouldNotFitBesideHerConversationRunsAloneAndClearsIt() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let e = try sideEngine(dir, side: true)
        _ = try say(e, request("Who was Tom?"))
        let vocab = try #require(e.tokenizer)
        let learnTokens = vocab.tokenize(try vocab.render(learn().messages, addAssistant: true)).count
        let alone = 512 - learnTokens - 2  // fits alone, not beside what the first sequence holds
        #expect(e.heldTokens + learnTokens + alone + 1 > 512)
        _ = try say(e, learn(max: alone))
        #expect(!e.lastSideSequence && e.heldTokens > 0)  // it ran in the first sequence, which now holds it
        _ = try say(e, request("Where was the sun?"))
        #expect(e.lastPrefixUse == .restored && e.lastReusedTokens == 0)
    }

    @Test func aLearnCallInItsOwnSmallContextLeavesHerConversationsKVAndFallsBackWhenItDoesNotFit() throws {
        // sideContextTokens: the learn call in a context of its own (96 tokens, batch 64) beside her one-sequence one.
        let dir = folder(), plainDir = folder(), freshDir = folder()
        defer { for d in [dir, plainDir, freshDir] { try? FileManager.default.removeItem(at: d) } }
        let e = try sideEngine(dir, side: true, sideContext: 96)
        let plain = try sideEngine(plainDir, side: false)
        for engine in [e, plain] { _ = try say(engine, request("Who was Tom?")); _ = try say(engine, request("Did Tom have a friend?")) }
        let held = e.heldTokens
        let (learned, learnCounts, _) = try say(e, learn())
        #expect(e.lastSideSequence && e.heldTokens == held && learnCounts.readTokens == learnCounts.promptTokens)
        #expect(try #require(e.lastTurn).sideSequence)
        let (next, counts, _) = try say(e, request("What happened in the rain?"))
        let (plainNext, plainCounts, _) = try say(plain, request("What happened in the rain?"))
        #expect(e.lastPrefixUse == .reused && !e.lastSideSequence)
        #expect(e.lastReusedTokens == plain.lastReusedTokens && counts.readTokens == plainCounts.readTokens && next == plainNext)
        // Its words are the same as on an engine with nothing else in its KV, and the same a second time (cleared after).
        let (freshLearned, _, _) = try say(try sideEngine(freshDir, side: false), learn())
        #expect(learned == freshLearned)
        let (again, _, _) = try say(e, learn())
        #expect(again == learned && e.lastSideSequence)
        // One that does not fit in 96 with its whole reply runs in her context's first sequence and clears it.
        let vocab = try #require(e.tokenizer)
        let learnTokens = vocab.tokenize(try vocab.render(learn().messages, addAssistant: true)).count
        _ = try say(e, learn(max: 96 - learnTokens))
        #expect(!e.lastSideSequence)
        _ = try say(e, request("Where was the sun?"))
        #expect(e.lastPrefixUse == .restored && e.lastReusedTokens == 0)
        e.forget()  // Delete All clears the side context too; the next learn call still runs there
        let (afterForget, _, _) = try say(e, learn())
        #expect(e.lastSideSequence && afterForget == learned)
    }

    @Test func aChangedSystemPrefixFallsBackToTheRestore() throws {
        let on = try chat(reuse: true, turns: 5, changePrefixAt: 3)
        #expect(on[2].use == .reused)
        #expect(on[3].use == .built && on[3].kept == 0)  // a new prefix: built and saved, not reused
        #expect(on[4].use == .reused)
    }

    @Test func restoredPrefixReadsOnlyTheNewTokensAndRepliesTheSame() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let e = try engine(dir)
        let (built, builtCounts, _) = try say(e, request("What did Tom do next?"))
        #expect(e.lastPrefixUse == .built)
        #expect(builtCounts.readTokens == builtCounts.promptTokens)  // llama.cpp read every token
        let (restored, counts, _) = try say(e, request("What did Tom do next?"))
        #expect(e.lastPrefixUse == .restored)
        #expect(counts.cachedTokens > 0)
        #expect(counts.readTokens == counts.promptTokens - counts.cachedTokens)  // llama.cpp's n_p_eval: only the new ones
        #expect(e.lastRestoreSeconds > 0 && e.lastPrefillSeconds > 0)  // the bench's first-token breakdown
        #expect(restored == built)
        // A new engine (the app relaunched after eviction) restores the same file.
        e.unload()
        let again = try engine(dir)
        let (relaunched, relaunchCounts, _) = try say(again, request("What did Tom do next?"))
        #expect(again.lastPrefixUse == .restored && relaunched == built && relaunchCounts.readTokens == counts.readTokens)
        // Another question after the same prefix also restores it.
        _ = try say(again, request("Where was the sun?"))
        #expect(again.lastPrefixUse == .restored)
    }

    @Test func greedyRestoredEqualsColdOnSeveralTurns() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let warm = try engine(dir)
        for tail in ["Who was Tom?", "Did Tom have a friend?", "What happened in the rain?", "Tom ran to the park."] {
            _ = try say(warm, request(tail))  // builds the prefix the first time
            let (restoredText, restoredCounts, _) = try say(warm, request(tail))
            let coldDir = folder()
            defer { try? FileManager.default.removeItem(at: coldDir) }
            let cold = try engine(coldDir)
            let (coldText, coldCounts, _) = try say(cold, request(tail))
            #expect(warm.lastPrefixUse == .restored && cold.lastPrefixUse == .built)
            #expect(restoredText == coldText, "\(tail)")
            #expect(restoredCounts.readTokens < coldCounts.readTokens)
        }
    }

    @Test func aChangedPrefixOrModelBuildsANewStateAndRemovesTheOld() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let e = try engine(dir)
        _ = try say(e, request("Hi"))
        let first = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(first.count == 1 && first[0].hasSuffix(".llstate"))
        var changed = request("Hi")
        changed.messages[0].content += " He had a red ball."
        _ = try say(e, changed)
        #expect(e.lastPrefixUse == .built)
        let second = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(second.count == 1 && second != first)
        // Another model file (another SHA-256): its own state, never this one's.
        let other = try engine(dir, sha: String(repeating: "0", count: 64))
        _ = try say(other, changed)
        #expect(other.lastPrefixUse == .built)
    }

    @Test func aDamagedStateFileIsReadAgainNotTrusted() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let e = try engine(dir)
        let (built, _, _) = try say(e, request("Hi"))
        let file = try #require(try FileManager.default.contentsOfDirectory(atPath: dir.path).first)
        try Data("not a state".utf8).write(to: dir.appendingPathComponent(file))
        let (again, _, _) = try say(e, request("Hi"))
        #expect(e.lastPrefixUse == .built && again == built)
    }

    @Test func maxTokensEndsWithLengthAndStopEndsWithStopped() throws {
        let e = try engine(nil)
        let (_, counts, stop) = try say(e, request("Tell me a long story about Tom.", max: 5))
        #expect(stop == .length && counts.generatedTokens == 5)
        // onToken returning false (barge-in) ends the reply.
        var pieces = 0
        let (_, stopped) = try e.reply(request("Tell me a long story about Tom.", max: 50)) { _ in pieces += 1; return pieces < 2 }
        #expect(stopped == .stopped && pieces == 2)
    }

    @Test func cancelFromAnotherThreadStopsTheReply() throws {
        let e = try engine(nil)
        let box = Box()
        let (_, stop) = try e.reply(request("Tell me a long story about Tom.", max: 200)) { _ in
            box.count += 1
            if box.count == 3 { DispatchQueue.global().sync { e.cancel() } }
            return true
        }
        #expect(stop == .stopped && box.count < 10)
        // The flag clears when the reply ends: the next one runs to its end.
        let (_, _, next) = try say(e, request("Hi", max: 4))
        #expect(next != .stopped)
    }

    @Test func aCutReplyStartsNoStateFileReadOrSave() throws {
        // The state file's read and save do not poll llama.cpp's abort flag (review B-2): a reply already cut
        // starts neither, so resign-active's wait is not spent on them.
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let e = try engine(dir)
        e.cancel()
        let (_, cold) = try e.reply(request("What did Tom do next?")) { _ in true }
        #expect(cold == .stopped && e.lastPrefixUse == MindPrefixUse.none)
        let files = { (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [] }
        #expect(files().isEmpty)  // nothing saved
        _ = try say(e, request("What did Tom do next?"))  // the flag cleared: this one builds and saves
        #expect(e.lastPrefixUse == .built && !files().isEmpty)
        e.cancel()
        let (_, warm) = try e.reply(request("What did Tom do next?")) { _ in true }
        #expect(warm == .stopped && e.lastPrefixUse == MindPrefixUse.none && e.lastRestoreSeconds == 0)  // not read
        let record = try #require(e.lastTurn)
        #expect(record.stop == .stopped && record.generatedTokens == 0)
    }

    @Test func deleteAllLeavesNoStateFileWithHisWordsAndTheEngineForgetsHisPrompt() throws {
        // Review P-2: her prefix (BrainPersona) carries the user's name and city. Made-up ones here.
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let e = try engine(dir, reuse: true)
        e.keepPrefixState = true
        let his = [MindMessage(role: "system", content: "You talk with Marisol, who lives in Quillhaven. Tom was a cat.")]
        let r = MindRequest(messages: his + [MindMessage(role: "user", content: "Tell me about Tom.")], prefixCount: 1,
                            sampling: .greedy(maxTokens: 8))
        _ = try say(e, r)
        let vocab = try #require(e.tokenizer)
        // The state file holds his words as token ids (int32, little-endian), not as text: the ids of his city as
        // they stand in her prefix (found by their text, so the match does not hang on how a lone word tokenizes).
        let prefixIds = vocab.tokenize(try vocab.render(his, addAssistant: false))
        let piece = { (ids: ArraySlice<Int32>) in String(decoding: ids.flatMap { vocab.pieceBytes($0) }, as: UTF8.self) }
        let start = try #require(prefixIds.indices.first { piece(prefixIds[$0...].prefix(6)).hasPrefix(" Quill") || piece(prefixIds[$0...].prefix(6)).hasPrefix("Quill") })
        let end = try #require((start..<prefixIds.count).first { piece(prefixIds[start...$0]).contains("Quillhaven") })
        let ids = Array(prefixIds[start...end])
        let needle = ids.withUnsafeBufferPointer { Data(buffer: $0) }
        func filesHoldingHisCity() -> Int {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
            return names.filter { (try? Data(contentsOf: dir.appendingPathComponent($0)))?.range(of: needle) != nil }.count
        }
        #expect(filesHoldingHisCity() == 1)  // the check sees them before Delete All
        #expect(e.heldTokens > 0 && !e.lastReplyTokens.isEmpty && !e.prefixState.isEmpty)
        // Delete All: the app deletes the files (PhoneMindFiles) and the engine forgets.
        try FileManager.default.removeItem(at: dir)
        e.forget()
        #expect(filesHoldingHisCity() == 0)
        #expect(e.heldTokens == 0 && e.lastReplyTokens.isEmpty && e.prefixState.isEmpty && e.promptLogits.isEmpty)
        // Nothing of his stayed in the KV either: the next reply reuses nothing and reads its whole prompt.
        let (_, counts, _) = try say(e, request("Where was the sun?"))
        #expect(e.lastReusedTokens == 0 && e.lastPrefixUse == .built && counts.readTokens == counts.promptTokens)
    }

    /// A made-up long day: her prefix, exchanges until the whole prompt reaches `tokens`, then this turn.
    func longDay(_ e: MindLlamaEngine, tokens: Int, max: Int) throws -> MindRequest {
        let vocab = try #require(e.tokenizer)
        var history: [MindMessage] = []
        let now = MindMessage(role: "user", content: "What did Tom do after lunch?")
        var n = 0
        while true {
            let messages = prefix + history + [now]
            n = vocab.tokenize(try vocab.render(messages, addAssistant: true)).count
            if n >= tokens { return MindRequest(messages: messages, prefixCount: prefix.count, sampling: .greedy(maxTokens: max)) }
            let i = history.count / 2
            history += [MindMessage(role: "user", content: "Turn \(i): Tom and Lily walked to the park and saw a big red ball."),
                        MindMessage(role: "assistant", content: "That sounds fun. Tom liked the ball, and Lily laughed in the sun.")]
        }
    }

    @Test(arguments: [3_800, 4_000, 4_200])
    func aLongDayKeepsRoomForTheWholeReply(_ size: Int) throws {
        // Review B-7: a 4,096-token context, her reply's 220 (the Mac's ANSWER_TOKENS). Before this, 3,877 to 4,095
        // prompt tokens failed mid-reply and more gave no reply.
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        var config = MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: dir, contextTokens: 4_096, batchTokens: 256)
        config.reuseAcrossTurns = true
        let e = MindLlamaEngine(config: config)
        try e.load(compute: .cpu, threads: 2)
        let r = try longDay(e, tokens: size, max: 220)
        let vocab = try #require(e.tokenizer)
        let whole = vocab.tokenize(try vocab.render(r.messages, addAssistant: true)).count
        #expect(whole >= size && whole < size + 200)  // one made-up exchange past the size
        let (_, counts, stop) = try say(e, r)
        // The reply was never cut by the context: it ended, or wrote its whole 220.
        #expect(stop == .end || (stop == .length && counts.generatedTokens == 220))
        #expect(counts.promptTokens + 220 + 1 <= 4_096)
        // What went: the oldest whole exchanges after her prefix, only as many as needed; her prefix and this turn stay.
        let dropped = e.lastDroppedMessages
        #expect(dropped % 2 == 0)
        #expect((dropped == 0) == (whole + 221 <= 4_096))
        var kept = r.messages
        kept.removeSubrange(prefix.count..<(prefix.count + dropped))
        #expect(kept.first == prefix.first && kept.last == r.messages.last)
        #expect(vocab.tokenize(try vocab.render(kept, addAssistant: true)).count == counts.promptTokens)
        if dropped > 0 {  // one exchange fewer would not have fit
            var oneMore = r.messages
            oneMore.removeSubrange(prefix.count..<(prefix.count + dropped - 2))
            #expect(vocab.tokenize(try vocab.render(oneMore, addAssistant: true)).count + 221 > 4_096)
        }
        #expect(e.lastPrefixUse == .built)  // her prefix is the prompt's start: read and saved as such
    }

    @Test func aTurnThatCannotFitWithItsReplyThrowsTooLongBeforeReading() throws {
        let e = try engine(nil)  // 512 tokens
        let huge = MindMessage(role: "user", content: String(repeating: "Tom ran. ", count: 60))
        let r = MindRequest(messages: prefix + [huge], prefixCount: prefix.count, sampling: .greedy(maxTokens: 220))
        #expect(throws: MindError.self) { try e.reply(r) { _ in true } }
        #expect(e.lastTurn == nil)
    }

    @Test func aGrammarMakesTheGreedyReplyOneJSONObjectAndEnds() throws {
        // The tiny model writes stories, not JSON, so a reply that parses is the grammar's doing. Its grammar is
        // bounded: the tiny model never closes an open-ended JSON string (it runs to max tokens), gemma3 does (below).
        let e = try engine(nil)
        let free = MindRequest(messages: prefix + [MindMessage(role: "user", content: "Tom")], prefixCount: 0, sampling: .greedy(maxTokens: 40))
        let (freeText, _, _) = try say(e, free)
        #expect((try? JSONSerialization.jsonObject(with: Data(freeText.utf8))) == nil)
        var r = free
        r.sampling.grammar = #"root ::= "{" " "? "\"name\"" " "? ":" " "? "\"" [a-zA-Z]{1,8} "\"" " "? "}""#
        r.sampling.maxTokens = 60
        let (text, _, stop) = try say(e, r)
        #expect(stop == .end)  // the grammar ended, so only the end of the turn was left
        let object = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]
        #expect(object?["name"] is String)
        // With the open JSON grammar the tiny model's reply so far is still JSON's shape: an object, no fences.
        r.sampling = .json(maxTokens: 30)
        let (open, _, _) = try say(e, r)
        #expect(open.hasPrefix("{") && !open.contains("```"))
        // A reply without a grammar after these is the same as before them.
        #expect(try say(e, free).0 == freeText)
    }

    // Her weights, in this serialized suite: the budget test reads llama.cpp's shared log, so no other load may overlap it.
    @Test(.enabled(if: FileManager.default.fileExists(atPath: TestModels.her)))
    func aConstrainedGreedyLearnReplyOnGemma3IsOneJSONObject() throws {
        let e = MindLlamaEngine(config: MindLlamaConfig(modelPath: TestModels.her, modelSHA256: TestModels.herSHA, stateFolder: nil,
                                                        contextTokens: 1024, batchTokens: 256))
        try e.load(compute: .cpu, threads: max(2, ProcessInfo.processInfo.activeProcessorCount))
        defer { e.unload() }
        #expect((e.budget?.kvBytes ?? 0) > 0)  // her KV lines are logged before a long stretch the log's cut drops
        // A made-up exchange in the shape of her memory's learn call: facts out as one JSON object.
        let messages = [
            MindMessage(role: "system", content: "Read the conversation and list the lasting facts the user said about themself. "
                        + "Answer with JSON only: {\"facts\": [\"...\"]}."),
            MindMessage(role: "user", content: "User: I moved to Lisbon last spring and I teach piano on Saturdays.\nAmika: Lisbon! Do you like it?"),
        ]
        var text = ""
        let (_, stop) = try e.reply(MindRequest(messages: messages, prefixCount: 0, sampling: .json(maxTokens: 160))) { text += $0; return true }
        #expect(stop == .end)
        let object = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]
        #expect(object != nil && !text.contains("```"))
        print("learn JSON on gemma3 4B:", text.replacingOccurrences(of: "\n", with: " "))
    }
    @Test func aGrammarLlamaCppCannotParseIsAnError() throws {
        let e = try engine(nil)
        var r = request("Tom", max: 4)
        r.sampling.grammar = "root ::= ("
        #expect(throws: MindError.badGrammar) { try e.reply(r) { _ in true } }
    }

    @Test func noPrefixReadsEverything() throws {
        let e = try engine(folder())
        let r = MindRequest(messages: [MindMessage(role: "user", content: "Tom")], prefixCount: 0, sampling: .greedy(maxTokens: 3))
        let (_, counts, _) = try say(e, r)
        #expect(e.lastPrefixUse == .none && counts.cachedTokens == 0 && counts.readTokens == counts.promptTokens)
        #expect(e.lastRestoreSeconds == 0 && e.lastPrefillSeconds > 0)  // a cold turn restores nothing
    }

    @Test func budgetComesFromLlamaCpp() throws {
        let e = try engine(nil)
        let budget = try #require(e.budget)
        #expect(budget.weightsBytes > 0 && budget.kvBytes > 0 && budget.computeBytes > 0)
    }

    @Test func unloadedEngineSaysSo() {
        let e = MindLlamaEngine(config: MindLlamaConfig(modelPath: "/nonexistent.gguf", modelSHA256: "", stateFolder: nil))
        #expect(throws: MindError.modelMissing("/nonexistent.gguf")) { try e.load(compute: .cpu, threads: 1) }
        #expect(e.loaded == nil)
    }

    /// speed-root: her thread count changes in place (llama_set_n_threads): nothing is reloaded, what she holds stays,
    /// and her words are the ones a model loaded on that count writes, greedy and for a seed.
    @Test func herThreadsChangeInPlaceAndHerWordsAreThoseOfAModelLoadedOnThatCount() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        var seeded = request("Tom saw a bird.", max: 24)
        seeded.sampling = .her(seed: 7)
        seeded.sampling.maxTokens = 24
        func words(_ e: MindLlamaEngine) throws -> [[Int32]] {
            try [request("Tom saw a bird.", max: 24), seeded].map { _ = try say(e, $0); return e.lastReplyTokens }
        }
        var one = MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: dir, contextTokens: 512, batchTokens: 64)
        one.reuseAcrossTurns = false
        let loadedOnOne = MindLlamaEngine(config: one)
        #expect(!loadedOnOne.setThreads(2) && loadedOnOne.threads == nil)  // not loaded: nothing to set
        try loadedOnOne.load(compute: .cpu, threads: 1)
        let onOne = try words(loadedOnOne)
        #expect(loadedOnOne.lastTurn?.threads == 1)
        let loadedOnTwo = try engine(dir)
        let onTwo = try words(loadedOnTwo)
        #expect(loadedOnTwo.lastTurn?.threads == 2)

        #expect(loadedOnOne.setThreads(2) && loadedOnOne.threads == 2)
        #expect(try words(loadedOnOne) == onTwo)
        #expect(loadedOnOne.lastTurn?.threads == 2)
        #expect(loadedOnOne.setThreads(1) && loadedOnOne.threads == 1)
        #expect(try words(loadedOnOne) == onOne)
        #expect(onOne.allSatisfy { !$0.isEmpty })
    }

    /// speed-root: the reply's record says how it was written: the longest wait between two tokens and the time its
    /// tokens spent in the caller's onToken, which is the caller's and not the engine's.
    @Test func theRecordSaysTheLongestGapAndTheCallersOwnTime() throws {
        let e = try engine(nil)
        var seen = 0
        _ = try e.reply(request("Tom saw a bird.", max: 8)) { _ in
            seen += 1
            if seen == 3 { Thread.sleep(forTimeInterval: 0.25) }  // the caller holds her engine's thread once
            return true
        }
        let record = try #require(e.lastTurn)
        #expect(record.generatedTokens == 8)
        #expect(try #require(record.onTokenMs) >= 250)
        #expect(try #require(record.maxGapMs) >= 250)  // the wait after the third token holds the caller's 0.25 s
        _ = try e.reply(request("Tom saw a bird.", max: 8)) { _ in true }
        #expect(try #require(e.lastTurn?.onTokenMs) < 250)
        _ = try e.reply(request("Tom saw a bird.", max: 1)) { _ in true }
        #expect(e.lastTurn?.maxGapMs == nil)  // one token: no gap
    }

    @Test func governorFollowsItsPolicysThreadsOnTheRealEngine() throws {
        let e = MindLlamaEngine(config: MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: nil, contextTokens: 512, batchTokens: 64))
        let mind = MindGovernor(engine: e, policy: MindPolicy(threads: 2, hotThreads: 1, gpuAvailable: false, cores: 3), appActive: false)
        #expect(try mind.load(.cpu, threads: 1) == .cpu)  // the pocket's count on 3 cores
        _ = try mind.reply(request("Hi", max: 4)) { _ in true }
        #expect(mind.lastTurn?.threads == 1)
        _ = try mind.reply(request("Hi", max: 4)) { _ in true }
        #expect(mind.lastTurn?.threads == 2)  // the policy's, with no reload
        #expect(mind.stats.loads == [.cpu])
    }

    /// speed-root: the checkup's whole-turn stages on the real engine. Cold pays the load and builds her prefix when
    /// no state file is there, and restores it when one is; primed (loaded ahead, her prefix read ahead) and warm read
    /// only their own words with no load. The same calls PhoneCheckup makes (CheckupHerTurn.prepare, .ask).
    @Test func theCheckupsWholeTurnStagesDoWhatTheirNamesSay() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        var config = MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: dir, contextTokens: 512, batchTokens: 64)
        config.reuseAcrossTurns = true
        let mind = MindGovernor(engine: MindLlamaEngine(config: config),
                                policy: MindPolicy(threads: 2, gpuAvailable: false), appActive: true)
        let prime = MindRequest(messages: prefix + [MindMessage(role: "user", content: "Hi")], prefixCount: prefix.count,
                                sampling: .greedy(maxTokens: 1))
        func run(_ stage: CheckupHerStage) throws -> CheckupHerTurnNumbers {
            try CheckupHerTurn.prepare(stage, governor: mind, prime: prime)
            return try CheckupHerTurn.ask(stage, governor: mind, prime: prime, ticket: nil)
        }
        let cold = try run(.cold)
        #expect(cold.record.prefixUse == .built && cold.record.loadMs != nil && cold.record.readTokens == cold.record.promptTokens)
        #expect(cold.firstWordMs >= (cold.record.loadMs ?? 0) + cold.record.firstTokenMs - 1)  // the load is in the wait
        #expect(CheckupHerTurn.prefixMs(cold.record) > 0 && CheckupHerTurn.readSpeed(cold.record) != nil)
        let primed = try run(.primed)
        #expect(primed.record.prefixUse == .reused && primed.record.loadMs == nil)
        #expect(primed.record.readTokens < cold.record.readTokens / 2 && mind.stats.primes == 1 && mind.stats.loadsAhead == 1)
        let warm = try run(.warm)
        #expect(warm.record.prefixUse == .reused && warm.record.loadMs == nil && warm.record.readTokens < cold.record.readTokens / 2)
        let again = try run(.cold)
        #expect(again.record.prefixUse == .restored && again.record.loadMs != nil && again.record.cachedTokens > 0)
        #expect(CheckupHerTurn.rows(.cold, again).count == 10)
    }

    @Test func governorDrivesTheRealEngineOnTheCPUInTheBackground() throws {
        let e = MindLlamaEngine(config: MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: nil, contextTokens: 512, batchTokens: 64))
        let mind = MindGovernor(engine: e, policy: MindPolicy(threads: 2, gpuAvailable: false), appActive: false)
        let (_, stop) = try mind.reply(request("Hi", max: 4)) { _ in true }
        #expect(e.loaded == .cpu && stop != .stopped)
    }
}

final class Box: @unchecked Sendable { var count = 0 }

@Suite("MindLlama: UTF-8 pieces")
struct MindLlamaUTF8Tests {
    @Test func aLogMarkHoldsWhenTheLogIsCut() {
        let log = MindLlamaLog()
        log.append(String(repeating: "x", count: MindLlamaLog.cap - 10))
        let mark = log.mark()
        log.append("llama_kv_cache: size = 1.00 MiB\n" + String(repeating: "y", count: 50))  // past the cap: the front is cut
        #expect(log.since(mark).hasPrefix("llama_kv_cache: size = 1.00 MiB"))
        #expect(log.since(log.mark()) == "")
    }

    @Test func systemInfoSaysWhatThisLlamaCppBuildUses() {
        #expect(MindLlamaEngine.systemInfo.contains("CPU :"))
    }

    @Test func bufferSizesOutliveTheLogsCut() {
        // Gemma's load logs past the cap after its KV lines: the budget read KV 0 (F-mind-27). Size lines stay.
        let log = MindLlamaLog()
        let mark = log.mark()
        log.append("llama_kv_cache:        CPU KV buffer size =    80.00 MiB\n")
        log.append(String(repeating: "z", count: MindLlamaLog.cap + 10))
        log.append("sched_reserve:        CPU compute buffer size =   542.53 MiB\n")
        #expect(!log.since(mark).contains("KV buffer"))
        let sizes = MindBudget.fromLlamaLog(log.sizeLines(since: mark))
        #expect(sizes.kv == 80 * 1_048_576 && sizes.compute == Int64(542.53 * 1_048_576))
        #expect(log.sizeLines(since: log.mark()) == "")
    }

    @Test func incompleteCharactersWaitForTheirLastByte() {
        let mi = Array("美".utf8)  // 3 bytes
        #expect(MindLlamaEngine.completeUTF8(Array(mi.prefix(2))) == ("", Array(mi.prefix(2))))
        #expect(MindLlamaEngine.completeUTF8(mi) == ("美", []))
        #expect(MindLlamaEngine.completeUTF8(Array("ab".utf8) + mi.prefix(1)) == ("ab", Array(mi.prefix(1))))
        #expect(MindLlamaEngine.completeUTF8([]) == ("", []))
        let emoji = Array("😊".utf8)
        #expect(MindLlamaEngine.completeUTF8(Array(emoji.prefix(3))).0 == "")
        #expect(MindLlamaEngine.completeUTF8(emoji).0 == "😊")
    }
}

/// A recorded greedy reply of a candidate on its real weights (MindBench on Linux, CPU, b13004; mind-next), as token
/// ids: what the engine's loop turned into text, the end token it stopped on left out.
struct CandidateStreams: Decodable {
    struct Stream: Decodable { let call: Int; let ids: [Int32]; let text: String }
    struct Candidate: Decodable { let gguf: String; let vocab: String; let end: String; let streams: [Stream] }
    let candidates: [Candidate]
}

@Suite("MindLlama: each candidate's own template, tokens and end (mind-next)", .enabled(if: TestModels.candidatesPresent && TestModels.present))
struct MindLlamaCandidateTests {
    static func vocabPath(_ name: String) -> String { TestModels.folder.appendingPathComponent(name).path }

    @Test func eachGGUFNamesItsOwnFormat() throws {
        #expect(try MindLlamaVocab(vocabOnlyFrom: TestModels.gemmaVocab).detected == .ollamaGemma3)
        #expect(try MindLlamaVocab(vocabOnlyFrom: TestModels.gemma4Vocab).detected == .gemma4)
        #expect(try MindLlamaVocab(vocabOnlyFrom: TestModels.qwen35Vocab).detected == .qwen35)
        #expect(MindLlamaConfig(modelPath: "x", modelSHA256: "y", stateFolder: nil).chatTemplate == .auto)
    }

    @Test func gemma3sFormatIsWordsToGemma4() throws {
        // Why Gemma 4 wrote `"Hey."<end_of_of_turn>`: gemma3's markers are not tokens of its vocabulary.
        let vocab = try MindLlamaVocab(vocabOnlyFrom: TestModels.gemma4Vocab)
        #expect(vocab.tokenize("<start_of_turn>", addSpecial: false).count > 1)
        #expect(vocab.tokenize("<|turn>", addSpecial: false).count == 1)
    }

    @Test func llamaCppCannotRenderGemma4sOwnTemplateSoGGUFModeFails() throws {
        // .gguf on Gemma 4 is an error (the engine raises it at load), never a reply in a wrong format
        let vocab = try MindLlamaVocab(vocabOnlyFrom: TestModels.gemma4Vocab)
        #expect(throws: MindError.self) {
            try vocab.render([MindMessage(role: "user", content: "Hi")], addAssistant: true, template: .gguf)
        }
    }

    @Test(arguments: [("gemma4-vocab.gguf", "<|turn>", "<turn|>"), ("qwen35-vocab.gguf", "<|im_start|>", "<|im_end|>")])
    func herTurnsAreTheModelsOwnTokensAndItsEndEndsHer(_ file: String, _ open: String, _ close: String) throws {
        let vocab = try MindLlamaVocab(vocabOnlyFrom: Self.vocabPath(file))
        let openID = vocab.tokenize(open, addSpecial: false), closeID = vocab.tokenize(close, addSpecial: false)
        #expect(openID.count == 1 && closeID.count == 1)
        #expect(vocab.isEndOfGeneration(closeID[0]))
        #expect(!vocab.isEndOfGeneration(openID[0]))
        let turns = try EvalTurns.load()
        let prefix = vocab.tokenize(try vocab.render(turns.prefix, addAssistant: false))
        #expect(prefix.count > 2000)
        for turn in turns.turns {
            let messages = turns.prefix + turn.tail
            let text = try vocab.render(messages, addAssistant: true)
            #expect(text == vocab.detected.render(messages, openReply: true))
            let ids = vocab.tokenize(text)
            // every message opens a turn and her reply opens one more (no replies of hers in a row here)
            #expect(ids.filter { $0 == openID[0] }.count == messages.count + 1, "call \(turn.call)")
            #expect(ids.filter { $0 == closeID[0] }.count == messages.count, "call \(turn.call)")
            let bos = vocab.tokenize("", addSpecial: true)  // [BOS] when the GGUF adds one (Gemma 4), else none (Qwen3.5)
            #expect(bos.count <= 1 && Array(ids.prefix(bos.count)) == bos)
            if let b = bos.first { #expect(ids.filter { $0 == b }.count == 1) }
            #expect(MindPrefixCache.plan(prompt: ids, prefix: prefix).restore, "call \(turn.call)")
        }
    }

    @Test func recordedRepliesBecomeTextAndStopOnTheModelsEnd() throws {
        let url = try #require(TestModels.fixture("candidate_streams.json"))
        let recorded = try JSONDecoder().decode(CandidateStreams.self, from: Data(contentsOf: url))
        #expect(Set(recorded.candidates.map(\.vocab)) == ["gemma4-vocab.gguf", "qwen35-vocab.gguf"])
        for candidate in recorded.candidates {
            let vocab = try MindLlamaVocab(vocabOnlyFrom: Self.vocabPath(candidate.vocab))
            let end = vocab.tokenize(candidate.end, addSpecial: false)
            #expect(end.count == 1 && vocab.isEndOfGeneration(end[0]), "\(candidate.gguf)")
            #expect(!candidate.streams.isEmpty)
            for stream in candidate.streams {
                // the engine's loop: no end token inside her reply, each token's bytes, whole characters out
                #expect(!stream.ids.contains { vocab.isEndOfGeneration($0) }, "\(candidate.gguf) call \(stream.call)")
                var text = "", pending: [UInt8] = []
                for id in stream.ids {
                    pending += vocab.pieceBytes(id)
                    let (out, rest) = MindLlamaEngine.completeUTF8(pending)
                    text += out; pending = rest
                }
                #expect(pending.isEmpty)
                #expect(text == stream.text, "\(candidate.gguf) call \(stream.call)")
                #expect(text.hasPrefix("[") && text.count > 10, "\(candidate.gguf) call \(stream.call): \(text)")
                #expect(!text.contains("turn") && !text.contains("im_end"), "no turn marker written as words: \(text)")
            }
        }
    }
}
