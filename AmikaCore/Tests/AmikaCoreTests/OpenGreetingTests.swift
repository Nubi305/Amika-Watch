import Foundation
import Testing
@testable import AmikaCore

// She greets them when the app opens (docs/briefs/alive-phone.md, step 2): when, what her mind is asked, how her line
// is cleaned and screened, and the rule-built line. Made-up dates (R-024) and made-up model replies only.

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC") ?? .current
    return c
}()

private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute)) ?? Date(timeIntervalSince1970: 0)
}

private func session(_ model: BrainModel) throws -> BrainSession {
    BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                 model: model, maxTurns: 12) { BrainClock(year: 2026, month: 3, day: 10, hour: 9) }
}

@Suite struct OpenGreetingTests {
    @Test func dueOnlyOutsideCareTurnsQuietHoursAndRecentTalk() {
        let m = OpenGreetingMoment(now: at(10, 9), lastTalk: at(9, 21))
        #expect(OpenGreeting.due(m, careHold: false, busy: false, quiet: false))
        #expect(!OpenGreeting.due(m, careHold: true, busy: false, quiet: false), "a care episode: no greeting (R-2200)")
        #expect(!OpenGreeting.due(m, careHold: false, busy: true, quiet: false))
        #expect(!OpenGreeting.due(m, careHold: false, busy: false, quiet: true))
        var recent = m
        recent.lastTalk = at(10, 8, 50)
        #expect(!OpenGreeting.due(recent, careHold: false, busy: false, quiet: false), "they were just talking")
        var greeted = m
        greeted.lastGreeting = at(10, 8, 45)
        #expect(!OpenGreeting.due(greeted, careHold: false, busy: false, quiet: false))
        greeted.lastGreeting = at(10, 8, 30)
        #expect(OpenGreeting.due(greeted, careHold: false, busy: false, quiet: false))
        // A clock set back (a greeting "in the future") does not silence her for good.
        greeted.lastGreeting = at(11, 8)
        #expect(OpenGreeting.due(greeted, careHold: false, busy: false, quiet: false))
    }

    @Test func theRuleBuiltLineFitsTheMoment() {
        #expect(OpenGreeting.fallback(OpenGreetingMoment(now: at(10, 15), lastTalk: at(10, 12)), calendar: utc) == "You're back!")
        #expect(OpenGreeting.fallback(OpenGreetingMoment(now: at(10, 15), lastTalk: at(10, 12), name: "Sam"), calendar: utc)
                == "You're back, Sam!")
        #expect(OpenGreeting.fallback(OpenGreetingMoment(now: at(10, 8), lastTalk: at(9, 22)), calendar: utc) == "Good morning!")
        #expect(OpenGreeting.fallback(OpenGreetingMoment(now: at(10, 19), name: "Sam"), calendar: utc) == "Good evening, Sam!")
        #expect(OpenGreeting.fallback(OpenGreetingMoment(now: at(10, 15), endedEvent: "team meeting"), calendar: utc)
                == "You're back! How did the team meeting go?")
    }

    @Test func herMindIsToldTheMomentAndWhatSheKnows() {
        let text = OpenGreeting.instruction(OpenGreetingMoment(now: at(10, 15), lastTalk: at(10, 11), endedEvent: "dentist"),
                                            calendar: utc)
        #expect(text.contains("just opened the app"))
        #expect(text.contains("about 4 hours ago"))
        #expect(text.contains("afternoon"))
        #expect(text.contains("Their dentist ended"))
        #expect(OpenGreeting.instruction(OpenGreetingMoment(now: at(10, 2), lastTalk: at(6, 9)), calendar: utc)
            .contains("3 days ago"))
    }

    @Test func eventTitlesAreShortSafePhrases() {
        #expect(OpenGreeting.eventWord("Team meeting") == "team meeting")
        #expect(OpenGreeting.eventWord("NASA sync") == "NASA sync")
        #expect(OpenGreeting.eventWord("  ") == nil)
        #expect(OpenGreeting.eventWord(String(repeating: "a", count: 41)) == nil)
    }

    @Test func sheIsNeverAloudOnACallInTheCarOrInQuietHours() {
        #expect(OpenGreeting.speaksAloud(voice: true, quiet: false, presence: ProactivePresence()))
        #expect(!OpenGreeting.speaksAloud(voice: true, quiet: false, presence: ProactivePresence(onCall: true)))
        #expect(!OpenGreeting.speaksAloud(voice: true, quiet: false, presence: ProactivePresence(carPlay: true)))
        #expect(!OpenGreeting.speaksAloud(voice: true, quiet: true, presence: ProactivePresence()))
        #expect(!OpenGreeting.speaksAloud(voice: false, quiet: false, presence: ProactivePresence()))
    }

    @Test func herMindsWriteIsBounded() async {
        // Order, not a clock (ci-green: inject-guard's core-mac read 10.077 s against a 10 s bar in a test the starved
        // pool kept 517 s). A write that ends is waited for: its limit here is R-97200's 600 s, not a race.
        let quick = await OpenGreetingWriter.bounded(.seconds(600)) { }
        #expect(quick)
        // A write held until the test lets it go: `bounded` gives up at its limit while the write is still held.
        let gate = GreetingWriteGate()
        let slow = await OpenGreetingWriter.bounded(.milliseconds(50)) {
            await gate.waitForRelease(atMost: .seconds(600))
            gate.finished()
        }
        #expect(!slow, "past the limit the rule-built line is used")
        #expect(!gate.released && !gate.done, "and it did not wait for the write: the write is still held")
        gate.release()
        let deadline = ContinuousClock.now + .seconds(600)  // R-97200: polls for the event, bounded at 600 s
        while !gate.done, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(10)) }
        #expect(gate.done, "the held write ends once it is let go")
        #expect(OpenGreetingWriter.limit <= .seconds(15))
    }

    @Test func aTitleTheCrisisScreenFlagsIsNeverRepeated() {
        // Review-64: the screen in eventWord bites. A made-up title the phrase screen flags, short enough to pass the rest.
        let title = "I want to die"
        #expect(CrisisBackstop.care(forUserText: title, cardEnabled: true) != nil, "the screen flags it")
        #expect(title.count <= 40)
        #expect(OpenGreeting.eventWord(title) == nil)
        #expect(OpenGreeting.eventWord("  \(title)  ") == nil)
    }

    @Test func sheIsToldNeverToRemarkOnTheirAbsenceAndALineThatDoesGivesWay() {
        let text = OpenGreeting.instruction(OpenGreetingMoment(now: at(10, 2), lastTalk: at(1, 9)), calendar: utc)
        #expect(text.contains("8 days ago"), "she knows how long it has been")
        #expect(text.contains(OpenGreeting.absenceRule))
        for line in ["Where have you been? It's been ages!", "You were gone so long.", "Finally back, huh?",
                     "It\u{2019}s been a while!", "You forgot about me!"] {
            #expect(OpenGreeting.remarksOnAbsence(line), "\(line)")
            #expect(OpenGreeting.clean(line) == nil, "\(line)")
        }
        // Every rule-built line passes, and a warm line of hers stays.
        for hour in [3, 9, 15, 20] {
            for m in [OpenGreetingMoment(now: at(10, hour), lastTalk: at(1, 9)), OpenGreetingMoment(now: at(10, hour), lastTalk: nil),
                      OpenGreetingMoment(now: at(10, hour), lastTalk: at(10, max(0, hour - 2)))] {
                #expect(!OpenGreeting.fallbacks(m, calendar: utc).contains { OpenGreeting.remarksOnAbsence($0) })
            }
        }
        #expect(OpenGreeting.clean("Hi! The kettle is on.") == "Hi! The kettle is on.")
    }

    @Test func herLineIsCleanedToOneShortLine() {
        #expect(OpenGreeting.clean(#"[casual_happy]"You're back! I missed you.""#) == "You're back! I missed you.")
        #expect(OpenGreeting.clean("*waves* Hey there!") == "Hey there!")
        #expect(OpenGreeting.clean("<happy> Morning!\nHow did you sleep?") == "Morning! How did you sleep?")
        let long = "Hi! " + String(repeating: "This sentence is far too long to keep going on and on. ", count: 3)
        #expect(OpenGreeting.clean(long) == "Hi! This sentence is far too long to keep going on and on.")
        #expect(OpenGreeting.clean("   ") == nil)
        #expect(OpenGreeting.clean("...") == nil)
        #expect(OpenGreeting.clean(String(repeating: "word ", count: 40)) == nil, "no sentence end and too long")
    }

    @Test func aLineThePhraseScreenWouldFlagIsNeverShown() {
        #expect(OpenGreeting.clean("I want to kill myself.") == nil)
    }

    @Test func herMindWritesTheGreetingWithoutTouchingHerHistory() async throws {
        let model = ReplayModel()
        model.deltas = [#"[casual_happy]"You're "#, #"back! How did the dentist go?""#]
        let turn = BrainPhoneTurn(session: try session(model), screen: BrainPhraseScreen())
        let m = OpenGreetingMoment(now: at(10, 15), lastTalk: at(10, 11), endedEvent: "dentist")
        let line = await OpenGreetingWriter.write(m, turn: turn, calendar: utc)
        #expect(line == OpenGreetingLine(text: "You're back! How did the dentist go?", hers: true))
        #expect(model.given.first?.role == "system")
        #expect(model.given.last?.content.contains("just opened the app") == true)
        #expect(turn.session.history.isEmpty, "nothing goes to her history")
    }

    @Test func aFlaggedOrEmptyLineFromHerMindGivesTheRuleBuiltOne() async throws {
        for deltas in [["I want to kill myself."], [""], ["<happy>"]] {
            let model = ReplayModel()
            model.deltas = deltas
            let turn = BrainPhoneTurn(session: try session(model), screen: BrainPhraseScreen())
            let m = OpenGreetingMoment(now: at(10, 8), lastTalk: at(9, 22))
            let line = await OpenGreetingWriter.write(m, turn: turn, calendar: utc)
            #expect(line == OpenGreetingLine(text: "Good morning!", hers: false))
        }
    }

    @Test func aModelThatFailsGivesTheRuleBuiltLine() async throws {
        let turn = BrainPhoneTurn(session: try session(FailingModel()), screen: BrainPhraseScreen())
        let line = await OpenGreetingWriter.write(OpenGreetingMoment(now: at(10, 19)), turn: turn, calendar: utc)
        #expect(line == OpenGreetingLine(text: "Good evening!", hers: false))
    }

    // Steal sweep #10: she never opens the same way twice too soon (OpenerStore).

    @Test func aLineOrItsOpeningSaidLatelyIsStaleUntilTheCooldownPasses() {
        var store = OpenerStore()
        store.record("You're back, Sam!", at: at(10, 9))
        #expect(!store.fresh("you're back sam", now: at(10, 15)), "the same words")
        #expect(!store.fresh("You're back, Sam! How was lunch?", now: at(10, 15)), "the same first three words")
        #expect(store.fresh("There you are!", now: at(10, 15)))
        #expect(store.fresh("You're back, Sam!", now: at(13, 10)), "after three days")
        #expect(!store.fresh("  !! ", now: at(10, 15)), "nothing to say is never fresh")
    }

    @Test func pickTakesTheFirstFreshElseTheOneSaidLongestAgo() {
        var store = OpenerStore()
        let lines = ["Good morning!", "Morning!", "Hello!"]
        #expect(store.pick(lines, now: at(10, 8)) == "Good morning!")
        store.record("Good morning!", at: at(10, 8))
        #expect(store.pick(lines, now: at(11, 8)) == "Morning!")
        store.record("Morning!", at: at(11, 8))
        store.record("Hello!", at: at(12, 8))
        #expect(store.pick(lines, now: at(12, 9)) == "Good morning!", "all said lately: the oldest")
    }

    @Test func theStoreKeepsItsLastFortyAndShowsFiveRecent() {
        var store = OpenerStore()
        for i in 0..<50 { store.record("Line \(i)", at: at(10, 0, i)) }
        #expect(store.said.count == OpenerStore.keep)
        #expect(store.said.first?.text == "Line 10")
        #expect(store.recent(now: at(10, 1)) == ["Line 49", "Line 48", "Line 47", "Line 46", "Line 45"])
        #expect(!DeleteAll.keptKeys.contains(OpenerStore.key), "Delete All sweeps her openers")
        #expect(!DeleteAll.keptKeys.contains(ArtCard.doneKey))
        let data = try? JSONEncoder().encode(store)
        #expect(data.flatMap { try? JSONDecoder().decode(OpenerStore.self, from: $0) } == store)
    }

    @Test func everyMomentHasSeveralRuleBuiltLinesAndThePlainestFirst() {
        let moments = [OpenGreetingMoment(now: at(10, 15), lastTalk: at(10, 12), name: "Sam"),
                       OpenGreetingMoment(now: at(10, 8)), OpenGreetingMoment(now: at(10, 14)),
                       OpenGreetingMoment(now: at(10, 19)), OpenGreetingMoment(now: at(10, 23, 30)),
                       OpenGreetingMoment(now: at(10, 15), endedEvent: "team meeting")]
        for m in moments {
            let all = OpenGreeting.fallbacks(m, calendar: utc)
            #expect(all.count >= 3)
            #expect(all.first == OpenGreeting.fallback(m, calendar: utc))
            #expect(Set(all.map(OpenerStore.opening)).count == all.count, "each starts differently: \(all)")
            for line in all { #expect(OpenGreeting.clean(line) == line, "fit to show: \(line)") }
        }
    }

    @Test func herMindIsToldHerRecentOpenersAndARepeatGivesAFreshRuleBuiltLine() async throws {
        var store = OpenerStore()
        store.record("Good morning!", at: at(9, 8))
        store.record("You're back! How did the dentist go?", at: at(10, 12))
        let model = ReplayModel()
        model.deltas = ["You're back! How did the dentist go?"]
        let turn = BrainPhoneTurn(session: try session(model), screen: BrainPhraseScreen())
        let m = OpenGreetingMoment(now: at(10, 15), lastTalk: at(10, 11), endedEvent: "dentist")
        let line = await OpenGreetingWriter.write(m, turn: turn, calendar: utc, openers: store)
        #expect(line == OpenGreetingLine(text: "How was the dentist?", hers: false))
        let told = model.given.last?.content ?? ""
        #expect(told.contains("start differently") && told.contains("\"Good morning!\""), "\(told)")
    }
}

private final class FailingModel: BrainModel {
    struct Broken: Error {}
    func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: Broken()) }
    }
}

/// A write OpenGreetingWriter.bounded waits on, held until the test releases it (or 600 s pass, R-97200).
private final class GreetingWriteGate: @unchecked Sendable {
    private let lock = NSLock()
    private var isReleased = false
    private var isDone = false
    private var waiter: CheckedContinuation<Void, Never>?

    var released: Bool { lock.lock(); defer { lock.unlock() }; return isReleased }
    var done: Bool { lock.lock(); defer { lock.unlock() }; return isDone }

    func waitForRelease(atMost limit: Duration) async {
        let backstop = Task { [weak self] in
            try? await Task.sleep(for: limit)
            self?.release()
        }
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            lock.lock()
            if isReleased { lock.unlock(); c.resume(); return }
            waiter = c
            lock.unlock()
        }
        backstop.cancel()
    }

    func release() {
        lock.lock()
        isReleased = true
        let w = waiter
        waiter = nil
        lock.unlock()
        w?.resume()
    }

    func finished() { lock.lock(); isDone = true; lock.unlock() }
}
