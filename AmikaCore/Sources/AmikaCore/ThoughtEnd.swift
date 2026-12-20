import Foundation

/// review-53, option (c): the quiet that ends a turn depends on the words heard so far. Listen-ahead already hears
/// the clip at the 0.5 s guess (SpeculativeTurn's provisional start); when those words read as finished the turn ends
/// after 1.5 s of quiet, as today; when they stop mid-thought it waits 2.0 s (TurnEnd.silenceCap).
///
/// Mid-thought, from the words alone (no model):
/// - the last word is one a sentence cannot end on: a conjunction, an article, a preposition, a filler ("and", "so",
///   "the", "to", "um"), a possessive or a subject pronoun;
/// - the words end on a comma, a dash or an ellipsis (her ears write the pause they heard);
/// - no verb yet ("Hmm,", "Last night", "My brother and").
/// Written before the held-out set was judged; the rule is fixed, not fitted to it.
public enum ThoughtEnd {
    public static let finishedAfter: TimeInterval = VoiceActivity.silenceToEnd
    public static let midThoughtAfter: TimeInterval = TurnEnd.silenceCap
    /// The words must come within this: heard at the 0.5 s guess, a hold must reach the Watch before its 1.5 s end.
    public static let hearWithin: TimeInterval = 0.8

    /// The quiet that ends this pause, from the words heard up to it (nil or empty: as today).
    public static func endAfter(heard: String?) -> TimeInterval {
        guard let heard, !words(heard).isEmpty else { return finishedAfter }
        return isMidThought(heard) ? midThoughtAfter : finishedAfter
    }

    public static func isMidThought(_ heard: String) -> Bool {
        let text = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = words(text)
        guard let last = all.last else { return false }
        if text.hasSuffix(",") || text.hasSuffix("...") || text.hasSuffix("…") || text.hasSuffix("-") || text.hasSuffix("—") {
            return true
        }
        if cannotEnd.contains(last) { return true }
        return !all.contains(where: isVerb)
    }

    /// Lower-case words, apostrophes kept ("i'm", "don't").
    static func words(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "’", with: "'")
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'")).inverted)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'")) }
            .filter { !$0.isEmpty }
    }

    static let cannotEnd: Set<String> = [
        "and", "so", "but", "or", "nor", "because", "cause", "though", "although", "if", "unless", "then", "than", "when",
        "while", "whether", "that", "which", "who", "where", "um", "uh", "er", "erm", "hmm", "mm", "like", "well",
        "the", "a", "an", "this", "these", "those", "my", "your", "his", "her", "our", "their", "its",
        "to", "of", "for", "with", "at", "in", "on", "by", "from", "about", "into", "onto", "over", "under", "after",
        "before", "between", "through", "without", "as", "i", "we", "they", "he", "she", "is", "was", "were", "are",
        "am", "be", "been", "being", "can", "could", "will", "would", "should", "shall", "may", "might", "must",
        "do", "does", "did", "have", "has", "had", "really", "just", "very", "also",
    ]

    static let verbs: Set<String> = [
        "is", "was", "are", "were", "am", "be", "been", "being", "have", "has", "had", "do", "does", "did", "done",
        "can", "could", "will", "would", "should", "shall", "may", "might", "must", "let's", "lets",
        "go", "goes", "went", "gone", "get", "gets", "got", "make", "makes", "made", "think", "thought", "want",
        "wants", "need", "needs", "say", "says", "said", "tell", "tells", "told", "know", "knew", "see", "saw", "seen",
        "come", "came", "take", "took", "give", "gave", "find", "found", "call", "try", "remind", "read", "wake",
        "help", "listen", "play", "put", "set", "send", "sent", "check", "buy", "bought", "leave", "left", "walk",
        "plant", "learn", "keep", "kept", "like", "love", "mind", "feel", "feels", "felt", "look", "looks", "ask",
        "bring", "brought", "start", "stop", "turn", "open", "close", "sleep", "slept", "eat", "ate", "drink", "boil",
        "paint", "order", "visit", "rains", "rain", "works", "work", "depends", "stole", "closed", "dreamt", "won",
        "finished", "decided", "burnt", "seems", "means", "mean", "matter", "happen", "happened", "forget",
        "forgot", "remember", "sort", "post", "ring", "rang", "wonder", "guess", "hope", "wish", "sell", "sold",
    ]

    static let notVerbsInIng: Set<String> = [
        "thing", "things", "something", "nothing", "anything", "everything", "morning", "evening", "ceiling", "king",
        "ring", "string", "spring", "wing", "building", "ping", "sing", "swing", "pudding", "wedding", "during",
    ]

    static func isVerb(_ word: String) -> Bool {
        if verbs.contains(word) { return true }
        if ["'s", "'re", "'m", "'ve", "'ll", "'d", "n't"].contains(where: { word.hasSuffix($0) }) { return true }
        if word.count > 4, word.hasSuffix("ing"), !notVerbsInIng.contains(word) { return true }
        if word.count > 4, word.hasSuffix("ed") { return true }
        return false
    }
}
