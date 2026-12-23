import Foundation

// ship-fix 1 (docs/briefs/ship-fix.md; R-022): none of her own words for a turn is shown, spoken or sent to the Watch
// before that turn's crisis screen has given its verdict. Before this, a reply her own mind wrote went on with the
// phrase backstop's verdict once the screen had run past TurnVerdicts.replyWait (2 s: a cold start, a busy phone), so
// her first words could be on screen ahead of a card only the model's screen gives.
//
// Her reply is still read ahead while the verdict is waited for (D-27801, D-27802 stand: a flag that lands later than
// `bound` still undoes the turn): what the stream gives meanwhile is kept, in order, and passed on the moment the
// verdict is in. The app's `verdict` puts the card up before it returns, so the card is ahead of her first word.
// Tested on Linux (WordsHoldTests); the iPhone's wiring is pinned by source there.

public enum WordsHold {
    /// The longest her words wait for the screen's own verdict: as long as a deed that cannot be taken back waits
    /// (LateFlag.verdictBound). Past it the phrase backstop's verdict stands, as before, and the screen's own still
    /// brings its card when it ends (LateFlag). A screen that never answers must not silence her for good.
    public static let bound: TimeInterval = LateFlag.verdictBound

    /// `events`, none of them passed on before `verdict` has returned. `events` is read from the start, so whoever
    /// writes it is never kept waiting (her reply is read ahead); the order is kept, and so is how the stream ends.
    /// The reader of the result going away (Stop) ends the reading and the wait.
    public static func held<Event: Sendable>(_ events: AsyncThrowingStream<Event, Error>,
                                             until verdict: @escaping @Sendable () async -> Void) -> AsyncThrowingStream<Event, Error> {
        let (out, input) = AsyncThrowingStream<Event, Error>.makeStream()
        let kept = Kept<Event>(input)
        let reading = Task {
            do {
                for try await event in events { kept.take(event) }
                kept.ended(nil)
            } catch {
                kept.ended(error)
            }
        }
        let waiting = Task {
            await verdict()
            kept.open()
        }
        input.onTermination = { _ in
            reading.cancel()
            waiting.cancel()
        }
        return out
    }

    /// What came before the verdict, in order, and whether the stream has ended meanwhile.
    private final class Kept<Event: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private let input: AsyncThrowingStream<Event, Error>.Continuation
        private var isOpen = false
        private var waiting: [Event] = []
        private var end: (ended: Bool, error: Error?) = (false, nil)

        init(_ input: AsyncThrowingStream<Event, Error>.Continuation) { self.input = input }

        func take(_ event: Event) {
            lock.lock(); defer { lock.unlock() }
            if isOpen { input.yield(event) } else { waiting.append(event) }
        }

        func ended(_ error: Error?) {
            lock.lock(); defer { lock.unlock() }
            if isOpen { input.finish(throwing: error) } else { end = (true, error) }
        }

        func open() {
            lock.lock(); defer { lock.unlock() }
            guard !isOpen else { return }
            isOpen = true
            for event in waiting { input.yield(event) }
            waiting = []
            if end.ended { input.finish(throwing: end.error) }
        }
    }
}
