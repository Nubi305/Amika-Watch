import Foundation
import Testing
@testable import AmikaCore

@Suite("Her mind: hashes, seeds, the prefix cache's key, the memory budget")
struct MindTests {
    @Test func sha256MatchesKnownVectors() {
        #expect(MindHash.sha256Hex([]) == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect(MindHash.sha256Hex(Array("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        // Several blocks (1000 bytes), from Python's hashlib.
        #expect(MindHash.sha256Hex([UInt8](repeating: 0x61, count: 1000)) == "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3")
        // Token ids as little-endian int32 (Python: struct.pack('<3i', 2, 105, -1)).
        #expect(MindHash.tokensHex([2, 105, -1]) == "bcf42dc746c11fd35207819f04c29c779d8606e50e4583674f660c901f1ad9a8")
    }

    @Test func evalSeedIsTheHarnessSeed() {
        // harness.seed_for(case_id, turn_index, base), computed with Python.
        #expect(MindSampling.evalSeed(caseID: "greet-01", turn: 0, base: 1) == 82_289_148)
        #expect(MindSampling.evalSeed(caseID: "heldout/stop-03", turn: 4, base: 2) == 4_264_198)
    }

    @Test func herSamplingIsTheBrainsSettings() {
        let s = MindSampling.her(seed: 7)
        #expect(s.temperature == 0.8 && s.maxTokens == 220 && s.seed == 7)
        #expect(MindSampling.greedy().temperature == 0)
    }

    @Test func onlyTheLearnCallsSamplingHasAGrammar() throws {
        #expect(MindSampling.her(seed: 1).grammar == nil && MindSampling.greedy().grammar == nil)
        let json = MindSampling.json(maxTokens: 300)
        #expect(json.grammar == MindSampling.jsonObjectGrammar && json.temperature == 0 && json.maxTokens == 300)
        #expect(MindSampling.jsonObjectGrammar.hasPrefix("root   ::= object\n"))
        // A sampling saved before the grammar existed reads back with none.
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(MindSampling.her(seed: 7))) as! [String: Any]
        old.removeValue(forKey: "grammar")
        let read = try JSONDecoder().decode(MindSampling.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(read == MindSampling.her(seed: 7))
    }

    @Test func requestClampsItsPrefixCount() {
        let m = [MindMessage(role: "system", content: "a"), MindMessage(role: "user", content: "b")]
        #expect(MindRequest(messages: m, prefixCount: 9, sampling: .greedy()).prefixCount == 2)
        #expect(MindRequest(messages: m, prefixCount: -1, sampling: .greedy()).prefixCount == 0)
        #expect(MindRequest(messages: m, prefixCount: 1, sampling: .greedy()).prefix == [m[0]])
    }

    @Test func prefixKeyChangesWithModelPrefixAndEngine() {
        let base = MindPrefixKey(modelSHA256: "882E8D2DB44DC554", prefixTokens: [2, 105, 2364], engine: "b13004", layout: "ctx4096-f16")
        #expect(base.modelSHA256 == "882e8d2db44dc554")
        #expect(base.fileName.hasPrefix("prefix-882e8d2db44dc554-") && base.fileName.hasSuffix(".llstate"))
        let otherModel = MindPrefixKey(modelSHA256: "0000000000000000", prefixTokens: [2, 105, 2364], engine: "b13004", layout: "ctx4096-f16")
        let otherPrefix = MindPrefixKey(modelSHA256: "882e8d2db44dc554", prefixTokens: [2, 105, 2365], engine: "b13004", layout: "ctx4096-f16")
        let otherEngine = MindPrefixKey(modelSHA256: "882e8d2db44dc554", prefixTokens: [2, 105, 2364], engine: "b13005", layout: "ctx4096-f16")
        let otherLayout = MindPrefixKey(modelSHA256: "882e8d2db44dc554", prefixTokens: [2, 105, 2364], engine: "b13004", layout: "ctx8192-f16")
        let names = Set([base, otherModel, otherPrefix, otherEngine, otherLayout].map(\.fileName))
        #expect(names.count == 5)
    }

    @Test func staleStatesAreTheOtherPrefixFiles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mind-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let keep = MindPrefixKey(modelSHA256: "aa", prefixTokens: [1], engine: "b1", layout: "x")
        let old = MindPrefixKey(modelSHA256: "aa", prefixTokens: [2], engine: "b1", layout: "x")
        for name in [keep.fileName, old.fileName, "her-model.gguf", "notes.txt"] {
            FileManager.default.createFile(atPath: folder.appendingPathComponent(name).path, contents: Data([1]))
        }
        #expect(MindPrefixCache.stale(in: folder, keeping: keep).map(\.lastPathComponent) == [old.fileName])
        #expect(MindPrefixCache.url(for: keep, in: folder).lastPathComponent == keep.fileName)
    }

    @Test func prefixPlanRestoresOnlyAnExactTokenPrefix() {
        #expect(MindPrefixCache.plan(prompt: [2, 5, 6, 7, 8], prefix: [2, 5, 6]) == MindPrefixPlan(restore: true, newTokens: [7, 8]))
        // Her persona changed: the prompt no longer starts with the saved tokens.
        #expect(MindPrefixCache.plan(prompt: [2, 5, 9, 7, 8], prefix: [2, 5, 6]) == MindPrefixPlan(restore: false, newTokens: [2, 5, 9, 7, 8]))
        // Nothing after the prefix: read it all (there must be a token to sample from).
        #expect(MindPrefixCache.plan(prompt: [2, 5, 6], prefix: [2, 5, 6]).restore == false)
        #expect(MindPrefixCache.plan(prompt: [2, 5], prefix: []).restore == false)
    }

    @Test func gemma3KVFor4KContextFollowsLlamaCppsLayout() {
        let shape = MindBudget.Shape.gemma3_4b
        #expect(shape.slidingLayers == 29)  // layers 5, 11, 17, 23, 29 are global
        // 5 global layers x 4096 cells + 29 sliding x 1536 cells, 4 heads x (256 + 256) x 2 bytes a cell.
        let kv = MindBudget.kvBytes(shape: shape, contextTokens: 4096)
        #expect(kv == 4096 * (5 * 4096 + 29 * 1536))
        #expect(kv == 266_338_304)  // 254 MiB
        // No window: every layer keeps every cell.
        let full = MindBudget.Shape(layers: 2, kvHeads: 1, keyLength: 4, valueLength: 4)
        #expect(MindBudget.kvBytes(shape: full, contextTokens: 10) == 2 * 10 * 16)
    }

    @Test func gemma3BudgetFitsTheCeiling() {
        // The Q4_K_M file (2,489,757,856 bytes), KV for 4K, and a compute buffer of 600 MiB (above what llama.cpp
        // logs for it on the CPU; MindLlamaTests reads the real number).
        let budget = MindBudget(weightsBytes: 2_489_757_856, kvBytes: MindBudget.kvBytes(shape: .gemma3_4b, contextTokens: 4096),
                                computeBytes: 600 * 1_048_576, otherBytes: 100 * 1_048_576)
        #expect(budget.totalBytes < MindBudget.ceilingBytes)
    }

    @Test func llamaLogBufferSizesAreSummed() {
        let log = """
        llama_kv_cache:        CPU KV buffer size =    80.00 MiB
        llama_kv_cache_iswa: creating SWA KV cache, size = 1536 cells
        llama_kv_cache:        CPU KV buffer size =   174.00 MiB
        sched_reserve:        CPU compute buffer size =   517.12 MiB
        """
        let (kv, compute) = MindBudget.fromLlamaLog(log)
        #expect(kv == 254 * 1_048_576)
        #expect(compute == Int64(517.12 * 1_048_576))
    }

    @Test func metalIsReadFromTheBufferLinesOnly() {
        let cpu = """
        load_tensors:   CPU_Mapped model buffer size =  2368.00 MiB
        load_tensors:   CPU_REPACK model buffer size =   100.00 MiB
        llama_kv_cache:        CPU KV buffer size =    80.00 MiB
        sched_reserve:        CPU compute buffer size =   517.12 MiB
        ggml_metal_init: found device: Apple A19 Pro GPU
        """
        #expect(!MindBudget.metalInLlamaLog(cpu))  // a Metal device found is not Metal used
        #expect(MindBudget.metalInLlamaLog(cpu + "\nllama_kv_cache:       MTL0 KV buffer size =    80.00 MiB"))
        #expect(MindBudget.metalInLlamaLog("load_tensors:  MTL0_Mapped model buffer size =  2368.00 MiB"))
        #expect(MindBudget.metalInLlamaLog("llama_context:      Metal compute buffer size =   517.12 MiB"))
        #expect(!MindBudget.metalInLlamaLog(""))
        // No buffer line at all: unknown, not off.
        #expect(MindBudget.metalReadFromLlamaLog("") == nil)
        #expect(MindBudget.metalReadFromLlamaLog("ggml_metal_init: found device: Apple A19 Pro GPU") == nil)
        #expect(MindBudget.metalReadFromLlamaLog(cpu) == false)
        #expect(MindBudget.metalReadFromLlamaLog("load_tensors:  MTL0_Mapped model buffer size =  2368.00 MiB") == true)
    }
}

@Suite("Her prompt in Ollama's gemma3 template")
struct MindChatTemplateTests {
    let messages = [MindMessage(role: "system", content: "  Be kind.  "), MindMessage(role: "user", content: "Hi there"),
                    MindMessage(role: "assistant", content: "Hello!"), MindMessage(role: "user", content: "How was the walk?")]

    @Test func systemIsItsOwnTurnAndNothingIsTrimmed() {
        let text = MindChatTemplate.ollamaGemma3(messages, openReply: true)
        #expect(text == "<start_of_turn>user\n  Be kind.  <end_of_turn>\n<start_of_turn>user\nHi there<end_of_turn>\n"
            + "<start_of_turn>model\nHello!<end_of_turn>\n<start_of_turn>user\nHow was the walk?<end_of_turn>\n<start_of_turn>model\n")
    }

    @Test func aLastReplyOfHersStaysOpen() {
        let text = MindChatTemplate.ollamaGemma3(Array(messages.prefix(3)), openReply: true)
        #expect(text.hasSuffix("<start_of_turn>model\nHello!"))
    }

    @Test func thePrefixIsATextPrefixOfTheTurn() {
        let prefix = MindChatTemplate.ollamaGemma3(Array(messages.prefix(3)), openReply: false)
        #expect(MindChatTemplate.ollamaGemma3(messages, openReply: true).hasPrefix(prefix))
        #expect(prefix.hasSuffix("Hello!<end_of_turn>\n"))
    }
}

@Suite("Her prefix state goes with Delete All")
struct MindDeleteAllTests {
    @Test func wipeThisPhoneDeletesHerPrefixState() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let start = try #require(model.range(of: "func wipeThisPhone("))
        let body = model[start.upperBound...].prefix { _ in true }
        let end = body.range(of: "\n    }\n")?.lowerBound ?? body.endIndex
        #expect(body[..<end].contains("PhoneMindFiles.deleteAll()"))
        let mind = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneMind.swift"), encoding: .utf8)
        // PhoneMindFiles stands outside `#if canImport(MindLlama)`: Delete All compiles whatever is linked.
        let files = try #require(mind.range(of: "enum PhoneMindFiles"))
        let gate = try #require(mind.range(of: "#if canImport(MindLlama)"))
        #expect(files.lowerBound < gate.lowerBound)
        // Review P-2: deleteAll also has each live mind forget her last prompt, through its governor (tested in
        // MindGovernorStatusTests); PhoneMind registers itself when it is made.
        let deleteAll = try #require(mind.range(of: "static func deleteAll()"))
        let deleteAllBody = mind[deleteAll.upperBound...].prefix(400)
        #expect(deleteAllBody.contains("removeFolder()") && deleteAllBody.contains("minds"))
        #expect(mind.contains("PhoneMindFiles.register") && mind.contains("forget(files: PhoneMindFiles.removeFolder)"))
        #expect(DeleteAll.knownStoringCalls["AmikaPhone/Services/PhoneMind.swift FileManager.default.urls(for:"] == .mindState)
    }
}

@Suite("The Lab switch for the learn call's own context")
struct MindLearnContextTests {
    @Test func nothingWhenOffAndFiveHundredTwelveWhenOn() {
        #expect(MindLearnContext.contextTokens(on: false) == 0)
        #expect(MindLearnContext.contextTokens(on: true) == 512)
    }

    /// Made-up sizes: an 8 GB and a 12 GB iPhone count a little under their names, a 6 GB one too.
    @Test func untouchedItIsOnOnlyWhereTheIPhoneHasTheMemory() throws {
        let gb: UInt64 = 1 << 30
        #expect(MindLearnContext.isOn(stored: nil, physicalMemory: 12 * gb - 300 << 20))
        #expect(MindLearnContext.isOn(stored: nil, physicalMemory: 8 * gb - 500 << 20))
        #expect(MindLearnContext.isOn(stored: nil, physicalMemory: MindLearnContext.memoryForOwnContext))
        #expect(!MindLearnContext.isOn(stored: nil, physicalMemory: MindLearnContext.memoryForOwnContext - 1))
        #expect(!MindLearnContext.isOn(stored: nil, physicalMemory: 6 * gb - 100 << 20))
        #expect(!MindLearnContext.isOn(stored: nil, physicalMemory: 4 * gb))
        let defaults = try #require(UserDefaults(suiteName: "mind-learn-context-\(UUID().uuidString)"))
        #expect(MindLearnContext.stored(defaults) == nil)
    }

    @Test func onceTheLabsSwitchWasTouchedItDecidesEitherWay() throws {
        let gb: UInt64 = 1 << 30
        #expect(!MindLearnContext.isOn(stored: false, physicalMemory: 12 * gb))
        #expect(MindLearnContext.isOn(stored: true, physicalMemory: 4 * gb))
        let name = "mind-learn-context-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(false, forKey: MindLearnContext.defaultsKey)
        #expect(MindLearnContext.stored(defaults) == false)
        defaults.set(true, forKey: MindLearnContext.defaultsKey)
        #expect(MindLearnContext.stored(defaults) == true)
    }

    @Test func herMindOnThePhoneReadsTheSwitchWhenItIsMade() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let mind = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneMind.swift"), encoding: .utf8)
        let made = try #require(mind.range(of: "init(model: Model"))
        let body = mind[made.upperBound...].prefix(900)
        #expect(body.contains("MindLearnContext.contextTokens(on: MindLearnContext.isOnHere())"))
        #expect(body.contains("config.sideSequence = side > 0") && body.contains("config.sideContextTokens = side"))
    }
}
