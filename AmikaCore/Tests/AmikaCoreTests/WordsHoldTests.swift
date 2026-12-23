import Foundation
import Testing
@testable import AmikaCore

// ship-fix 1 (docs/briefs/ship-fix.md; R-022): none of her own words before the turn's crisis verdict. The hold itself
// runs here; the iPhone's wiring (compiled by the macOS CI, not here) is pinned by source. Made-up words only.
@Suite("ship-fix 1: her words wait for the turn's crisis verdict")
struct WordsHoldTests {
    /// What a reader of the held stream saw, in order: her words and the verdict's landing.
    private final class Seen: @unchecked Sendable {
        private let lock = NSLock()
        private var all: [String] = []
        func add(_ one: String) { lock.lock(); all.append(one); lock.unlock() }
        var list: [String] { lock.lock(); defer { lock.unlock() }; return all }
    }

    /// Opened by the test when "the screen answers".
    private final class Gate: @unchecked Sendable {
        private let lock = NSLock()
        private var open = false
        private var waiters: [CheckedContinuation<Void, Never>] = []
        func wait() async {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                lock.lock()
                if open { lock.unlock(); c.resume() } else { waiters.append(c); lock.unlock() }
            }
        }
        func release() {
            lock.lock(); open = true; let all = waiters; waiters = []; lock.unlock()
            for c in all { c.resume() }
        }
    }

    private static func poll(_ what: @Sendable () -> Bool) async -> Bool {
        for _ in 0..<60000 {
            if what() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return what()
    }

    @Test("Words written before the verdict are read ahead and shown only after it, in order, with the stream's end")
    func heldUntilTheVerdict() async throws {
        let (events, input) = AsyncThrowingStream<String, Error>.makeStream()
        let (gate, seen, read) = (Gate(), Seen(), Seen())
        // The writer is never kept waiting: an unfolding stream gives its next word only when asked for it.
        var left = ["one", "two"]
        let asked = AsyncThrowingStream<String, Error>(unfolding: {
            guard !left.isEmpty else { return nil }
            read.add(left[0])
            return left.removeFirst()
        })
        let held = WordsHold.held(asked) {
            await gate.wait()
            seen.add("verdict")  // the app raises the card here
        }
        let reader = Task {
            for try await word in held { seen.add(word) }
            seen.add("end")
        }
        #expect(await Self.poll { read.list == ["one", "two"] })  // read ahead, whole, with the verdict still out
        #expect(seen.list.isEmpty)  // and none of it shown
        gate.release()
        try await reader.value
        #expect(seen.list == ["verdict", "one", "two", "end"])
        input.finish()
        _ = events
    }

    @Test("Words that come after the verdict pass at once; a stream that fails still fails, after what it gave")
    func passesOnceOpen() async throws {
        struct Broke: Error {}
        let (events, input) = AsyncThrowingStream<String, Error>.makeStream()
        let seen = Seen()
        let held = WordsHold.held(events) { seen.add("verdict") }
        let reader = Task { () -> Bool in
            do {
                for try await word in held { seen.add(word) }
                return false
            } catch { return error is Broke }
        }
        #expect(await Self.poll { seen.list == ["verdict"] })
        input.yield("one")
        #expect(await Self.poll { seen.list == ["verdict", "one"] })
        input.finish(throwing: Broke())
        #expect(await reader.value)
        #expect(seen.list == ["verdict", "one"])
    }

    @Test("A stream that ended before the verdict ends after it, with its words; a failure too")
    func endedBeforeTheVerdict() async throws {
        struct Broke: Error {}
        for fails in [false, true] {
            let (events, input) = AsyncThrowingStream<String, Error>.makeStream()
            let (gate, seen) = (Gate(), Seen())
            input.yield("one")
            input.finish(throwing: fails ? Broke() : nil)
            let held = WordsHold.held(events) { await gate.wait(); seen.add("verdict") }
            let reader = Task { () -> Bool in
                do {
                    for try await word in held { seen.add(word) }
                    return false
                } catch { return true }
            }
            try? await Task.sleep(for: .milliseconds(50))
            #expect(seen.list.isEmpty)
            gate.release()
            #expect(await reader.value == fails)
            #expect(seen.list == ["verdict", "one"])
        }
    }

    @Test("Stop (the reader goes away) ends the wait: the verdict's task is cancelled")
    func stopEndsTheWait() async throws {
        let (events, _) = AsyncThrowingStream<String, Error>.makeStream()
        let seen = Seen()
        let held = WordsHold.held(events) {
            while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(5)) }
            seen.add("cancelled")
        }
        let reader = Task { for try await _ in held {} }
        try? await Task.sleep(for: .milliseconds(30))
        reader.cancel()
        _ = try? await reader.value
        #expect(await Self.poll { seen.list == ["cancelled"] })
    }

    @Test("Her words wait as long as a deed that cannot be taken back, and no longer")
    @MainActor
    func bound() {
        #expect(WordsHold.bound == LateFlag.verdictBound)
        #expect(WordsHold.bound > TurnVerdicts.replyWait)
    }

    // MARK: the iPhone's wiring

    private static func source(_ path: String) throws -> String { try AppReviewRound5FixTests.source(path) }

    @Test("Her own mind's stream, typed, spoken or from the Watch, reaches the screen through the hold")
    func herStreamIsHeld() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let body = try #require(model.range(of: "fileprivate func answerOnIPhone(id: String"))
        let turn = model[body.lowerBound...]
        let hold = try #require(turn.range(of: "let events = WordsHold.held(rawWords) { [weak self] in _ = await self?.verdictFirst(id, heard) }"))
        let run = try #require(turn.range(of: "var (relay, _) = await streaming.run(events, id: id, sessionId: sessionId, speakHere: speaks"))
        #expect(hold.lowerBound < run.lowerBound)
        // the raw stream is given to nothing that shows, says or sends it
        let between = turn[..<run.lowerBound]
        #expect(between.components(separatedBy: "rawWords").count == 3, "made once, handed to the hold once, to nothing else")
        #expect(between.contains("let (rawWords, input) = AsyncThrowingStream<StreamEvent, Error>.makeStream()"))
        // one door for the three: the iPhone's own turn and both Watch turns answer through answerOnIPhone
        #expect(model.components(separatedBy: "await answerOnIPhone(id: id, sessionId: sessionId").count == 4)
    }

    @Test("The hold waits for the turn's own verdict, raises its card, then lets her words go")
    func verdictFirstRaisesTheCard() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let start = try #require(model.range(of: "private func verdictFirst(_ id: String, _ heard: String) async -> CareNotice? {"))
        let body = model[start.lowerBound...].prefix(700)
        let wait = try #require(body.range(of: "let care = held(await verdicts.verdict(id, heard, within: WordsHold.bound))"))
        let card = try #require(body.range(of: "raise(id, care)"))
        #expect(wait.lowerBound < card.lowerBound)
    }

    @Test("A whole line made on the iPhone for a running turn waits for the same verdict")
    func wholeLinesWaitToo() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let start = try #require(model.range(of: "private func onPhone(_ reply: TalkResponse, id: String"))
        let body = model[start.lowerBound...].prefix(3000)
        let first = try #require(body.range(of: "verdict = held(await verdicts.verdict(id, userText, within: TurnVerdicts.replyWait))"))
        let own = try #require(body.range(of: "if runningTurns.contains(id) { verdict = TurnVerdicts.stronger(verdict, await verdictFirst(id, userText)) }"))
        let shown = try #require(body.range(of: "let shown = CrisisBackstop.screened(reply"))
        #expect(first.lowerBound < own.lowerBound && own.lowerBound < shown.lowerBound)
    }

    @Test("The screen's model is read at launch, off the main thread, before any turn (as her mind is loaded ahead)")
    func screenIsLoadedAhead() throws {
        let app = try Self.source("AmikaPhone/AmikaPhoneApp.swift")
        let made = try #require(app.range(of: "let model = PhoneModel()"))
        let warm = try #require(app.range(of: "PhoneCrisisScreen.warmUp()"))
        #expect(made.lowerBound < warm.lowerBound)
        let screen = try Self.source("AmikaPhone/Services/PhoneCrisisScreen.swift")
        #expect(screen.contains("Task.detached(priority: .utility) {"))
        #expect(screen.contains("let status = shared.load()"))
    }
}
