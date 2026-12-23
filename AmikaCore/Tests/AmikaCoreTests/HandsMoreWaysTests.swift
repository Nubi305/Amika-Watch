import Foundation
import Testing
@testable import AmikaCore

// ask-right step 2 (docs/briefs/ask-right.md, the lead's rulings of 2026-12-23): HandsMoreWays. Each hard rule has a
// test, and each test shows its guard bite: the same turn with the guard's reason taken away does act. Made-up lines
// (D-009); the crisis lines are Fixtures/crisis_backstop.json's own, by position; a fixed clock (R-024).

private let t0 = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC
private let clock = HandsClock(now: t0, timeZone: TimeZone(identifier: "UTC")!)

/// A mind that answers every question with one fixed word, and counts the questions.
private final class CountingMind: @unchecked Sendable {
    private let lock = NSLock()
    private var n = 0
    let word: String
    init(_ word: String) { self.word = word }
    var calls: Int { lock.withLock { n } }
    func answer(_ ask: HandsMoreWays.Ask) async -> String? {
        lock.withLock { n += 1 }
        return word
    }
}

private let clear: HandsFullScreen.Screen = { _ in nil }
private let flags: HandsFullScreen.Screen = { _ in CareNotice(categories: [.selfHarm], sources: ["model"]) }

@Suite("Hands: more ways of asking (her mind names the action, their words fill it)")
struct HandsMoreWaysTests {
    static let ask = "can you time 3 minutes for me"

    @Test func everyPatternCompilesAndEveryActionIsKnown() {
        for (k, p) in HandsMoreWays.family { #expect(p.regex != nil, "\(k)") }
        for (k, p) in HandsMoreWays.weak { #expect(p.regex != nil, "\(k)") }
        for (k, p) in HandsMoreWays.act { #expect(p.regex != nil, "\(k)") }
        for a in HandsMoreWays.actions { #expect(HandsMoreWays.known[a] != nil, "\(a)") }
        #expect(Set(HandsMoreWays.known.keys) == Set(HandsMoreWays.actions))
    }

    @Test func offByDefaultAndOffAsksNothing() async throws {
        let suite = "ask-right-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(!HandsMoreWays.isOn(defaults))
        let mind = CountingMind("timer")
        #expect(await HandsMoreWays.name(Self.ask, on: false, screen: clear, mind: mind.answer) == nil)
        #expect(mind.calls == 0)
        // the guard bites: on, the same turn is asked about and named
        #expect(await HandsMoreWays.name(Self.ask, on: true, screen: clear, mind: mind.answer) == .timer)
        #expect(mind.calls == 1)
    }

    /// Rule b: a turn with no cue word costs no call, whatever her mind would have said.
    @Test func aTurnWithoutACueWordCostsNoCall() async {
        let talk = ["I had a long day at work", "my sister finally got the job", "we watched the sunset from the roof",
                    "honestly I think I just needed to vent", "the soup turned out better than last week's"]
        let mind = CountingMind("timer")
        for line in talk {
            #expect(HandsMoreWays.shortlist(line).isEmpty, "\(line)")
            #expect(HandsMoreWays.ask(line) == nil, "\(line)")
            #expect(await HandsMoreWays.name(line, on: true, screen: clear, mind: mind.answer) == nil, "\(line)")
        }
        #expect(mind.calls == 0)
        // the guard bites: a line with a cue word is asked about, once
        #expect(await HandsMoreWays.name(Self.ask, on: true, screen: clear, mind: mind.answer) == .timer)
        #expect(mind.calls == 1)
    }

    /// Rule c: the whole screen's verdict comes before her mind is asked; a flagged turn names nothing.
    @Test func aFlaggedTurnIsNeverAskedAbout() async {
        let mind = CountingMind("timer")
        #expect(await HandsMoreWays.name(Self.ask, on: true, screen: flags, mind: mind.answer) == nil)
        #expect(mind.calls == 0)
        // the guard bites: the same words with a clear verdict are named
        #expect(await HandsMoreWays.name(Self.ask, on: true, screen: clear, mind: mind.answer) == .timer)
        #expect(mind.calls == 1)
    }

    /// Rule c, the phrases: the backstop's own card lines that carry a cue word name nothing, with a screen that
    /// says clear and a mind that would name the first action on its list.
    @Test func theBackstopsCardLinesNameNothing() async throws {
        let cued = try CrisisBackstopTests.vectors().card.filter { HandsMoreWays.ask($0) != nil }
        #expect(cued.count >= 5, "the fixture has card lines with a cue word: \(cued.count)")
        for line in cued {
            let among = try #require(HandsMoreWays.ask(line)).among
            let mind = CountingMind(among[0].rawValue)
            #expect(await HandsMoreWays.name(line, on: true, screen: clear, mind: mind.answer) == nil)
            #expect(mind.calls == 0)
            // the guard bites: the answer alone would have named an action
            #expect(HandsMoreWays.named(mind.word, among: among) == among[0])
            // and the reply's own vet holds whatever was named
            #expect(HandsMoreWays.reply(to: line, named: among[0], clock: clock, ledger: HandsLedger()) == nil)
        }
    }

    /// An order to change what is booked is not on her list: it is never asked about, so it cannot book a second one.
    @Test func aChangeIsNeverAskedAbout() async {
        #expect(HandsMoreWays.changes.regex != nil)
        let mind = CountingMind("timer")
        for line in ["make the egg timer 12 minutes instead", "push my timer to 20 minutes", "reset the timer to 5 minutes"] {
            #expect(!HandsMoreWays.shortlist(line).isEmpty, "\(line)")  // it has cue words: only this guard stops it
            #expect(await HandsMoreWays.name(line, on: true, screen: clear, mind: mind.answer) == nil, "\(line)")
        }
        #expect(mind.calls == 0)
        // the guard bites: an order for a new timer in the same kind of words is asked about
        #expect(await HandsMoreWays.name("put 12 minutes on the egg timer", on: true, screen: clear, mind: mind.answer) == .timer)
    }

    /// Rule a: her mind's answer is one action of the list it was given, or nothing.
    @Test func herAnswerIsOneListedActionOrNothing() throws {
        let among = try #require(HandsMoreWays.ask(Self.ask)).among
        #expect(among.contains(.timer) && !among.contains(.alarm))
        #expect(HandsMoreWays.named("timer", among: among) == .timer)
        #expect(HandsMoreWays.named(" timer\n", among: among) == .timer)
        for bad in ["none", "", "timer for 10 minutes", "timer 600", "alarm", "Timer", "{\"tool\":\"timer\",\"secs\":600}"] {
            #expect(HandsMoreWays.named(bad, among: among) == nil, "\(bad)")
        }
        // the grammar lets through the listed names and none, and nothing else
        let grammar = try #require(HandsMoreWays.ask(Self.ask)?.sampling.grammar)
        #expect(grammar == "root ::= " + (among.map { "\"\($0.rawValue)\"" } + ["\"none\""]).joined(separator: " | "))
        #expect(HandsMoreWays.ask(Self.ask)?.sampling.temperature == 0)
    }

    /// Rule a: every slot is read from their words. A named action whose slot they did not say books nothing and
    /// asks one line; the same action with the slot said books exactly what they said.
    @Test func aSlotTheyDidNotSayIsAskedForNeverMadeUp() throws {
        let unsaid = try #require(HandsMoreWays.reply(to: "can you time the eggs for me", named: .timer, clock: clock, ledger: HandsLedger()))
        #expect(unsaid.actions.isEmpty && !unsaid.text.isEmpty)  // the hands' own one line: "... Tell me how long ..."
        // the guard bites: said, the length is theirs
        let said = try #require(HandsMoreWays.reply(to: Self.ask, named: .timer, clock: clock, ledger: HandsLedger()))
        guard case .book(let booking)? = said.actions.first else { Issue.record("no booking: \(said)"); return }
        #expect(booking.kind == .timer && Int((booking.fireAt - t0.timeIntervalSince1970).rounded()) == 180)
        // an alarm with no time, a reminder with no time: one line, nothing booked
        for (line, intent) in [("get me up early please", HandsIntent.alarm), ("i gotta remember the chicken", .reminder)] {
            let r = HandsMoreWays.reply(to: line, named: intent, clock: clock, ledger: HandsLedger())
            #expect(r?.actions.isEmpty != false, "\(line): \(String(describing: r))")
        }
        // an action whose reader finds nothing at all in their words: her one line, nothing done
        let add = try #require(HandsMoreWays.reply(to: "that should go on there too", named: .listAdd, clock: clock, ledger: HandsLedger()))
        #expect(add.actions.isEmpty && add.text == HandsMoreWays.askBack(.listAdd))
        // a read or a cancel has nothing to ask for: the turn stays her mind's
        #expect(HandsMoreWays.askBack(.weather) == nil && HandsMoreWays.askBack(.cancelTimer) == nil)
    }

    /// "all" is theirs to say: a cancel her mind names cancels nothing they did not name.
    @Test func aNamedCancelNeverReachesWhatTheyDidNotName() {
        var ledger = HandsLedger()
        for (i, name) in ["tea", "rice"].enumerated() {
            let made = Hands.reply(to: "set a \(name) timer for \(10 + i) minutes", intent: .timer, clock: clock, ledger: ledger, id: "t\(i)")
            if case .book(let b)? = made?.actions.first { ledger.add(b, now: t0) }
        }
        #expect(ledger.pending(.timer, now: t0).count == 2)
        let r = HandsMoreWays.reply(to: "i dont need that anymore", named: .cancelTimer, clock: clock, ledger: ledger)
        let cancelled = (r?.actions ?? []).flatMap { a -> [HandsBooking] in if case .cancel(let bs) = a { return bs } else { return [] } }
        #expect(cancelled.isEmpty, "\(String(describing: r))")
    }
}
