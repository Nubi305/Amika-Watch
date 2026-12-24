import Foundation

/// One final phrase from speech to text (Apple's SpeechTranscriber.Result: "A phrase or passage of transcribed
/// speech. The phrases are sent in order."): where its audio starts, its best text, and the other readings of the
/// same stretch of audio ("in descending order of likelihood").
public struct HeardPhrase: Sendable, Equatable {
    /// Seconds into the clip where this phrase's audio starts (its range's start).
    public var start: Double
    public var text: String
    public var alternatives: [String]

    public init(start: Double, text: String, alternatives: [String] = []) {
        self.start = start
        self.text = text
        self.alternatives = alternatives
    }
}

/// docs/briefs/ship-fix.md 6: what they said is every final phrase, in the order of the audio. Before this the
/// phrases and their alternatives went into one flat list and every caller took the first: the first phrase only
/// (her checkup on a real iPhone: 1 of 9 words). Pure, so Linux tests it; AnalyzerSpeech.swift is the glue.
public enum HeardPhrases {
    /// Whole-clip readings at most (the best, then the others).
    public static let most = 16

    /// The clip's readings, each a whole utterance, best first: every phrase's best text joined in the order of
    /// the audio; then one string per other reading of one phrase, the rest of the clip as heard best. A crisis
    /// screen or a wake check that reads an alternative reads the whole of what was said with it, never a piece.
    ///
    /// One phrase gives exactly what it gave before: its text, then its alternatives, trimmed, no empty ones, none
    /// twice (case ignored). The join is one space between phrases; each phrase's own punctuation and case stay
    /// as given. A phrase sent again for the same start replaces the earlier one (a range finalized twice); the
    /// same words at another time are words said twice and stay.
    public static func transcripts(_ phrases: [HeardPhrase]) -> [String] {
        let ordered = inOrder(phrases)
        let best = ordered.map { clean($0.text) }
        var out = [joined(best)]
        for (i, phrase) in ordered.enumerated() {
            for other in phrase.alternatives {
                var parts = best
                parts[i] = clean(other)
                out.append(joined(parts))
            }
        }
        return Array(unique(out.filter { !$0.isEmpty }).prefix(most))
    }

    /// The readings a wake check gets: the whole-clip ones, then each phrase and alternative on its own, as the
    /// check read them before the join (it never hears fewer wakes than it did).
    public static func withPieces(_ phrases: [HeardPhrase]) -> [String] {
        let pieces = inOrder(phrases).flatMap { [$0.text] + $0.alternatives }.map(clean).filter { !$0.isEmpty }
        return unique(transcripts(phrases) + pieces)
    }

    /// By where the audio starts; phrases that start together: the last one sent. A start that is not a number
    /// (no range given): the order they were sent in, nothing dropped.
    static func inOrder(_ phrases: [HeardPhrase]) -> [HeardPhrase] {
        guard phrases.allSatisfy({ $0.start.isFinite }) else { return phrases }
        var latest: [HeardPhrase] = []
        for phrase in phrases {
            if let same = latest.firstIndex(where: { $0.start == phrase.start }) {
                latest[same] = phrase
            } else {
                latest.append(phrase)
            }
        }
        return latest.enumerated().sorted { ($0.element.start, $0.offset) < ($1.element.start, $1.offset) }.map(\.element)
    }

    private static func clean(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private static func joined(_ parts: [String]) -> String { parts.filter { !$0.isEmpty }.joined(separator: " ") }

    private static func unique(_ items: [String]) -> [String] {
        var seen = Set<String>()
        return items.filter { seen.insert($0.lowercased()).inserted }
    }
}
