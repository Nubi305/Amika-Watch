import Foundation

/// How her messages become the text the model reads.
/// - `ollamaGemma3`: Ollama's gemma3 template (what the character eval and the Mac run): every system or user
///   message its own user turn, contents untouched, her reply opened after a last user turn, a last reply of hers
///   left open. The judge is token parity with Ollama, so this is the default (the lead's correction of the brief).
/// - `gguf`: the GGUF's own template as llama.cpp renders it (for gemma3 it trims each message and folds the
///   system prompt into the first user turn: not what the eval scored).
public enum MindChatTemplate: String, Sendable, Codable {
    case ollamaGemma3 = "ollama-gemma3"
    case gguf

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
}
