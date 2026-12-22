import Foundation
import Testing
@testable import AmikaCore

/// The app review's finding: with her mind on the iPhone, MacNeed's broad word rule sent ordinary talk to the Mac.
/// Feelings about a message, a meeting, the news or his thoughts are talk; a request for what only the Mac does is
/// the Mac's. Every line is made up.
@Suite("What only the Mac has: requests, not talk")
struct MacNeedTalkTests {
    static let talk = [
        "My sister sent me a message and I cried",
        "I had a long meeting today and I feel drained",
        "The news about my uncle made me sad",
        "I could not turn off my thoughts last night",
        "She didn't reply to my message and I'm hurt",
        "I hate this weather, it makes me so tired",
        "Work emails stress me out so much",
        "My boss's text ruined my evening",
        "I keep rereading the message he sent me",
        "The meeting went better than I expected",
        "I wish I could switch off from work",
        "Watching the news makes me anxious",
        "I got a sweet email from my old teacher",
        "My calendar is so full I can't breathe",
        "The forecast said sun but it poured on me",
        "I'm nervous about my appointment on Friday",
        "My mum never gave me permission to be sad",
        "I turned my phone off for the whole evening",
        "That newsletter I write is finally getting readers",
        "I keep thinking about what she wrote in her message",
        "Searching for a new flat is exhausting",
    ]
    static let asks: [(String, MacNeed)] = [
        ("Check my email", .mail),
        ("Can you check my messages?", .mail),
        ("Any new emails?", .mail),
        ("Read me the message from Dana", .mail),
        ("What's in my inbox", .mail),
        ("Do I have any unread mail", .mail),
        ("Who emailed me today?", .mail),
        ("Send a text to Jo saying I'm late", .mail),
        ("Approve it", .approvals),
        ("Are there any approvals waiting", .approvals),
        ("What's the weather tomorrow?", .tools),
        ("How's the weather looking for the weekend", .tools),
        ("Turn off the lights", .tools),
        ("Schedule a meeting with Dana at 3", .tools),
        ("Add lunch to my calendar", .tools),
        ("Move my dentist appointment to Monday", .tools),
        ("What's the latest news?", .tools),
        ("Play some music", .tools),
        ("Search for flights to Lisbon", .tools),
        ("Look up the opening hours of the library", .tools),
        ("Set the thermostat to 20", .tools),
    ]

    @Test("Feelings about a message, meeting, news or thoughts are talk")
    func talkIsTalk() {
        for line in Self.talk { #expect(MacNeed.of(line) == nil, "\(line)") }
    }

    @Test("A request for what only the Mac does is the Mac's")
    func requestsAreTheMacs() {
        for (line, need) in Self.asks { #expect(MacNeed.of(line) == need, "\(line)") }
    }

    static func decide(_ text: String, presence: MacPresence) -> TurnAnswerer {
        TurnAnswerer.decide(setting: .auto, need: MacNeed.of(text), herMindReady: true, liteAvailable: true,
                            macAway: presence == .away, speed: BrainSpeed(), now: 1_000)
    }

    @Test("Her mind ready, the Mac away or never paired: every talk line is hers, with no Bridge wait")
    func talkIsHersWithTheMacAway() {
        var launched = LiteSwitch()  // .full at launch, nothing tried
        #expect(MacPresence.of(paired: false, lite: launched, now: 1_000) == .away)
        #expect(MacPresence.of(paired: true, lite: launched, now: 1_000) == .unknown)
        _ = launched.record(.unreachable, now: 900)
        #expect(MacPresence.of(paired: true, lite: launched, now: 1_000) == .away)
        for line in Self.talk {
            for presence in [MacPresence.away, .unknown, .there] {
                let answerer = Self.decide(line, presence: presence)
                #expect(answerer.choice.brain == .iPhone && answerer.mind == .her, "\(line)")
                #expect(!MacPresence.probeFirst(presence, need: MacNeed.of(line), herMindReady: true), "no /health for talk")
            }
        }
    }

    @Test("A request with the Mac away: the fixed line names the Mac's part; with the Mac there it goes to the Mac")
    func requestsWithAndWithoutTheMac() {
        var there = LiteSwitch()
        _ = there.recordHealth(reachable: true, openamika: "up", now: 990)
        #expect(MacPresence.of(paired: true, lite: there, now: 1_000) == .there)
        #expect(MacPresence.of(paired: true, lite: there, now: 990 + MacPresence.fresh + 1) == .unknown)
        let mail = Self.decide("Check my email", presence: .there)
        #expect(mail.choice.brain == .mac && mail.choice.reason == .needsMac(.mail))
        #expect(MacAway.answer(mail.choice, macAway: false) == nil)
        let away = Self.decide("Check my email", presence: .away)
        #expect(MacAway.answer(away.choice, macAway: true) == MacAway.line(for: .mail))
        // Nothing known: one /health first, for a request only.
        #expect(MacPresence.probeFirst(.unknown, need: .mail, herMindReady: true))
        #expect(!MacPresence.probeFirst(.unknown, need: .mail, herMindReady: false))
        #expect(!MacPresence.probeFirst(.there, need: .mail, herMindReady: true))
    }

    @Test("The Mac's part said, then her warm reply in the same reply")
    func warmInTheSameReply() async throws {
        let line = MacAway.line(for: .mail)
        let her = AsyncThrowingStream<String, Error> { go in
            go.yield("Oh, I'm sorry it's been a rough day.")
            go.yield("Oh, I'm sorry it's been a rough day. Want to tell me about it?")
            go.finish()
        }
        var seen: [String] = []
        for try await said in MacAway.withHer(line, her) { seen.append(said) }
        #expect(seen.first == line)
        #expect(seen.last == line + " Oh, I'm sorry it's been a rough day. Want to tell me about it?")
        #expect(MacAway.contextNote(.mail).contains(MacNeed.mail.line))
        // Her mind failing: the line alone, and the reply still ends.
        let failing = AsyncThrowingStream<String, Error> { $0.finish(throwing: BrainTurnFailed(reason: "x")) }
        var alone: [String] = []
        for try await said in MacAway.withHer(line, failing) { alone.append(said) }
        #expect(alone == [line])
    }

    @Test("The app knows the Mac's presence before the turn and says the Mac's part with her reply")
    func theAppUsesIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("MacPresence.of(paired: paired, lite: liteSwitch, now: nowStamp)"))
        // "Ready" is the pocket plan's (herReady: phone-pocket's review item 3), the away turn's too (fable-app round 4).
        // First-run step 6: the same rule, with a Mac never paired away too (AmikaCore PhoneOnlyTurn.macAway).
        #expect(model.contains("var macAway = PhoneOnlyTurn.macAway(paired: paired, liteMode: liteSwitch.mode == .lite, herMindReady: herReady,"))
        #expect(model.contains("MacPresence.probeFirst(presence, need: brain.need(heard), herMindReady: herReady)"))
        // "Send it" right after a turn about mail (D-422): the brain keeps whether this turn was about mail.
        #expect(model.contains("brain.decided(heard)"))
        // The away line with her reply: PhoneTurnRoute's macAwayWithHer (a line, her mind ready, the Mac's need).
        #expect(model.contains("let herTurnForAway = route.path == .macAwayWithHer ? herMind.turn : nil"))
        // Her reply ends with the part line when her bound cut it partway (crash-hunt review-62 SHOULD 5).
        #expect(model.contains("snapshots = MacAway.withHer(awayLine, MindCut.endingWithPartLine(\n                herTurn.snapshots(mindHeard,"))
    }
}
