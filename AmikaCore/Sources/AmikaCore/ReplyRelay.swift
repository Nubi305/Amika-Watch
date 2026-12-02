import Foundation

/// The iPhone's relay of her reply to the Watch (spec 22.2, 22.3 "Phone -> Watch"): the text rides with the first
/// audio chunk, then the rest of the 9,600-byte chunks in order. The messages are kept so a chunk the Watch reports
/// missing (`chunk_missing`) is sent again, once per index (22.3 TTS step 4).
public struct ReplyRelay: Sendable {
    public let messages: [TalkReplyChunk]
    private var resent: Set<Int> = []

    /// `mode` marks a Lite Amika reply (docs/LITE.md) on every message; "full" is not written. `spokenOnPhone` (D-57:
    /// the iPhone says this reply, the Watch only shows it) is set on every message, so a resend carries it too.
    public init(reply: TalkResponse, id: String, sessionId: String, timestamp: TimeInterval, mode: ReplyMode = .full,
                mouth: LipSync? = nil, spokenOnPhone: Bool = false) {
        let chunks = AudioChunker.split(reply.audio ?? Data())
        let total = chunks.count
        if chunks.isEmpty {
            var only = TalkReplyChunk(id: id, sessionId: sessionId, textChunk: reply.text, textIsFinal: true, audioChunk: nil,
                                       audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: reply.avatarState,
                                       fallback: reply.fallback, error: reply.error, timestamp: timestamp)
            only.mode = mode
            only.spokenOnPhone = spokenOnPhone
            only.care = reply.care
            messages = [only]
            return
        }
        messages = chunks.enumerated().map { index, chunk in
            var message = TalkReplyChunk(id: id, sessionId: sessionId, textChunk: index == 0 ? reply.text : "", textIsFinal: index == 0,
                           audioChunk: chunk, audioChunkIndex: index, audioTotalChunks: total, audioIsFinal: index == total - 1,
                           avatarState: reply.avatarState, fallback: reply.fallback, error: reply.error, timestamp: timestamp)
            message.mode = mode
            message.spokenOnPhone = spokenOnPhone
            if index == 0 { message.mouth = mouth }  // Lite Amika's Kokoro mouth timing rides with the first chunk
            if index == 0 { message.care = reply.care }  // the crisis card rides with the text (D-31)
            return message
        }
    }

    /// The message to send again for a `chunk_missing`, or nil when that index was already resent or never existed.
    public mutating func retransmit(index: Int) -> TalkReplyChunk? {
        guard messages.indices.contains(index), messages[index].audioChunk != nil, !resent.contains(index) else { return nil }
        resent.insert(index)
        return messages[index]
    }
}
