import Foundation

/// How often each of the iPhone's speech-to-text paths hands her turn a sentence end (the lead, after crisis-reach:
/// the crisis screen reads a long turn's last sentence alone only when the text carries sentence ends, and no Apple
/// page says what SpeechAnalyzer writes). Counts only, never text: the Device day report shows them; Delete All
/// clears them with the rest of the report.
public struct SpeechPathCounts: Codable, Sendable, Equatable {
    public enum Path: String, Sendable { case analyzer, recognizer }

    public private(set) var analyzerTurns = 0
    public private(set) var analyzerSentenceEnds = 0
    public private(set) var recognizerTurns = 0
    public private(set) var recognizerSentenceEnds = 0

    public static let storageKey = "amika.lab.speechCounts"

    public init() {}

    /// One turn heard on `path`: `text` is read here and not kept.
    public mutating func heard(_ text: String, path: Path) {
        let ends = Self.hasSentenceEnd(text)
        switch path {
        case .analyzer:
            analyzerTurns += 1
            if ends { analyzerSentenceEnds += 1 }
        case .recognizer:
            recognizerTurns += 1
            if ends { recognizerSentenceEnds += 1 }
        }
    }

    /// Abbreviations whose stop is no sentence end ("4 p.m. today", "Dr. Lee").
    static let abbreviations: Set<String> = ["a.m", "p.m", "mr", "mrs", "ms", "dr", "st", "vs", "etc", "e.g", "i.e"]

    /// A `.`, `!`, `?` or `…` right after a word, with a space or the end after it: inside the text or at its end.
    /// A decimal ("3.5") or an abbreviation's stop is not one.
    public static func hasSentenceEnd(_ text: String) -> Bool {
        let chars = Array(text)
        for (i, c) in chars.enumerated() where ".!?…".contains(c) {
            guard i > 0, chars[i - 1].isLetter || chars[i - 1].isNumber || "\"')”’".contains(chars[i - 1]) else { continue }
            guard i + 1 == chars.count || chars[i + 1].isWhitespace || "\"')”’".contains(chars[i + 1]) else { continue }
            if c == "." {
                var j = i - 1
                while j >= 0, chars[j].isLetter || chars[j] == "." { j -= 1 }
                let word = String(chars[(j + 1)..<i]).lowercased()
                if abbreviations.contains(word) { continue }
            }
            return true
        }
        return false
    }
}
