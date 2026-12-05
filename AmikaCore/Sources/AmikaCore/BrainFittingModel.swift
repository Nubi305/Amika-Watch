import Foundation

// Review fable-app item 13: llama.cpp throws MindError.tooLong when her prompt does not fit the context (4096 tokens
// with a 12-turn window), and nothing handled it: the turn failed with no words and went to the Mac or Lite path.
// This wraps her model: when the model refuses the prompt as too long before writing a word, the turn is asked again
// with the oldest half of the history window left out, down to none. Her fixed prefix (system prompt and example
// exchanges, which Mind keeps the read state of) and his message with this moment's context are never cut. Still too
// long with no history: the error goes on as before. Her session's own history is unchanged: only this request is shorter.
// Not measured: how often a real turn on his iPhone reaches the limit.

public final class BrainFittingModel: BrainModel, @unchecked Sendable {
    public let inner: BrainModel
    /// Her fixed prefix: the first messages, never cut (BrainPersona.prefixMessages).
    public let prefixCount: Int

    public init(_ inner: BrainModel, prefixCount: Int) {
        (self.inner, self.prefixCount) = (inner, prefixCount)
    }

    /// The model said the prompt does not fit.
    public static func tooLong(_ error: Error) -> Bool {
        if case .tooLong? = error as? MindError { return true }
        return false
    }

    /// The same prompt with the oldest half of the history pairs left out (rounded so one pair goes to none); nil when
    /// there is no history left to leave out.
    public static func shorter(_ messages: [BrainMessage], prefixCount: Int) -> [BrainMessage]? {
        let start = min(max(prefixCount, 0), messages.count)
        guard messages.count - start >= 3 else { return nil }  // at least one pair before his message
        let history = Array(messages[start..<(messages.count - 1)])
        let pairs = history.count / 2
        let keep = pairs / 2
        let kept = Array(history.suffix(keep * 2))
        return Array(messages[..<start]) + kept + [messages[messages.count - 1]]
    }

    public func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { go in
            let task = Task { [self] in
                var current = messages
                while true {
                    var wrote = false
                    do {
                        for try await token in inner.stream(current) {
                            wrote = true
                            go.yield(token)
                        }
                        go.finish()
                        return
                    } catch {
                        // Only before her first word: a reply already heard is never started again.
                        if !wrote, !Task.isCancelled, Self.tooLong(error), let next = Self.shorter(current, prefixCount: prefixCount) {
                            current = next
                            continue
                        }
                        go.finish(throwing: error)
                        return
                    }
                }
            }
            go.onTermination = { _ in task.cancel() }  // her turn ended or was stopped: the inner stream stops too
        }
    }
}
