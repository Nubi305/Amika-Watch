import Foundation

/// The learn call (amika-brain/amika_brain/ollama.py `facts`, lines 491-515): in a quiet moment her mind is asked
/// what an exchange says about him that will still be true next month, as JSON; what it answers goes to
/// `MemoryStore.learnInferred(_:said:)`. Its prompt and the parser of its answer are here, the same as the Python's
/// character for character; the model call goes through the phone's mind (phone-mind's `Mind`). JSON mode,
/// temperature 0, at most `maxTokens` tokens, without her persona. It is off where the bars are measured (the evals
/// run with learn off), and on the Mac it runs on Apple Silicon only.
public enum MemoryLearnCall {
    /// ollama.py LEARN_TOKENS: up to five short sentences about him.
    public static let maxTokens = 200

    /// The one user message the mind is given. `now`: the phone's clock (a plan's day is written as a date).
    public static func prompt(userText: String, replyText: String, now: Date, zone: TimeZone = .current) -> String {
        let today = MemoryDay.from(timestamp: now.timeIntervalSince1970, zone: zone)
        return "Today is \(today.weekdayName) \(today.iso). From this exchange, list facts about the "
            + "man that will still be true next month and that a close friend would remember (his name, people and "
            + "pets in his life, his work, where he lives, lasting likes and dislikes, plans with a date). Not his "
            + "mood today, not small talk, nothing about the woman. A fact about someone else in his life names them "
            + "(\"His friend Tomas lives in Brno.\", not \"He lives in Brno.\"). Write each as one short sentence starting with "
            + "\"He\" or \"His\"; write a plan's day as YYYY-MM-DD. If there is nothing, give an empty list.\n"
            + "Answer with JSON only: {\"facts\": [\"...\"]}\n\n"
            + "He said: \(Py.jsonString(Py.prefix(userText, 1200)))\nShe said: \(Py.jsonString(Py.prefix(replyText, 600)))"
    }

    /// The JSON shape asked for (Ollama's `format: "json"`): an object with a list of strings.
    public static let format = "json"

    /// ollama.py LEARN_EMPTY: a "fact" saying the exchange did not tell ("His job is unknown.") is not one.
    public static let emptyPhrases = ["not mentioned", "not specified", "not known", "unknown"]

    /// ollama.py `learn_empty`: one of `emptyPhrases` is in the fact, with A-Z read as a-z and nothing else folded.
    public static func empty(_ fact: String) -> Bool {
        let folded = String(String.UnicodeScalarView(fact.unicodeScalars.map { u in
            (65...90).contains(u.value) ? Unicode.Scalar(u.value + 32)! : u
        }))
        return emptyPhrases.contains { Py.contains(folded, $0) }
    }

    /// What the mind answered, as the facts to keep: the strings of its "facts" list that are not `empty`, at most
    /// five. Anything else (not JSON, not an object, no list) is nothing.
    public static func parse(_ raw: String) -> [String] {
        guard let data = raw.data(using: .utf8),
              let value = try? JSONDecoder().decode(MemoryJSON.self, from: data),
              case .object(let object) = value,
              case .array(let found)? = object["facts"] else { return [] }
        return Array(found.compactMap(\.string).filter { !empty($0) }.prefix(5))
    }
}
