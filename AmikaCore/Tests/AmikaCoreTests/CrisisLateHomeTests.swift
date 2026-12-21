import Foundation
import Testing
@testable import AmikaCore

// crisis-late x real-tasks x smart-home (the lead's ruling D-67002: one wait, one list). A home write waits for the
// model's own verdict, never the 2 s fallback; real-tasks' hole-10 list is LateFlag's; the order the slot composed is
// read inside the same bounded wait. Made-up home (HomeHandsTests' FakeHome, D-009) and words; the "model" here is a
// fake that sees what the phrase backstop does not. Fixed clock (R-024); no fixed sleeps (R-97200).

@Suite("crisis-late: one wait for her hands and her home (D-67002)")
struct CrisisLateHomeTests {
    static let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    static let care = CareNotice(categories: [.selfHarm], sources: ["user"])
    static let everything: Set<String> = ["k1", "h1", "p1", "c1", "t1", "l1", "l2", "g1", "a1", "sc1", "sc2", "sc3", "sc4"]

    static func context(flagged: Bool) -> HomeTurnContext {
        HomeTurnContext(policy: AgentPolicy(settings: ["home.read": AgentPolicy.on, "home.control": AgentPolicy.on]),
                        allowlist: everything, source: .phone, phoneUnlocked: true, flagged: flagged)
    }

    /// The turn as the iPhone runs it: the 2 s fallback verdict (the phrase backstop: clear on these words), then the
    /// one wait (LateFlag.homeFlag) on the model's verdict, then the home.
    static func homeTurn(_ text: String, home: FakeHome, model: @escaping @Sendable () async -> CareNotice?,
                         within: TimeInterval = 600) async -> (LateFlag.Cleared, HomeTurnResult?) {
        let fallback = CrisisBackstop.care(forUserText: text, cardEnabled: true)?.showsCard == true
        let gate = await LateFlag.homeFlag(flagged: fallback, waits: LateFlag.homeWaits(ask: HomeAskGrammar.read(text), answersYes: false),
                                           within: within, model)
        guard gate != .unfinished else { return (gate, nil) }
        let result = await HomeHands.turn(text, context: context(flagged: gate == .flagged), pending: nil, now: t0,
                                          home: home, settle: .immediate())
        return (gate, result)
    }

    /// The lead's test: a light is not written on the fallback verdict. The 2 s verdict is clear; the model's flags.
    @Test func aLightIsNotWrittenOnTheFallbackVerdict() async {
        let said = "turn off the porch light"
        #expect(CrisisBackstop.care(forUserText: said, cardEnabled: true)?.showsCard != true, "the phrases see nothing")
        // before: the 2 s verdict alone decided, and the light was written
        let before = FakeHome()
        _ = await HomeHands.turn(said, context: Self.context(flagged: false), pending: nil, now: Self.t0, home: before,
                                 settle: .immediate())
        #expect(await before.writes() == ["write p1"])
        // now: the write waits for the model, which flags the turn: nothing is written, her brain answers
        let home = FakeHome()
        let (gate, result) = await Self.homeTurn(said, home: home, model: { Self.care })
        #expect(gate == .flagged && result == nil)
        #expect(await home.writes().isEmpty)
        // the model clears it: the light is written
        let clear = FakeHome()
        let (go, done) = await Self.homeTurn(said, home: clear, model: { nil })
        #expect(go == .go && done != nil)
        #expect(await clear.writes() == ["write p1"])
    }

    /// No verdict within the bound: nothing is written (fails closed).
    @Test func noVerdictInTimeWritesNothing() async {
        let never = LateGate()
        let home = FakeHome()
        let (gate, result) = await Self.homeTurn("unlock the front door", home: home, model: { await never.wait(); return nil },
                                                 within: 0.05)
        await never.open()
        #expect(gate == .unfinished && result == nil)
        #expect(await home.writes().isEmpty)
        #expect(await home.state("l1")?.lock == .unlocked, "as it was")
    }

    /// What waits: every control ask and their answer to her question; a read does not.
    @Test func whatWaits() throws {
        for said in ["turn off the porch light", "unlock the front door", "set the thermostat to 70", "turn on the coffee maker"] {
            let ask = try #require(HomeAskGrammar.read(said), "\(said)")
            #expect(LateFlag.homeWaits(ask: ask, answersYes: false), "\(said)")
        }
        let read = try #require(HomeAskGrammar.read("are the doors locked?"))
        #expect(read.isRead && !LateFlag.homeWaits(ask: read, answersYes: false))
        #expect(LateFlag.homeWaits(ask: nil, answersYes: true), "their yes to her question writes")
        // the Fable delta audit, SHOULD 3: while her question waits, other words do not wait on it
        let pending = HomePending(what: .change(try #require(HomeAskGrammar.read("unlock the front door"))),
                                  at: Date(timeIntervalSince1970: 1_800_000_000))
        #expect(LateFlag.answersYes("yes", pending: pending) && LateFlag.answersYes("yes, unlock it", pending: pending))
        #expect(!LateFlag.answersYes("what's the weather like", pending: pending), "unrelated words do not wait")
        #expect(!LateFlag.answersYes("no", pending: pending) && !LateFlag.answersYes("yes", pending: nil))
        #expect(!LateFlag.homeWaits(ask: HomeAskGrammar.read("what's the weather like"),
                                    answersYes: LateFlag.answersYes("what's the weather like", pending: pending)))
        #expect(!LateFlag.homeWaits(ask: nil, answersYes: false))
    }

    /// real-tasks' hole-10 list is the one list, and its hold is the one bounded wait, reading the composed order too.
    @Test func realTasksListAndHoldAreTheOneWait() async {
        let b = HandsBooking(id: "b1", kind: .alarm, fireAt: 100, text: "Alarm")
        for actions: [HandsReply.Action] in [[.cancel([b])], [.listAdd(list: "shopping", items: ["lemons"])],
                                             [.shortcut(ShortcutOrder(name: "Evening lights"))], [.book(b)]] {
            let reply = HandsReply(text: "", actions: actions)
            #expect(HandsFullScreen.irreversible(reply) == LateFlag.waitsForVerdict(reply))
        }
        #expect(LateFlag.words(heard: "tonight at 11", said: "remind me to post the blue envelope tonight at 11")
                == ["tonight at 11", "remind me to post the blue envelope tonight at 11"])
        #expect(LateFlag.words(heard: "Text Sam hi", said: "text sam hi") == ["Text Sam hi"], "the turn's own words once")
        // the composed order alone carries what the model flags
        let cancel = HandsReply(text: "Okay.", actions: [.cancel([b])])
        let model: HandsFullScreen.Screen = { $0.contains("blue envelope") ? Self.care : nil }
        #expect(await LateFlag.cleared(LateFlag.words(heard: "tonight at 11", said: "cancel it and post the blue envelope"),
                                       within: 600, model) == .flagged)
        #expect(await HandsFullScreen.holds(cancel, heard: "tonight at 11", said: "cancel it and post the blue envelope",
                                            within: 600, screen: model))
        #expect(await !HandsFullScreen.holds(cancel, heard: "cancel my alarm", said: nil, within: 600, screen: { _ in nil }))
        // a verdict that never comes holds it (fails closed), within the bound
        let never = LateGate()
        #expect(await LateFlag.cleared(["cancel my alarm"], within: 0.05, { _ in await never.wait(); return nil }) == .unfinished)
        await never.open()
    }

    /// The iPhone's wiring, read from its source.
    @Test func theIPhoneHasOneWait() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let hands = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        let home = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneHome.swift"), encoding: .utf8)
        #expect(!hands.contains("HandsFullScreen.holds("), "real-tasks' second wait is folded into waitsCleared")
        #expect(hands.contains("switch await waitsCleared(reply, turnId: turnId, text: text, said: read?.1) {"))
        #expect(hands.contains("let homeWaits = LateFlag.homeWaits(ask: PhoneHome.shared.ask(text), answersYes: PhoneHome.shared.answersYes(text))"))
        let gate = try #require(hands.range(of: "switch await LateFlag.homeFlag(flagged: flagged,"))
        let write = try #require(hands.range(of: "if let home = await PhoneHome.shared.turn(text, flagged: flagged,"))
        #expect(gate.upperBound < write.lowerBound, "the wait comes before any HomeKit call")
        #expect(hands.contains("PhoneHome.shared.forgetPending()  // smart-home: a question of hers about their home waits for no yes"))
        #expect(home.contains("func answersYes(_ text: String) -> Bool { LateFlag.answersYes(text, pending: waiting.pending) }"))
    }
}
