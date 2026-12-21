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
}

private final class FailingModel: BrainModel {
    struct Broken: Error {}
    func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: Broken()) }
    }
}
