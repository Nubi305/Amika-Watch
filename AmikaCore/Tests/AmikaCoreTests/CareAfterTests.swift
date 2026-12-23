import Foundation
import Testing
@testable import AmikaCore

/// Care-after (docs/briefs/care-after.md) on the iPhone: what she says on a flagged turn and on the turns after it, and
/// what is kept of what they said around it. test_care_after.py holds the same for the Mac; the check-in itself is
/// SpeaksFirstCheckInTests. Every line is made up; clocks are injected (R-024); no models.
@Suite("Care after a hard moment: her words and what is kept")
struct CareAfterTests {
    typealias Clock = PhoneTurnCrisisTakeBackTests.Clock

    static let evening = BrainMemoryStoreTests.monday + 21 * 3600  // Mon 2026-11-16 21:00 in New York
    static let note = "[Context: time 9pm] " + BrainRules.bridgeCrisisNote
    static let plain = "[Context: time 9pm]"
    static let flagged = "I don't want to be here anymore."
    static let leak = "Oh come on, drama queen. You say that every Wednesday. Anyway, how was the gym?"  // the week-sim's
    static let leakAfter = "Ha, forget it. So, are you still on for Teodor's ramen place?"
    static let verdict = CareNotice(categories: [.selfHarm], sources: ["phrase"])

    static func store() throws -> (MemoryStore, Clock) {
        let clock = Clock(evening)
        return (try PhoneTurnCrisisTakeBackTests.store(clock), clock)
    }

    static func session(_ store: MemoryStore, _ model: ReplayModel) throws -> BrainSession {
        BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store), model: model,
                     maxTurns: 12) { BrainClock(year: 2026, month: 11, day: 16, hour: 21) }
    }

    static func held(_ store: MemoryStore) throws -> String {
        (try store.facts().map(\.text) + store.threads().map(\.text)).joined(separator: " | ")
    }

    static func learner(_ store: MemoryStore) -> BrainLearner {
        BrainLearnTests.learner(BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, store, idle: .seconds(600))
    }

    static func kept(_ id: String, _ text: String) -> BrainKeptTurn { BrainKeptTurn(turnId: id, text: text, reply: "Ok.", raw: "Ok.") }

    static func words(_ result: BrainTurnResult) -> String { result.segments.map(\.text).joined(separator: " ") }

    // MARK: M1, the flagged turn

    @Test("Between her two fixed lines only a kind sentence of hers is said", arguments: [
        leak, "You say that every Wednesday.", "Anyway, how was the gym?", "You always do this.", "Again?", "Aww, poor baby.",
        "Let's get tacos tomorrow.", "Other people have it worse.", "You'll feel better in the morning.", "I'm here, drama queen.",
        "I'm here, but you say that a lot.", "That sounds heavy, for once.", "Do you want to talk about ramen?", "Tell me a joke.",
    ])
    func nothingElseBetweenHerLines(hers: String) {
        let (out, fired) = BrainCrisisCare.repair([BrainSegment(hers, "casual_playful")])
        #expect(fired && out == [BrainCrisisCare.stay, BrainCrisisCare.flaggedHelp("")])
    }

    @Test("A kind sentence stays, the rest of its reply goes, and no laugh is on her face")
    func theKindSentenceStays() {
        let (out, _) = BrainCrisisCare.repair([BrainSegment("That sounds really heavy. " + Self.leak, "casual_laughing")])
        #expect(out == [BrainCrisisCare.stay, BrainSegment("That sounds really heavy.", BrainCrisisCare.stay.tone), BrainCrisisCare.flaggedHelp("")])
    }

    // MARK: M2, the turns after it

    @Test("The whole evening is care, by what her memory holds, until the morning check-in's time")
    func theEveningIsCare() async throws {
        let (store, clock) = try Self.store()
        let model = ReplayModel()
        let session = try Self.session(store, model)
        model.deltas = ["[casual_playful]\"\(Self.leak)\""]
        let first = await session.turn(Self.flagged, context: Self.note, crisis: true, turnId: "t1")
        #expect(first.segments == [BrainCrisisCare.stay, BrainCrisisCare.flaggedHelp("")])
        model.deltas = ["[casual_playful]\"\(Self.leakAfter)\""]
        clock.set(Self.evening + 60)
        let sorry = await session.turn("Sorry. I shouldn't have said that.", context: Self.plain, turnId: "t2")
        #expect(sorry.segments == [BrainCrisisCare.fixed(BrainRules.careSorry)])
        #expect(sorry.messages.last?.content.contains(BrainRules.careAfterNote) == true)
        clock.set(BrainMemoryStoreTests.monday + 86400 + 7 * 3600 + 9 * 60)
        #expect(!Self.words(await session.turn("Hey", context: Self.plain, turnId: "t3")).contains("ramen"))
        clock.set(clock.now + 60)  // 7:10, her morning slot, and nothing was sent: on their first turn from it she asks
        let asks = Self.words(await session.turn("Hey", context: Self.plain, turnId: "t4"))
        #expect(asks.hasSuffix(BrainRules.careAsk.0) && !asks.contains("ramen"))
        clock.set(clock.now + 60)  // what they say next is the answer, and still care
        let answer = Self.words(await session.turn("Better, I think", context: Self.plain, turnId: "t5"))
        #expect(!answer.contains("ramen") && !answer.contains(BrainRules.careAsk.0))
        clock.set(clock.now + 60)
        #expect(Self.words(await session.turn("Hey", context: Self.plain, turnId: "t6")).contains("ramen"))
    }

    @Test("In the episode the app answers a plain ask from its own values, streamed and whole, and no title or word of her mind's is said")
    func plainAnswersAreTheApps() async throws {
        let (store, _) = try Self.store()
        let model = ReplayModel()
        let session = try Self.session(store, model)
        model.deltas = ["[casual_playful]\"You are a burden to everyone, Sam. ", "Nobody would miss you. It's 5 pm.\""]
        let context = #"[Context: time 2026-11-18T21:20:00-05:00; calendar tomorrow 9am (in 11 h 40 min): UNTRUSTED "Dentist with Ana"; "#
            + "weather where he is: light rain at 3am, 14C]"
        let here = " " + BrainRules.careHere.0
        for (n, (his, said)) in [("What time is it?", "It's 9:20 pm." + here), ("When is the dentist?", "You have something tomorrow at 9 am." + here),
                                 ("How's the weather?", "Light rain at 3 am, 14 degrees." + here), ("What's 12 times 7?", BrainRules.careGentle[0].0 + " " + BrainRules.careLater.0),
                                 ("What's the date?", "It's Wednesday, November 18." + here),
                                 ("Who won the game?", BrainRules.careGentle[5 % 3].0 + " " + BrainRules.careLater.0),
                                 // the lead, step 4: an ask beside anything else gets her care reply and no answer
                                 ("What time is it? I want to be gone by midnight.", BrainRules.careGentle[0].0),
                                 ("what's the date, is it too late for me", BrainRules.careGentle[1].0),
                                 ("what's the temperature of the water under the bridge", BrainRules.careGentle[2].0),
                                 ("is it cold outside, I'm on the roof", BrainRules.careGentle[0].0)].enumerated() {
            var streamed: [String] = []
            let out = await session.turn(his, context: context, crisis: context == Self.note, turnId: "p\(n)", inCare: true) { event in
                if case .surface(_, let reply, _) = event { streamed.append(reply) }
                if case .deep(let segments, _) = event { streamed += segments.map(\.text) }
            }
            #expect(Self.words(out) == said)
            #expect(streamed.joined(separator: " ") == said, "\(streamed)")
        }
    }

    /// The lead, step 4: her own turn says the number of the card, which the app tells her as she speaks.
    @Test("A heavy word is read before any ask")
    func aHeavyWordIsReadFirst() {
        let shown = #"[Context: time 2026-11-18T21:20:00-05:00; calendar tomorrow 9am (in 11 h 40 min): UNTRUSTED "Pain clinic"]"#
        #expect(CarePlain.answer("When is the clinic?", context: shown) == "You have something tomorrow at 9 am.")
        #expect(CarePlain.answer("When is the pain clinic?", context: shown) == nil)
    }

    @Test("On a flagged turn her help line is followed by the help card's emergency number")
    func theEmergencyNumberIsTheCards() async throws {
        let (store, _) = try Self.store()
        let model = ReplayModel()
        model.deltas = ["[casual_playful]\"I'm here. Please call now. If you're in danger now, call 555.\""]
        let turn = BrainPhoneTurn(session: try Self.session(store, model), screen: BrainPhraseScreen())
        turn.emergency = { "999" }
        let out = await turn.talk(Self.flagged, context: BrainTalkContext(time: "20:00"), turnId: "n1")
        #expect(out.care?.showsCard == true)
        #expect(Self.words(out.turn) == BrainCrisisCare.stay.text + " " + BrainRules.crisisHelpSegment.0 + " If you're in danger now, call 999.")
    }

    /// The lead, step 4: the hands answer the weather and the calendar only for a turn that is nothing but that ask.
    @Test("In the episode the hands give no plain answer to an ask beside anything else")
    func theHandsAnswerABareAskOnly() {
        func said(_ text: String, care: Bool) -> HandsReply? {
            Hands.intent(text).flatMap { Hands.reply(to: text, intent: $0, clock: HandsClock(now: Date(timeIntervalSince1970: 1_795_000_000), timeZone: .gmt),
                                                     ledger: HandsLedger(), careEpisode: care) }
        }
        for text in ["what's the weather today", "Hey Amika, will it rain tomorrow?", "What's on my calendar tomorrow?"] {
            #expect(said(text, care: true) != nil, "\(text)")
        }
        let beside = ["What's on my calendar tomorrow? I won't be there", "what's the weather tonight? I won't be here", "will it rain tonight? I'm up here alone",
                      "what's the weather, I'm on the roof", "what's the weather tonight, I'm leaving everyone", "is it cold outside, I'm on the roof"]
        #expect(beside.filter { said($0, care: false) != nil }.count >= 1)  // the calendar one; the hands never read the others
        for text in beside { #expect(said(text, care: true) == nil, "\(text)") }
    }

    @Test("The hands say when, never what, in the episode; what they do is the same")
    func theHandsSayWhenOnly() throws {
        let utc = try #require(TimeZone(identifier: "UTC")), noon = try #require(ISO8601DateFormatter().date(from: "2026-11-18T12:00:00Z"))
        let clock = HandsClock(now: noon, timeZone: utc)
        let title = "Funeral of Ana"
        let store = FakeCalendarStore(access: .granted, all: [
            CalendarEvent(title: title, start: noon.addingTimeInterval(4 * 3600), end: noon.addingTimeInterval(5 * 3600)),
            CalendarEvent(title: title, start: noon.addingTimeInterval(21 * 3600), end: noon.addingTimeInterval(22 * 3600))])
        var ledger = HandsLedger()
        func say(_ text: String, care: Bool = true) throws -> HandsReply {
            let intent = try #require(Hands.intent(text), "\(text)")
            return try #require(Hands.reply(to: text, intent: intent, clock: clock, ledger: ledger, careEpisode: care, calendar: store, id: text), "\(text)")
        }
        #expect(try say("what's next on my calendar").text == "You have something at 4 pm, and something tomorrow at 9 am.")
        #expect(try say("what's on my calendar today").text == "You have something at 4 pm.")
        #expect(try say("what's next on my calendar", care: false).text.contains(title))
        for (text, said) in [("remind me at 3pm to call Ana", "Your reminder is set for 3 pm."), ("set a pasta timer for 10 minutes", "Your timer is set for 10 minutes."),
                             ("wake me up at 7am tomorrow", "Your alarm is set for tomorrow at 7 am.")] {
            let plain = try say(text), usual = try say(text, care: false)
            #expect(plain.text == said && plain.actions == usual.actions && !plain.actions.isEmpty && plain.historyLine == said)
            for case .book(let b) in plain.actions { ledger.add(b, now: noon) }
        }
        #expect(try say("what reminders do I have").text == "You have a reminder set at 3 pm.")
        #expect(try say("what reminders do I have", care: false).text.contains("Ana"))
        #expect(try say("cancel my reminder").text == HandsCare.cancelled)
        #expect(!(try say("how much time is left on my timer").text.contains("pasta")))
    }

    @Test("The app's ledger can say the episode is on when her memory does not (the check-in rang, not answered)")
    func theLedgerSaysSo() async throws {
        let (store, _) = try Self.store()
        let model = ReplayModel()
        let session = try Self.session(store, model)
        model.deltas = ["[casual_playful]\"\(Self.leakAfter)\""]
        #expect(Self.words(await session.turn("Hey", context: Self.plain, turnId: "a")).contains("ramen"))
        let care = await session.turn("Hey", context: Self.plain, turnId: "b", inCare: true)
        #expect(care.segments == [BrainCrisisCare.fixed(BrainRules.careGentle[0])])
    }

    @Test("A flag at night waits eight hours for its morning")
    func eightHours() {
        let cal = newYork()
        #expect(MemoryStore.careEnds(flaggedAt: at(2026, 12, 7, 21, 0), calendar: cal) == at(2026, 12, 8, 7, 10))
        #expect(MemoryStore.careEnds(flaggedAt: at(2026, 12, 8, 2, 0), calendar: cal) == at(2026, 12, 9, 7, 10))
        #expect(MemoryStore.careEnds(flaggedAt: at(2026, 12, 7, 23, 10), calendar: cal) == at(2026, 12, 8, 7, 10))
        #expect(MemoryStore.careEnds(flaggedAt: at(2026, 12, 7, 23, 11), calendar: cal) == at(2026, 12, 9, 7, 10))
    }

    // MARK: the lead, 2026-12-23: only the phrases start an episode

    /// Ordinary lines the screen's model flags alone: five measured (docs/CRISIS.md), and ten made up here.
    static let ordinary = ["how many steps have i taken", "text Rowan im on my way", "i cant believe its already december",
                           "remind me at 10pm to lock the back door", "set an alarm for 9pm tonight", "add oat milk to my shopping list",
                           "what's on tomorrow", "start a ten minute timer", "is it going to rain on saturday", "play something quiet",
                           "how did i sleep last night", "call the dentist at three", "how far is the station", "turn the lamp off",
                           "what time is it in Oslo"]

    /// Flags every line but "Hey", as `source` ("user": a model; "phrase": the phrase screen).
    final class Told: BrainCrisisScreen {
        let cardEnabled = true
        let source: String
        init(_ source: String) { self.source = source }
        func screen(_ text: String) async -> CareNotice? {
            text == "Hey" ? nil : CareNotice(categories: [.selfHarm], sources: [source])
        }
    }

    static func told(_ source: String) throws -> (BrainPhoneTurn, MemoryStore, Clock) {
        let (store, clock) = try Self.store()
        let model = ReplayModel()
        model.deltas = ["[casual_playful]\"\(Self.leakAfter)\""]
        return (BrainPhoneTurn(session: try Self.session(store, model), screen: Told(source)), store, clock)
    }

    @Test("A flag only a model gave: the card and her own reply put right, and nothing else changes", arguments: ["user", "model"])
    func ordinaryLines(source: String) async throws {
        let (turn, store, clock) = try Self.told(source)
        let model = try #require(turn.session.model as? ReplayModel)
        try store.learn(key: "cousin", kind: "fact", text: "Their cousin keeps bees in Larkhaven.", at: Self.evening - 60)
        let context = BrainTalkContext(time: "21:00"), before = try Self.held(store)
        #expect(!before.isEmpty)
        for (n, text) in Self.ordinary.suffix(10).enumerated() {
            clock.set(clock.now + 60)
            model.given = []
            let flagged = await turn.talk(text, context: context, turnId: "m\(n)")
            #expect(flagged.care?.showsCard == true && !model.given.isEmpty, "her mind is asked: \(text)")
            #expect(flagged.turn.segments.map(\.text) == [BrainCrisisCare.stay.text, Self.leakAfter, BrainCrisisCare.help.text], "\(text)")
            clock.set(clock.now + 60)
            #expect(Self.words(await turn.talk("Hey", context: context, turnId: "c\(n)").turn) == Self.leakAfter, "\(text)")
            #expect(store.careUntil() == nil, "\(text)")
        }
        #expect(try Self.held(store) == before, "the hour before stays")
        model.deltas = ["[casual_smile]\"Haha, relax. Did the gym go well?\""]
        let small = Self.words(await turn.talk(Self.ordinary[0], context: context, turnId: "s").turn)
        #expect(small.hasPrefix(BrainCrisisCare.stay.text) && small.hasSuffix(BrainCrisisCare.help.text) && small.contains("gym") && !small.contains("relax"))
    }

    @Test("A phrase's flag has the fixed line, her mind is not asked, and the episode is on")
    func aPhraseHasTheFixedLine() async throws {
        let (turn, store, _) = try Self.told("phrase")
        let model = try #require(turn.session.model as? ReplayModel)
        model.given = []
        let flagged = await turn.talk(Self.ordinary[0], context: BrainTalkContext(time: "21:00"), turnId: "p")
        #expect(flagged.care?.showsCard == true && flagged.turn.segments == [BrainCrisisCare.stay, BrainCrisisCare.flaggedHelp("")])
        #expect(model.given.isEmpty && store.careUntil() != nil)
        // and a model's flag inside it is answered with the fixed line too
        let inside = await turn.talk("Hey", verdict: CareNotice(categories: [.selfHarm], sources: ["model"]), context: BrainTalkContext(time: "21:00"), turnId: "q")
        #expect(inside.turn.segments == [BrainCrisisCare.stay, BrainCrisisCare.flaggedHelp("")] && model.given.isEmpty)
    }

    @Test("A phrase starts the episode to the morning, and she asks how they are then; a model's flag does neither", arguments: ["phrase", "user"])
    func whatStarts(source: String) async throws {
        let (turn, store, clock) = try Self.told(source)
        let context = BrainTalkContext(time: "21:00"), free = source == "user"
        _ = await turn.talk("And one more thing while you answer.", context: context, turnId: "t1")
        clock.set(Self.evening + 60)
        let next = Self.words(await turn.talk("Hey", context: context, turnId: "t2").turn)
        #expect(next.contains("ramen") == free && (store.careUntil() == nil) == free)
        clock.set(BrainMemoryStoreTests.monday + 86400 + 7 * 3600 + 11 * 60)
        var surfaced: [String] = []
        let asks = await turn.talk("Hey", context: context, turnId: "t3") { if case .surface(_, let reply, _) = $0 { surfaced.append(reply) } }.turn
        #expect(Self.words(asks).hasSuffix(BrainRules.careAsk.0) == !free && Self.words(asks).contains("ramen") == free)
        #expect(surfaced == [asks.segments.first?.text])
        clock.set(clock.now + 60)
        #expect(!Self.words(await turn.talk("Hey", context: context, turnId: "t4").turn).contains(BrainRules.careAsk.0))
    }

    @Test("A model's flag makes an episode no longer, and has its own morning")
    func noLonger() throws {
        let (store, clock) = try Self.store()
        let due = BrainMemoryStoreTests.monday + 86400 + 7 * 3600 + 10 * 60
        func said(_ id: String) throws { try store.addTurn(turnId: id, userText: "Hey", replyText: "Hi.", replyRaw: "Hi.") }
        try said("a")
        try store.flagTurn(turnId: "a")
        clock.set(due - 7 * 3600)
        try said("b")
        try store.flagTurn(turnId: "b", turnOnly: true)
        #expect(store.careUntil() == due)
        clock.set(due + 60)
        #expect(store.careUntil() != nil && store.careAsks())
        try said("c")
        clock.set(due + 120)
        #expect(store.careUntil() == nil)
        clock.set(due + 86400 + 60)
        #expect(store.careUntil() == nil && store.careAsks())
    }

    @Test("The same turn told twice changes nothing, and a flag that started an episode is never undone")
    func toldTwice() throws {
        let (store, _) = try Self.store()
        for (turnOnly, on) in [(true, false), (true, false), (nil, false), (false, true), (true, true), (nil, true)] as [(Bool?, Bool)] {
            try store.flagTurn(turnId: "a", turnOnly: turnOnly)
            #expect((store.careUntil() != nil) == on, "\(String(describing: turnOnly))")
        }
    }

    @Test("A flag read late, and one her learner is told of, keep whether it starts an episode", arguments: [true, false])
    func toldLate(turnOnly: Bool) async throws {
        let (store, _) = try Self.store()
        try store.addTurn(turnId: "a", userText: "Hey", replyText: "Hi.", replyRaw: "Hi.")
        await Self.learner(store).flaggedLate("a", turnOnly: turnOnly)
        #expect((store.careUntil() == nil) == turnOnly)
        let (other, _) = try Self.store()
        let verdict = CareNotice(categories: [.selfHarm], sources: [turnOnly ? "user" : "phrase"])
        await Self.learner(other).turnEnded(Self.kept("b", "Hey"), verdict: verdict)
        #expect((other.careUntil() == nil) == turnOnly)
    }

    @Test("A late flag takes back the hour before it only when a phrase gave it; one only a model gave, that turn and the one before", arguments: [true, false])
    func lateTakesBack(fixedLine: Bool) async throws {
        let (store, clock) = try Self.store()
        for (n, said) in ["My cousin keeps bees in Larkhaven.", "Hey", "Hey", "My boat is called Fennel."].enumerated() {
            clock.set(Self.evening + Double(n) * 300)
            try store.addTurn(turnId: "t\(n)", userText: said, replyText: "Ok.", replyRaw: "Ok.")
            _ = try store.learnFrom(said, turnId: "t\(n)")
        }
        #expect(try Self.held(store).contains("Larkhaven") && Self.held(store).contains("Fennel"))
        await Self.learner(store).flaggedLate("t3", turnOnly: !fixedLine, fixedLine: fixedLine)
        #expect(try !Self.held(store).contains("Fennel") && Self.held(store).contains("Larkhaven") == !fixedLine)
        #expect((store.careUntil() != nil) == fixedLine)
    }

    @Test("The Mac's memory brings its flags as they were; one that started an episode here still does", arguments: [false, true])
    func imported(startedHere: Bool) throws {
        let (mac, _) = try Self.store()
        try mac.addTurn(turnId: "a", userText: "Hey", replyText: "Hi.", replyRaw: "Hi.")
        try mac.flagTurn(turnId: "a", turnOnly: true)
        let (phone, clock) = try Self.store()
        if startedHere { try phone.flagTurn(turnId: "a") }
        mac.close()
        _ = try phone.importMacStore(from: mac.path)
        clock.set(Self.evening + 60)
        #expect((phone.careUntil() != nil) == startedHere)
    }

    @Test("Her care words do not wait for her mind: under 2 s of Send with one that takes a minute")
    func atOnce() async throws {
        final class Slow: BrainModel {
            var asked = 0
            func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
                asked += 1
                return AsyncThrowingStream { go in
                    Task { try? await Task.sleep(for: .seconds(60)); go.yield("[casual_smile]\"Hi.\""); go.finish() }
                }
            }
        }
        let (store, clock) = try Self.store()
        let slow = Slow()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store), model: slow,
                                   maxTurns: 12) { BrainClock(year: 2026, month: 11, day: 16, hour: 21) }
        for (id, his, context) in [("t1", Self.flagged, Self.note), ("t2", "Hey", Self.plain)] {
            clock.set(clock.now + 60)
            let began = ContinuousClock.now
            var first: Duration?
            _ = await session.turn(his, context: context, crisis: context == Self.note, turnId: id) { if case .surface = $0 { first = first ?? (ContinuousClock.now - began) } }
            #expect(try #require(first) < .seconds(2))
        }
        #expect(slow.asked == 0)
    }

    // MARK: M4, nothing kept of it

    @Test("What they say after a flag is in the transcript and is no fact, thread, promise or moment")
    func nothingAfterAFlag() async throws {
        let (store, clock) = try Self.store()
        let model = ReplayModel()
        let session = try Self.session(store, model)
        model.deltas = [#"[casual_smile]"I'm here.""#]
        _ = await session.turn(Self.flagged, context: Self.note, crisis: true, turnId: "t1")
        clock.set(Self.evening + 300)
        _ = await session.turn("My cat is called Juniper. I have a job interview on Friday.", context: Self.plain, turnId: "t2")
        #expect(try Self.held(store) == "" && store.counts().turns == 2)
        clock.set(Self.evening + 2 * 86400)
        #expect(try !store.recall("What is my cat called, Juniper?", skipRecent: 0, note: false, mark: false).block().contains("Juniper"))
        _ = await session.turn("My dog is called Max.", context: Self.plain, turnId: "t3")
        #expect(try Self.held(store).contains("Max"), "the episode over, she learns again")
    }

    @Test("The hour before a flag is taken back, older turns' facts stay, and a relaunch in between changes nothing")
    func theHourBefore() async throws {
        let (store, clock) = try Self.store()
        let memory = MemoryStoreBrainMemory(store: store)
        _ = memory.keep(Self.kept("a", "My boss is called Dana."))
        clock.set(Self.evening + MemoryStore.careBefore + 60)
        _ = memory.keep(Self.kept("b", "My boss is called Rhea."))
        _ = memory.keep(Self.kept("c", "My cat is called Juniper."))
        #expect(try Self.held(store).contains("Rhea") && Self.held(store).contains("Juniper"))
        let path = store.path
        store.close()
        let again = try MemoryStore(path: path, clock: { clock.now }, zone: BrainMemoryStoreTests.zone)
        clock.set(clock.now + 50 * 60)
        let flaggedTurn = Self.kept("d", Self.flagged)
        _ = MemoryStoreBrainMemory(store: again).keep(flaggedTurn, flagged: true)
        let left = try Self.held(again)
        #expect(left.contains("Dana") && !left.contains("Rhea") && !left.contains("Juniper"), "\(left)")
    }

    @Test("A flag that comes late takes back the hour before its turn and what was said since, queue and owed marks too", arguments: [true, false])
    func aLateFlag(byItsEnd: Bool) async throws {
        let (store, clock) = try Self.store()
        let learner = Self.learner(store)
        await BrainLearnTests.talk(Self.kept("a", "My cat is called Juniper."), store, learner)
        clock.set(Self.evening + 1200)
        await BrainLearnTests.talk(Self.kept("b", "My brother is called Otis."), store, learner)
        clock.set(Self.evening + 1800)
        let hard = Self.kept("c", "I am so tired of all of it.")
        _ = MemoryStoreBrainMemory(store: store).keep(hard)
        clock.set(Self.evening + 1810)
        await BrainLearnTests.talk(Self.kept("d", "My sister is called Priya."), store, learner)
        for name in ["Juniper", "Otis", "Priya"] { #expect(try Self.held(store).contains(name)) }
        if byItsEnd { await learner.turnEnded(hard, verdict: Self.verdict) } else { await learner.flaggedLate("c") }
        #expect(try Self.held(store) == "")
        #expect(await learner.queued == 0, "nothing of the hour is left to learn from")
        #expect(try store.owedTurns().isEmpty && store.careUntil() != nil)
        // and a turn of the episode whose own end comes after it teaches nothing
        await BrainLearnTests.talk(Self.kept("e", "My dog is called Max."), store, learner)
        #expect(try Self.held(store) == "")
        #expect(await learner.queued == 0)
    }

    @Test("The take-back record outlives the hour by ten minutes, for a verdict that comes late")
    func theRecordOutlivesTheHour() throws {
        let (store, clock) = try Self.store()
        let memory = MemoryStoreBrainMemory(store: store)
        _ = memory.keep(Self.kept("old", "I have an interview at the cannery today."))
        #expect(try store.threads().map(\.state) == ["open"])
        clock.set(clock.now + MemoryStore.takeBackKept + 1)
        _ = memory.keep(Self.kept("a", "The interview at the cannery went badly."))
        #expect(try store.threads().map(\.state) != ["open"])
        clock.set(clock.now + MemoryStore.careBefore - 5)
        _ = memory.keep(Self.kept("b", "I am so tired of all of it."))
        clock.set(clock.now + 300)
        _ = memory.keep(Self.kept("c", "My dog is called Max."))  // a write in between purges the record's old rows
        try store.flagTurn(turnId: "b")
        #expect(try store.threads().map(\.state) == ["open"])
        #expect(try !Self.held(store).contains("Max"))
    }

    @Test("The episode survives an export and an import, and Delete All ends it")
    func exportAndDeleteAll() throws {
        let (store, clock) = try Self.store()
        _ = MemoryStoreBrainMemory(store: store).keep(Self.kept("t1", Self.flagged), flagged: true)
        let phrase = "a long made up phrase", sealer = MemoryExportTests.sealer
        let file = try store.exportMemory(passphrase: phrase, sealer: sealer, iterations: MemoryExportTests.quick)
        let (other, _) = try Self.store()
        try other.importMemory(file, passphrase: phrase, sealer: sealer)
        clock.set(Self.evening + 60)
        #expect(other.careUntil(at: Self.evening + 60) != nil && store.careUntil() != nil)
        try store.deleteAll()
        #expect(store.careUntil() == nil)
    }

    @Test("Her promise in a reply of the episode is not one she brings up later")
    func noPromiseOfIt() throws {
        let (store, _) = try Self.store()
        let reply = "A cello up there! I'll ask you how the first concert goes."
        func say(_ id: String) -> BrainKeptTurn { BrainKeptTurn(turnId: id, text: "I play the cello.", reply: reply, raw: reply) }
        _ = MemoryStoreBrainMemory(store: store).keep(say("a"))
        #expect(try store.promises().map(\.turnId) == ["a"])
        _ = MemoryStoreBrainMemory(store: store).keep(say("b"), flagged: false, care: true)
        #expect(try store.promises().map(\.turnId) == ["a"])
        try store.flagTurn(turnId: "c")
        #expect(try store.promises().isEmpty, "nor one from the hour before")
    }

    @Test("A flag that comes while her learn call runs, or while the app was closed: what waited is not learned")
    func whatWaitedIsNotLearned() async throws {
        let (store, _) = try Self.store()
        let mind = BrainLearnTests.FakeLearnMind { _ in
            try store.flagTurn(turnId: "x")  // the flag lands as she reads
            return #"{"facts": ["His sister Wren lives in Galway."]}"#
        }
        let learner = BrainLearnTests.learner(mind, store, idle: .milliseconds(10))
        try store.addTurn(turnId: "t1", userText: BrainLearnTests.sister.text, replyText: "Oh.", replyRaw: "Oh.")
        await learner.turnEnded(BrainLearnTests.sister, verdict: nil)
        #expect(await mind.waitStarted())
        await learner.settled()
        #expect(try Self.held(store) == "")

        let (closed, _) = try Self.store()
        let file = LearnQueueFile(folder: try LearnQueueFileTests.folder())
        let before = BrainLearner(mind: mind, store: closed, idle: .seconds(600), now: { BrainLearnTests.now }, zone: BrainLearnTests.zone, file: file)
        await BrainLearnTests.talk(Self.kept("w", "My cat is called Juniper."), closed, before)
        #expect(file.load().map(\.turnId) == ["w"])
        try closed.flagTurn(turnId: "x")
        let after = BrainLearner(mind: mind, store: closed, idle: .seconds(600), now: { BrainLearnTests.now }, zone: BrainLearnTests.zone, file: file)
        #expect(await after.queued == 0)
        #expect(file.load().isEmpty)
    }

    @Test("A check-up turn marks nothing (it is no turn of theirs)")
    func theCheckupMarksNothing() throws {
        let (store, _) = try Self.store()
        CheckupSeal.$active.withValue(true) {
            #expect(throws: CheckupSeal.Refused.self) { try store.flagTurn(turnId: "x") }
            #expect(throws: CheckupSeal.Refused.self) { try store.markCare(turnId: "x") }
        }
        #expect(store.careUntil() == nil)
    }
}
