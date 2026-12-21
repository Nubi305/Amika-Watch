import Foundation
import Testing
@testable import AmikaCore

/// Gemma 4's (E2B, E4B, 12B), Qwen3.5's and Ministral 3's chat templates in Swift against the GGUFs' own Jinja (tools/mind/template_renders.py
/// renders Fixtures/chat_templates.json from tools/mind/templates/*.jinja): the eval's 50 recorded turns by SHA-256,
/// edge cases by text, and her prefix a text prefix of every turn (the prefix cache depends on it).
@Suite("Her prompt in Gemma 4's (E2B, E4B, 12B), Qwen3.5's and Ministral 3's own templates")
struct MindChatTemplateGGUFTests {
    struct Fixture: Decodable {
        struct Turn: Decodable { let call: Int; let sha256: String }
        struct Case: Decodable { let messages: [MindMessage]; let text: String }
        struct Template: Decodable { let template_sha256: String; let turns: [Turn]; let cases: [Case] }
        let templates: [String: Template]
    }

    struct EvalTurns: Decodable {
        struct Turn: Decodable { let call: Int; let tail: [MindMessage] }
        let prefix: [MindMessage]
        let turns: [Turn]
    }

    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    func fixture() throws -> Fixture {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/chat_templates", withExtension: "json"))
        return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
    }

    func evalTurns() throws -> EvalTurns {
        let url = Self.repo.appendingPathComponent("AmikaCore/MindLlama/Tests/MindLlamaTests/Fixtures/eval_turns.json")
        return try JSONDecoder().decode(EvalTurns.self, from: Data(contentsOf: url))
    }

    @Test(arguments: [MindChatTemplate.gemma4, .gemma4Unified, .qwen35, .mistral3])
    func theEvalsTurnsRenderAsTheGGUFsJinja(_ format: MindChatTemplate) throws {
        let reference = try #require(try fixture().templates[format.rawValue])
        let turns = try evalTurns()
        #expect(reference.turns.count == turns.turns.count)
        for (turn, want) in zip(turns.turns, reference.turns) {
            #expect(turn.call == want.call)
            let text = try #require(format.render(turns.prefix + turn.tail, openReply: true))
            #expect(MindHash.sha256Hex(Array(text.utf8)) == want.sha256, "call \(turn.call)")
        }
    }

    @Test(arguments: [MindChatTemplate.gemma4, .gemma4Unified, .qwen35, .mistral3])
    func edgeCasesRenderAsTheGGUFsJinja(_ format: MindChatTemplate) throws {
        let reference = try #require(try fixture().templates[format.rawValue])
        #expect(!reference.cases.isEmpty)
        for c in reference.cases {
            #expect(format.render(c.messages, openReply: true) == c.text)
        }
    }

    @Test(arguments: [MindChatTemplate.ollamaGemma3, .gemma4, .gemma4Unified, .qwen35, .mistral3])
    func herPrefixIsATextPrefixOfEveryTurn(_ format: MindChatTemplate) throws {
        let turns = try evalTurns()
        let prefix = try #require(format.render(turns.prefix, openReply: false))
        #expect(!prefix.isEmpty)
        for turn in turns.turns {
            #expect(try #require(format.render(turns.prefix + turn.tail, openReply: true)).hasPrefix(prefix), "call \(turn.call)")
        }
    }

    @Test func theTemplatesAreThePinnedGGUFsOwn() throws {
        // gemma4: F-phone-17's 0a2c8073c878 (both Gemma 4 files); qwen35: the pinned Qwen3.5-4B Q4_K_M's;
        // gemma4-unified: Gemma 4 12B's (Google's QAT Q4_0 and ggml-org's Q4_0 alike); mistral3: the pinned
        // Ministral-3-8B-Instruct-2512 Q4_K_M's.
        let want = ["gemma4": "0a2c8073c878ab1da004bee933a998606537bbb62016310352c7285c3f01c5b5",
                    "gemma4-unified": "ae53464bf3be25802b3a5b37def7fd89667067d7577049b3b2d74c4d8de4c6d4",
                    "qwen35": "7f0e529032c25183bcd66c7f238da2d377f43be754a94e2725a58c4e16d2ed67",
                    "mistral3": "749c9389522945c616d66276cda637639fe83ed4c865eb5bb6dcff7bc7fa34c1"]
        let fixture = try fixture()
        for (name, sha) in want {
            #expect(fixture.templates[name]?.template_sha256 == sha)
            let jinja = try Data(contentsOf: Self.repo.appendingPathComponent("tools/mind/templates/\(name).jinja"))
            #expect(MindHash.sha256Hex(Array(jinja)) == sha)
        }
    }

    @Test func eachGGUFsTemplateIsDetected() throws {
        let dir = Self.repo.appendingPathComponent("tools/mind/templates")
        #expect(MindChatTemplate.detect(ggufTemplate: try String(contentsOf: dir.appendingPathComponent("gemma4.jinja"), encoding: .utf8)) == .gemma4)
        #expect(MindChatTemplate.detect(ggufTemplate: try String(contentsOf: dir.appendingPathComponent("gemma4-unified.jinja"), encoding: .utf8)) == .gemma4Unified)
        #expect(MindChatTemplate.detect(ggufTemplate: try String(contentsOf: dir.appendingPathComponent("qwen35.jinja"), encoding: .utf8)) == .qwen35)
        #expect(MindChatTemplate.detect(ggufTemplate: try String(contentsOf: dir.appendingPathComponent("mistral3.jinja"), encoding: .utf8)) == .mistral3)
        // gemma3's own (llama.cpp's "gemma" family), none, and anything else: Ollama's gemma3, what the eval scored
        #expect(MindChatTemplate.detect(ggufTemplate: "{{ bos_token }}<start_of_turn>user\n...") == .ollamaGemma3)
        #expect(MindChatTemplate.detect(ggufTemplate: nil) == .ollamaGemma3)
        #expect(MindChatTemplate.detect(ggufTemplate: "<|im_start|>{{ role }}") == .ollamaGemma3)
        #expect(MindChatTemplate.auto.render([], openReply: true) == nil)
        #expect(MindChatTemplate.gguf.render([], openReply: true) == nil)
    }

    @Test func gemma3sRenderIsUnchanged() {
        let messages = [MindMessage(role: "system", content: "  Be kind.  "), MindMessage(role: "user", content: "Hi")]
        #expect(MindChatTemplate.ollamaGemma3.render(messages, openReply: true)
            == MindChatTemplate.ollamaGemma3(messages, openReply: true))
    }

    @Test func ministralWritesNoDefaultPromptOfItsOwn() {
        // Without a system message first, the Jinja writes "You are Ministral-3-8B-Instruct-2512 ... Le Chat"; her
        // render writes no system prompt at all, so she is never given another name.
        let text = MindChatTemplate.mistral3([MindMessage(role: "user", content: "Hi")], openReply: true)
        #expect(text == "[INST]Hi[/INST]")
        #expect(!text.contains("Ministral") && !text.contains("Le Chat"))
    }

    @Test func ministralFoldsMessagesOnTheSameSideIntoOneTurn() {
        // The Jinja refuses these; her render keeps user and assistant alternating instead of failing.
        let messages = [MindMessage(role: "system", content: "Be kind."), MindMessage(role: "user", content: "Hi"),
                        MindMessage(role: "system", content: "It is evening."), MindMessage(role: "assistant", content: "One."),
                        MindMessage(role: "assistant", content: "Two."), MindMessage(role: "tool", content: "x"),
                        MindMessage(role: "user", content: "And?")]
        #expect(MindChatTemplate.mistral3(messages, openReply: true)
            == "[SYSTEM_PROMPT]Be kind.[/SYSTEM_PROMPT][INST]Hi\n\nIt is evening.[/INST]One.\n\nTwo.</s>[INST]And?[/INST]")
        #expect(MindChatTemplate.mistral3([], openReply: true) == "")
    }

    @Test func gemma4TwelveBOpensHerReplyPastAnEmptyThought() {
        // Her reply opens after the block the 12B otherwise writes itself; her prefix (no reply opened) is gemma4's.
        let messages = [MindMessage(role: "system", content: "Be kind."), MindMessage(role: "user", content: "Hi")]
        #expect(MindChatTemplate.gemma4Unified.render(messages, openReply: true)
            == MindChatTemplate.gemma4(messages, openReply: true) + "<|channel>thought\n<channel|>")
        #expect(MindChatTemplate.gemma4Unified.render(messages, openReply: false)
            == MindChatTemplate.gemma4(messages, openReply: false))
    }
}
