import Foundation

/// How her messages become the text the model reads.
/// - `ollamaGemma3`: Ollama's gemma3 template (what the character eval and the Mac run): every system or user
///   message its own user turn, contents untouched, her reply opened after a last user turn, a last reply of hers
///   left open. The judge is token parity with Ollama, so this is what a gemma3 GGUF gets.
/// - `gemma4`: Gemma 4's own template (the GGUF's Jinja, `<|turn>role ... <turn|>`), thinking off. llama.cpp's
///   llama_chat_apply_template does not know it, and Gemma 4 fed the gemma3 format writes its markers as words
///   (mind-next: `"Hey."<end_of_of_turn>`).
/// - `gemma4Unified`: Gemma 4 12B's template (model type gemma4_unified), thinking off: `gemma4` with her reply opened
///   by an empty thought block, `<|turn>model\n<|channel>thought\n<channel|>`. Without the block, the 12B writes it
///   into her reply itself (mind-up run 50726284962: format and unspeakable on 178 of 182 replies).
/// - `qwen35`: Qwen3.5's own template (ChatML), thinking off: her reply opens with an empty `<think>` block, as the
///   GGUF's Jinja does when enable_thinking is not set.
/// - `mistral3`: Ministral 3's own template (`[SYSTEM_PROMPT]...[/SYSTEM_PROMPT][INST]...[/INST]reply</s>`), no tools.
/// - `gguf`: the GGUF's own template as llama.cpp renders it (for gemma3 it trims each message and folds the
///   system prompt into the first user turn: not what the eval scored).
/// - `auto`: the engine picks one of the above from the GGUF's own template when it loads (`detect`).
///
/// For every Swift-rendered format, `openReply` false renders the messages as the start of a longer conversation (no
/// message is the last one): her prefix, which is then a text prefix of every turn that starts with it.
public enum MindChatTemplate: String, Sendable, Codable, CaseIterable {
    case ollamaGemma3 = "ollama-gemma3"
    case gemma4
    case gemma4Unified = "gemma4-unified"
    case qwen35
    case mistral3
    case gguf
    case auto

    /// The format for a GGUF whose chat template (tokenizer.chat_template) is `ggufTemplate`: Gemma 4's turn
    /// markers, Qwen3.5's ChatML with a think block, Ministral 3's `[SYSTEM_PROMPT]` and `[INST]`, or else (gemma3, none, any other) Ollama's gemma3 template, which
    /// is what the eval scored. Never `.auto`.
    public static func detect(ggufTemplate: String?) -> MindChatTemplate {
        guard let t = ggufTemplate else { return .ollamaGemma3 }
        if t.contains("<|turn>") && t.contains("<turn|>") {
            // The 12B's Jinja writes the empty thought block itself when thinking is off; E2B's and E4B's do not.
            return t.contains("'<|channel>thought\\n<channel|>'") ? .gemma4Unified : .gemma4
        }
        if t.contains("<|im_start|>") && t.contains("<think>") { return .qwen35 }
        if t.contains("[SYSTEM_PROMPT]") && t.contains("[INST]") { return .mistral3 }
        return .ollamaGemma3
    }

    /// The text for `messages` in this format, BOS left to the tokenizer; nil for `gguf` and `auto`, which the
    /// engine renders (llama.cpp) or resolves first.
    public func render(_ messages: [MindMessage], openReply: Bool) -> String? {
        switch self {
        case .ollamaGemma3: return Self.ollamaGemma3(messages, openReply: openReply)
        case .gemma4: return Self.gemma4(messages, openReply: openReply)
        case .gemma4Unified: return Self.gemma4(messages, openReply: openReply) + (openReply ? "<|channel>thought\n<channel|>" : "")
        case .qwen35: return Self.qwen35(messages, openReply: openReply)
        case .mistral3: return Self.mistral3(messages, openReply: openReply)
        case .gguf, .auto: return nil
        }
    }

    /// Ollama's gemma3 template in Swift:
    ///
    ///     {{- range $i, $_ := .Messages }}
    ///     {{- $last := eq (len (slice $.Messages $i)) 1 }}
    ///     {{- if or (eq .Role "user") (eq .Role "system") }}<start_of_turn>user
    ///     {{ .Content }}<end_of_turn>
    ///     {{ if $last }}<start_of_turn>model
    ///     {{ end }}
    ///     {{- else if eq .Role "assistant" }}<start_of_turn>model
    ///     {{ .Content }}{{ if not $last }}<end_of_turn>
    ///     {{ end }}
    ///     {{- end }}
    ///     {{- end }}
    ///
    /// `openReply` false renders the messages as the start of a longer conversation (no message is the last one):
    /// her prefix, which is then a text prefix of every turn that starts with it. BOS is the tokenizer's to add.
    public static func ollamaGemma3(_ messages: [MindMessage], openReply: Bool) -> String {
        var out = ""
        for (i, message) in messages.enumerated() {
            let last = openReply && i == messages.count - 1
            switch message.role {
            case "user", "system":
                out += "<start_of_turn>user\n" + message.content + "<end_of_turn>\n"
                if last { out += "<start_of_turn>model\n" }
            case "assistant":
                out += "<start_of_turn>model\n" + message.content
                if !last { out += "<end_of_turn>\n" }
            default:
                continue  // Ollama's template renders no other role
            }
        }
        return out
    }

    /// Gemma 4's template (ggml-org gemma-4-E2B/E4B-it GGUF, chat template 0a2c8073c878) for plain-text messages,
    /// thinking off, no tools: a first system message is the system turn; every message is `<|turn>role\n` + its
    /// content trimmed (hers with any `<|channel>...<channel|>` thought cut out) + `<turn|>\n`, assistant as
    /// `model`; replies of hers in a row share one turn; her reply opened with `<|turn>model\n`. Checked against the
    /// Jinja's own renders of the eval's turns (MindChatTemplateTests).
    public static func gemma4(_ messages: [MindMessage], openReply: Bool) -> String {
        var out = ""
        var rest = messages[...]
        if let first = rest.first, first.role == "system" || first.role == "developer" {
            out += "<|turn>system\n" + jinjaTrim(first.content) + "<turn|>\n"
            rest = rest.dropFirst()
        }
        var previous: String?
        for (offset, message) in rest.enumerated() {
            let index = rest.startIndex + offset
            let role = message.role == "assistant" ? "model" : message.role
            if !(role == "model" && previous == "assistant") { out += "<|turn>" + role + "\n" }
            out += role == "model" ? stripThinking(message.content) : jinjaTrim(message.content)
            let next = index + 1 < rest.endIndex ? rest[index + 1].role : nil
            if !(role == "model" && next == "assistant") { out += "<turn|>\n" }
            previous = message.role
        }
        if openReply { out += "<|turn>model\n" }
        return out
    }

    /// Qwen3.5's template (unsloth Qwen3.5-4B GGUF) for plain-text messages, thinking off, no tools:
    /// `<|im_start|>role\n` + content trimmed + `<|im_end|>\n`; her replies before the last user message bare (a
    /// `</think>` in one: only what follows it), her replies after it with their think block; her reply opened with
    /// `<|im_start|>assistant\n<think>\n\n</think>\n\n`. With `openReply` false no message is after the last user one
    /// (the start of a longer conversation).
    public static func qwen35(_ messages: [MindMessage], openReply: Bool) -> String {
        let lastUser = openReply ? (messages.lastIndex { $0.role == "user" } ?? -1) : messages.count
        var out = ""
        for (i, message) in messages.enumerated() {
            var content = jinjaTrim(message.content)
            switch message.role {
            case "assistant":
                var reasoning = ""
                if let close = content.range(of: "</think>") {
                    let before = String(content[..<close.lowerBound])
                    reasoning = String(before.components(separatedBy: "<think>").last ?? "")
                    reasoning = String(reasoning.drop { $0 == "\n" }.reversed().drop { $0 == "\n" }.reversed())
                    content = String((content.components(separatedBy: "</think>").last ?? "").drop { $0 == "\n" })
                }
                out += "<|im_start|>assistant\n"
                if i > lastUser { out += "<think>\n" + jinjaTrim(reasoning) + "\n</think>\n\n" }
                out += content + "<|im_end|>\n"
            default:
                out += "<|im_start|>" + message.role + "\n" + content + "<|im_end|>\n"
            }
        }
        if openReply { out += "<|im_start|>assistant\n<think>\n\n</think>\n\n" }
        return out
    }

    /// Ministral 3's template (mistralai Ministral-3-3B/8B-Instruct-2512 GGUF) for plain-text messages, no tools:
    /// a first system message as `[SYSTEM_PROMPT]` + content + `[/SYSTEM_PROMPT]`; each user message as `[INST]` +
    /// content + `[/INST]`; each reply of hers as its content + `</s>`. Contents are not trimmed (the Jinja does not
    /// trim them). Her reply is opened by the `[/INST]` before it, so `openReply` adds nothing.
    ///
    /// Two places differ from the Jinja, both on input it refuses or that her prompts never have:
    /// - With no system message first, the Jinja writes Mistral's own default system prompt ("You are
    ///   Ministral-3-8B-Instruct-2512 ... Le Chat"). That would give her another name, so nothing is written.
    /// - The Jinja raises an error unless user and assistant messages alternate. Here, messages on the same side in a
    ///   row share one turn instead, joined by a blank line: a later system message and the user messages around it
    ///   in one `[INST]`, her replies in a row in one reply.
    public static func mistral3(_ messages: [MindMessage], openReply: Bool) -> String {
        var out = ""
        var rest = messages[...]
        if let first = rest.first, first.role == "system" {
            out += "[SYSTEM_PROMPT]" + first.content + "[/SYSTEM_PROMPT]"
            rest = rest.dropFirst()
        }
        var turns: [(hers: Bool, parts: [String])] = []
        for message in rest {
            let hers: Bool
            switch message.role {
            case "assistant": hers = true
            case "user", "system": hers = false
            default: continue  // the Jinja's only other role is tool, which her mind never sends
            }
            if let last = turns.last, last.hers == hers {
                turns[turns.count - 1].parts.append(message.content)
            } else {
                turns.append((hers, [message.content]))
            }
        }
        for turn in turns {
            let text = turn.parts.joined(separator: "\n\n")
            out += turn.hers ? text + "</s>" : "[INST]" + text + "[/INST]"
        }
        return out
    }

    /// Jinja's `trim`: Python's str.strip(), whitespace at both ends.
    static func jinjaTrim(_ s: String) -> String {
        let scalars = s.unicodeScalars
        guard let start = scalars.firstIndex(where: { !$0.properties.isWhitespace }),
              let end = scalars.lastIndex(where: { !$0.properties.isWhitespace }) else { return "" }
        return String(scalars[start...end])
    }

    /// Gemma 4's strip_thinking: each `<|channel>...<channel|>` cut out, the rest trimmed.
    static func stripThinking(_ text: String) -> String {
        var result = ""
        for part in text.components(separatedBy: "<channel|>") {
            if part.contains("<|channel>") {
                result += part.components(separatedBy: "<|channel>")[0]
            } else {
                result += part
            }
        }
        return jinjaTrim(result)
    }
}
