import Foundation

// memory-see: Chat's cache (PrivateFiles.chat, both sides' words for 7 days) loses what a Forget took. Its lines carry
// no turn id, so a line goes when it says what a removed turn said, near that turn's time, or holds one of the fact's
// distinctive words (MemoryForgotten.reaches).
extension ChatCache {
    /// The cache's lines split into what stays and what this Forget took (kept for the screen's 10 s Undo, in RAM).
    public static func forgetting(_ lines: [CachedChatLine], _ gone: MemoryForgotten) -> (kept: [CachedChatLine], dropped: [CachedChatLine]) {
        var kept: [CachedChatLine] = []
        var dropped: [CachedChatLine] = []
        for line in lines {
            if gone.reaches(text: line.text, at: line.at.timeIntervalSince1970) { dropped.append(line) } else { kept.append(line) }
        }
        return (kept, dropped)
    }

    /// The saved file's bytes without what this Forget took; nil when nothing is left (the file is removed). Lines
    /// older than 7 days are pruned as on every save.
    public static func forgetting(_ data: Data?, _ gone: MemoryForgotten, now: Date) -> Data? {
        let kept = forgetting(decode(data, now: now), gone).kept
        return kept.isEmpty ? nil : encode(kept, now: now)
    }

    /// Undo: the lines come back in their places (by time).
    public static func restoring(_ lines: [CachedChatLine], _ dropped: [CachedChatLine], now: Date) -> [CachedChatLine] {
        pruned(lines + dropped.filter { !lines.contains($0) }, now: now)
    }
}
