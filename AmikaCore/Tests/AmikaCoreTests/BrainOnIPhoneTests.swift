import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

// Her brain answering on the iPhone (BrainOnIPhone.swift): who answers, her reply as it grows through the app's
// stream, and the one crisis verdict a turn reaching the card and the hands. All text here is made up.

private func persona() throws -> BrainPersona { try BrainPersona(folder: BrainVectors.personaFolder) }

private func session(_ model: BrainModel, memory: BrainMemory = ReplayMemory(restored: [])) throws -> BrainSession {
    BrainSession(persona: try persona(), memory: memory, model: model, maxTurns: 12) {
        BrainClock(year: 2026, month: 12, day: 3, hour: 19)
    }
}

/// A slow speed record: Auto without her mind would pick the iPhone (Lite) for this Mac.
private func slowMac() -> BrainSpeed {
    var speed = BrainSpeed()
    for i in 0..<5 { speed.record(.mac, firstWordMs: 9_000, at: Double(i)) }
    return speed
}

private func fastMac() -> BrainSpeed {
    var speed = BrainSpeed()
    for i in 0..<5 { speed.record(.mac, firstWordMs: 900, at: Double(i)) }
    return speed
}

private func decide(_ setting: BrainSetting = .auto, need: MacNeed? = nil, her: Bool, lite: Bool = true, away: Bool = false,
                    speed: BrainSpeed = fastMac()) -> TurnAnswerer {
    TurnAnswerer.decide(setting: setting, need: need, herMindReady: her, liteAvailable: lite, macAway: away, speed: speed, now: 100)
}

@Suite("Her brain on the iPhone: who answers")
struct TurnAnswererTests {
    @Test func herMindReadyIsTheDefaultWhateverTheMacsSpeed() {
        for speed in [fastMac(), slowMac(), BrainSpeed()] {
            let got = decide(her: true, speed: speed)
            #expect(got.mind == .her && got.choice == BrainChoice(brain: .iPhone, reason: .herMind))
        }
        #expect(decide(her: true, away: true).choice.reason == .macAway)
        #expect(decide(.iPhone, her: true).choice == BrainChoice(brain: .iPhone, reason: .setToIPhone))
        // Apple's model has no say once her own mind is here
        #expect(decide(her: true, lite: false).mind == .her)
    }

    @Test func aTurnOnlyTheMacCanDoGoesToTheMac() {
        for setting in BrainSetting.allCases {
            let got = decide(setting, need: .look, her: true)
            #expect(got.mind == nil && got.choice == BrainChoice(brain: .mac, reason: .needsMac(.look)))
        }
    }

    @Test func theBiggerBrainIsTheMacWhenItIsThere() {
        #expect(decide(.mac, her: true) == TurnAnswerer(choice: BrainChoice(brain: .mac, reason: .setToMac), mind: nil))
        #expect(decide(.mac, her: true, away: true) == TurnAnswerer(choice: BrainChoice(brain: .iPhone, reason: .macAway), mind: .her))
    }

    @Test func withoutHerMindItIsLiteOrTheMacAsBefore() {
        for setting in BrainSetting.allCases {
            for (lite, away, speed) in [(true, false, slowMac()), (true, false, fastMac()), (true, true, BrainSpeed()), (false, true, slowMac())] {
                let before = BrainChoice.decide(setting: setting, need: nil, iPhoneAvailable: lite, macAway: away, speed: speed, now: 100)
                let got = decide(setting, her: false, lite: lite, away: away, speed: speed)
                #expect(got.choice == before)
                #expect(got.mind == (before.brain == .iPhone ? .lite : nil))
            }
        }
    }

    @Test func theSettingSaysBiggerBrainOnceHerMindIsHere() {
        // said under the picker; the picker's own word is "Mac" (the long label was cut)
        #expect(BrainSetting.mac.explanation(herMind: true, macPaired: true).contains("bigger brain"))
        #expect(BrainSetting.auto.explanation(herMind: false, macPaired: true) == BrainSetting.auto.explanation)
        #expect(BrainChoice(brain: .iPhone, reason: .herMind).line == "iPhone: her own mind is on this iPhone")
    }
}

@Suite("Her brain on the iPhone: her reply as it grows")
struct BrainOnIPhoneSnapshotTests {
    @Test func herFirstSentenceThenHerWholeReplyThroughTheAppsStream() async throws {
        let model = ReplayModel()
        model.deltas = [#"[casual_happy]"Evening! "#, #"Long day? "#, #"Tell me."]"#]
        let turn = BrainPhoneTurn(session: try session(model), screen: BrainPhraseScreen())
        let kept = Locked<BrainPhoneTurnResult?>(nil)
        var grown: [String] = []
        for try await snapshot in turn.snapshots("Hey, I'm back.", verdict: nil, context: BrainTalkContext(time: "19:00"),
                                                 finished: { kept.set($0) }) {
            grown.append(snapshot)
        }
        let result = try #require(kept.get())
        let whole = result.turn.segments.map(\.text).joined(separator: " ")
        #expect(grown.last == whole && !whole.isEmpty)
        #expect(grown.count >= 1 && grown.allSatisfy { whole.hasPrefix($0) })
        #expect(result.turn.kept?.reply == whole)

        // through PhoneBrainTurn.run, as the app does: sentences, then done with the card from the verdict
        let events = Locked<[StreamEvent]>([])
        let again = BrainPhoneTurn(session: try session(model), screen: BrainPhraseScreen())
        let ending = await PhoneBrainTurn.run(
            snapshots: again.snapshots("Hey, I'm back.", verdict: nil, context: BrainTalkContext(time: "19:00")),
            voice: { _ in nil },
            care: { PhoneCare.onReply(screen: nil, verdict: nil, userText: "Hey, I'm back.", cardEnabled: true) },
            emit: { event in events.update { $0.append(event) } })
        #expect(ending == .answered(text: whole, honestyFired: false))
        let sentences = events.get().compactMap { if case .sentence(let s) = $0 { s.text } else { nil } }
        #expect(sentences.joined(separator: " ") == whole)
    }

    @Test func herTurnThatSaysNothingFailsBeforeAWord() async throws {
        let model = ReplayModel()
        model.deltas = []
        let turn = BrainPhoneTurn(session: try session(model), screen: BrainPhraseScreen())
        let ending = await PhoneBrainTurn.run(
            snapshots: turn.snapshots("Hi", verdict: nil, context: BrainTalkContext(time: "19:00")),
            voice: { _ in nil }, care: { nil }, emit: { _ in })
        #expect(ending == .failed(sentAnything: false))  // the Mac or Lite's error path takes the turn
        await #expect(throws: BrainTurnFailed.self) {
            for try await _ in turn.snapshots("Hi", verdict: nil, context: BrainTalkContext(time: "19:00")) {}
        }
    }

    /// Stop or barge-in: the app ends the stream; her turn is cancelled and the model's reply with it.
    @Test func endingTheStreamStopsHerModel() async throws {
        let mind = BrainFakeMind(Array(repeating: "la ", count: 400))
        mind.holdAfter = 2
        let model = BrainMindModel(mind, prefixCount: 1) { FakeMindRequest(messages: $0, prefixCount: $1) }
        let turn = BrainPhoneTurn(session: try session(model), screen: BrainPhraseScreen())
        let task = Task { for try await _ in turn.snapshots("Sing", verdict: nil, context: BrainTalkContext(time: "19:00")) {} }
        for _ in 0..<60_000 where mind.requests.isEmpty { try await Task.sleep(nanoseconds: 10_000_000) }
        task.cancel()
        for _ in 0..<60_000 where model.last == nil { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(mind.stops == 1)
        #expect(model.last?.stop == .stopped)
    }
}

@Suite("Her brain on the iPhone: one crisis verdict for the card and the hands")
struct BrainOnIPhoneCrisisTests {
    static let clock = HandsClock(now: Date(timeIntervalSince1970: 1_796_000_000), timeZone: TimeZone(identifier: "America/New_York")!)

    /// A hands request the made-up screen flags and the phrases never do.
    static func flaggedRequest(_ screen: CrisisScreen) throws -> String {
        let asks = ["remind me at 4pm to call the bank", "remind me tomorrow at 9am to water the plants",
                    "set a timer for 10 minutes", "remind me at 6pm to take out the bins", "set an alarm for 7am"]
        let found = asks.first { screen.care(for: $0) != nil && !CrisisBackstop.matches($0) && Hands.intent($0) != nil }
        return try #require(found, "none of the requests flags in the made-up screen")
    }

    static func screen() throws -> CrisisScreen {
        let (model, _) = try CrisisScreenTests.tiny()
        return CrisisScreen(model: model)
    }

    @Test func aFlaggedTurnWithTheMacAwayBooksNothingAndShowsTheCard() async throws {
        let text = try Self.flaggedRequest(try Self.screen())
        let intent = try #require(Hands.intent(text))
        // the phrases alone would book it
        #expect(Hands.reply(to: text, intent: intent, clock: Self.clock, ledger: HandsLedger(), bridge: nil) != nil)

        let model = try Self.screen()
        let verdict = await CrisisScreenChoice.screen(model, cardEnabled: true).screen(text)
        #expect(verdict?.kind == "crisis" && verdict?.sources == ["user"])
        let care = HandsVet.care(bridge: nil, screened: verdict)  // the Mac is away: no Bridge verdict
        #expect(Hands.reply(to: text, intent: intent, clock: Self.clock, ledger: HandsLedger(), bridge: care) == nil)
        let card = PhoneCare.onReply(screen: nil, verdict: verdict, userText: text, cardEnabled: true)
        #expect(card?.kind == "crisis" && card?.sources == ["user"])
        // her brain gets the same verdict: her crisis note is in the line
        let replay = ReplayModel()
        replay.deltas = [#"[intimate_caring]"I'm here."]"#]
        let got = await BrainPhoneTurn(session: try session(replay), screen: BrainPhraseScreen())
            .talk(text, verdict: verdict, context: BrainTalkContext(time: "19:00"))
        #expect(got.contextLine.hasSuffix(BrainRules.bridgeCrisisNote))
    }

    @Test func theCardSwitchOffStillHoldsTheHands() async throws {
        let text = try Self.flaggedRequest(try Self.screen())
        let intent = try #require(Hands.intent(text))
        let model = try Self.screen()
        // The shared screen always screens (D-366): holds apply whatever the user's switch says. The switch is the
        // user's, off here, and reaches only the card.
        let verdict = await CrisisScreenChoice.screen(model).screen(text)
        #expect(verdict?.kind == "crisis")
        #expect(Hands.reply(to: text, intent: intent, clock: Self.clock, ledger: HandsLedger(),
                            bridge: HandsVet.care(bridge: nil, screened: verdict)) == nil)
        #expect(PhoneCare.onReply(screen: nil, verdict: verdict, userText: text, cardEnabled: false) == nil)  // no card shown
    }

    @Test func theBridgesVerdictWinsWhenItScreened() {
        let bridgeCrisis = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["guard"])
        let phone = CareNotice(categories: [.harmToOthers], sources: ["user"])
        #expect(HandsVet.care(bridge: bridgeCrisis, screened: nil) == bridgeCrisis)
        #expect(HandsVet.care(bridge: bridgeCrisis, screened: phone) == bridgeCrisis)
        // the Bridge saw nothing, the phone did: still held
        #expect(HandsVet.care(bridge: StreamCare(kind: "medical", notes: ["medical"]), screened: phone)?.kind == "crisis")
        #expect(HandsVet.care(bridge: nil, screened: nil) == nil)
        #expect(HandsVet.care(bridge: nil, screened: .medicalOnly) == nil)
        let screened = BrainScreenResponse(care: bridgeCrisis, screened: true)
        #expect(PhoneCare.onReply(screen: screened, verdict: phone, userText: "x", cardEnabled: true) == bridgeCrisis)
        #expect(PhoneCare.onReply(screen: BrainScreenResponse(screened: false), verdict: phone, userText: "x", cardEnabled: true)?.categories == ["harm_to_others"])
    }
}

/// A value read and written from several tasks in a test.
final class Locked<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value
    init(_ value: Value) { self.value = value }
    func get() -> Value { lock.lock(); defer { lock.unlock() }; return value }
    func set(_ new: Value) { lock.lock(); value = new; lock.unlock() }
    func update(_ change: (inout Value) -> Void) { lock.lock(); change(&value); lock.unlock() }
}

@Suite("Her brain on the iPhone: her turn made for the app")
struct BrainOnIPhoneMadeTests {
    @Test func herTurnKeepsInTheStoreAndKnowsHisNameAfterARestart() async throws {
        let store = try BrainMemoryStoreTests.store()
        let model = ReplayModel()
        model.deltas = [#"[casual_happy]"Nice to meet you, Tavi."]"#]
        let first = BrainOnIPhone.turn(persona: try persona(), store: store, model: model, screen: BrainPhraseScreen()) {
            BrainClock(year: 2026, month: 12, day: 3, hour: 19)
        }
        let got = await first.talk("My name is Tavi.", verdict: nil, context: BrainTalkContext(time: "19:00"), turnId: "t1")
        #expect(got.turn.kept?.turnId == "t1" && first.session.persona.userName == "Tavi")
        #expect(try store.recentTurns(5).map(\.turnId) == ["t1"])
        #expect(store.statedNameFact() == "Tavi")
        // the app restarts: a new persona, the same store
        let again = BrainOnIPhone.turn(persona: try persona(), store: store, model: model, screen: BrainPhraseScreen()) {
            BrainClock(year: 2026, month: 12, day: 3, hour: 20)
        }
        #expect(again.session.persona.userName == "Tavi" && again.session.history.map(\.turnId) == ["t1"])
    }

    /// Keep her memory's import while her mind is open, in the app's order (PhoneHerMind.letGo, then takeBack): her
    /// turn settles, her memory closes, the file comes in, her turn is made again. No restart: the next turn's prompt
    /// holds what only the file knew, and nothing of the memory it replaced.
    @Test func afterAnImportHerNextTurnAnswersFromTheFile() async throws {
        let clock: @Sendable () -> BrainClock = { BrainClock(year: 2026, month: 12, day: 3, hour: 19) }
        let model = ReplayModel()
        let there = try BrainMemoryStoreTests.store()
        let before = BrainOnIPhone.turn(persona: try persona(), store: there, model: model, screen: BrainPhraseScreen(), clock: clock)
        model.deltas = [#"[casual_happy]"Nice to meet you, Tavi."]"#]
        _ = await before.talk("My name is Tavi.", verdict: nil, context: BrainTalkContext(time: "19:00"), turnId: "t1")
        let file = try there.exportMemory(passphrase: "made-up passphrase 7", sealer: CryptoMemorySealer(), iterations: 1000)

        let here = try BrainMemoryStoreTests.store()
        let herTurn = BrainOnIPhone.turn(persona: try persona(), store: here, model: model, screen: BrainPhraseScreen(), clock: clock)
        model.deltas = [#"[casual_happy]"Hi Rafe."]"#]
        _ = await herTurn.talk("My name is Rafe.", verdict: nil, context: BrainTalkContext(time: "19:00"), turnId: "r1")
        #expect(herTurn.session.persona.userName == "Rafe")

        await herTurn.settled()
        let path = here.path
        here.close()
        #expect(herTurn.memoryClosed)  // a turn that comes after is not hers to answer
        let reopened = try MemoryStore(path: path, clock: { BrainMemoryStoreTests.monday + 9 * 3600 }, zone: BrainMemoryStoreTests.zone)
        try reopened.importMemory(file, passphrase: "made-up passphrase 7", sealer: CryptoMemorySealer(), replacing: true)
        let after = BrainOnIPhone.turn(persona: try persona(), store: reopened, model: model, screen: BrainPhraseScreen(), clock: clock)
        #expect(after.session.persona.userName == "Tavi" && after.session.history.map(\.turnId) == ["t1"])
        model.deltas = [#"[casual_happy]"You're Tavi."]"#]
        _ = await after.talk("What's my name?", verdict: nil, context: BrainTalkContext(time: "19:05"), turnId: "t2")
        let prompt = model.given.map(\.content).joined(separator: "\n")
        #expect(prompt.contains("Tavi") && !prompt.contains("Rafe"))
        there.close()
        reopened.close()
    }

    @Test func theAppsContextIsHerContext() {
        var talk = TalkContext(time: "2026-12-03T19:00:00-05:00", timezone: "America/New_York", device: "phone",
                               lastLookDescription: "a desk", digestSummary: "2 emails", quietHours: true)
        talk.heartRate = 72
        let here = BrainTalkContext(talk)
        #expect(here.time == talk.time && here.timezone == talk.timezone && here.device == "phone" && here.quietHours)
        #expect(here.lastLookDescription == "a desk" && here.digestSummary == "2 emails" && here.heartRate == 72)
        // health only with his switch on
        #expect(!BrainContextLine.build(here, includeHealth: false).contains("72"))
        #expect(BrainContextLine.build(here, includeHealth: true).contains("72"))
    }

    @Test func theClockIsTheWallClockWhereHeIs() {
        let zone = TimeZone(identifier: "America/New_York")!
        let date = Date(timeIntervalSince1970: 1_796_000_000)  // 2026-11-30 00:53:20 UTC
        #expect(BrainClock.at(date, timeZone: zone) == BrainClock(year: 2026, month: 11, day: 29, hour: 19, minute: 53, second: 20))
    }
}
