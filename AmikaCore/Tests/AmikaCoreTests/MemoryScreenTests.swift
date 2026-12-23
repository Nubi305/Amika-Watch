import Foundation
import Testing
@testable import AmikaCore

/// memory-see: Fix, and the screen's groups, search, words and Undo window. Every fact here is made up.
@Suite("What she remembers: Fix and the screen")
struct MemoryScreenTests {
    typealias F = MemoryStoreForgetTests

    /// 20 made-up facts, each said, then fixed: (said, fixed, a word only the old one has, a word only the new one has).
    static let fixes: [(String, String, String, String)] = [
        ("My bike is a green Raleigh.", "My bike is a blue Peugeot.", "raleigh", "peugeot"),
        ("I grew up in Dunmere.", "I grew up in Hollowford.", "dunmere", "hollowford"),
        ("My dog Biscuit is a beagle.", "My dog Biscuit is a whippet.", "beagle", "whippet"),
        ("I teach violin on Tuesdays.", "I teach viola on Thursdays.", "tuesdays", "thursdays"),
        ("My favourite soup is leek.", "My favourite soup is borscht.", "leek", "borscht"),
        ("I drive a rusty Corolla.", "I drive a rusty Fiesta.", "corolla", "fiesta"),
        ("My allotment grows parsnips.", "My allotment grows artichokes.", "parsnips", "artichokes"),
        ("I play chess at the Wexley club.", "I play chess at the Orrin club.", "wexley", "orrin"),
        ("My flat looks over the tram depot.", "My flat looks over the canal basin.", "depot", "basin"),
        ("I collect tin lunchboxes.", "I collect enamel badges.", "lunchboxes", "badges"),
        ("My grandmother knits tea cosies.", "My grandmother knits fishing jumpers.", "cosies", "jumpers"),
        ("I swim at Calder lido.", "I swim at Penhale lido.", "calder", "penhale"),
        ("My kettle is a copper one.", "My kettle is a stoneware one.", "copper", "stoneware"),
        ("I volunteer at the toy library.", "I volunteer at the seed library.", "toy", "seed"),
        ("My plant is a fern called Doris.", "My plant is a cactus called Doris.", "fern", "cactus"),
        ("I sing bass in the Tolley choir.", "I sing tenor in the Tolley choir.", "bass", "tenor"),
        ("My shed holds two kayaks.", "My shed holds two tandems.", "kayaks", "tandems"),
        ("I bake rye on Sundays.", "I bake spelt on Sundays.", "rye", "spelt"),
        ("My bus to work is the 38.", "My bus to work is the 71.", "38", "71"),
        ("I keep bees behind the chapel.", "I keep hens behind the chapel.", "bees", "hens"),
    ]

    @Test("After Fix, recall gives the new words and never the old ones: 20 of 20")
    func fixTwentyOfTwenty() throws {
        var good = 0
        var bad: [String] = []
        for (i, (said, fixed, old, new)) in Self.fixes.enumerated() {
            let clock = F.Clock(F.noon - 5000)
            let store = try F.store(clock)
            try F.filler(store, count: 3, from: F.noon - 9000)
            try F.say(store, "s\(i)", said, at: F.noon - 5000)
            let fact = try #require(try store.facts().first { $0.text.lowercased().contains(old) }, "\(said)")
            clock.set(F.noon)
            #expect(try store.fix(key: fact.key, text: fixed))
            // asked with both the old and the new words in the message
            var recalled: [String] = []
            for q in [fixed, said, "Tell me again: \(old) or \(new)?"] {
                recalled.append(try store.recall(q, skipRecent: 0).block().lowercased())
            }
            let rows = try F.allRows(store).filter { $0.lowercased().contains(old) && !$0.hasPrefix("meta") }
            let ok = recalled.allSatisfy { !Self.word(old, in: $0) } && recalled.contains { $0.contains(new) } && rows.isEmpty
            if ok { good += 1 } else { bad.append("\(i): \(recalled) rows: \(rows)") }
            // F4: under the key the new words give (a quoted fact keeps her quote around them)
            let want = MemoryStore.fixedKey(fact.key, old: fact.text, new: fixed)
            let entry = try #require(try store.entries().first { $0.key == want.key })
            #expect(entry.text == want.text && entry.text.contains(fixed.dropLast()) && entry.source == "person")
            #expect(try store.history().allSatisfy { !$0.text.lowercased().contains(old) })
        }
        #expect(good == 20, "\(bad)")
    }

    static func word(_ w: String, in text: String) -> Bool {
        text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains { $0 == Substring(w) }
    }

    @Test("Fix of a key she does not hold, or to nothing, changes nothing")
    func fixNothing() throws {
        let store = try F.store(F.Clock(F.noon))
        try F.say(store, "a", "My bike is a green Raleigh.", at: F.noon - 60)
        let before = try F.allRows(store)
        #expect(try !store.fix(key: "life:none", text: "Anything at all."))
        let key = try #require(try store.facts().first?.key)
        #expect(try !store.fix(key: key, text: "   "))
        #expect(try F.allRows(store) == before)
    }

    // MARK: the screen

    static func entry(_ key: String, _ kind: String, at: Double, eventOn: String? = nil, person: String? = nil,
                      source: String? = "rules", said: String? = nil, text: String? = nil) -> MemoryEntry {
        MemoryEntry(key: key, kind: kind, text: text ?? "Made-up fact \(key).", at: at, eventOn: eventOn, person: person,
                    source: source, said: said, saidAt: said == nil ? nil : at)
    }

    @Test("Groups in order: Coming up soonest first, the rest newest first; search ignores case and accents")
    func sections() {
        let entries = [
            Self.entry("a", "said", at: 10, said: "I fixed the gate."),
            Self.entry("b", "said", at: 30),
            Self.entry("c", "learned", at: 20, source: "mind"),
            Self.entry("d", "person", at: 5, person: "Zoë", text: "Zoë is his neighbour."),
            Self.entry("e", "said", at: 1, eventOn: "2026-11-20"),
            Self.entry("f", "said", at: 2, eventOn: "2026-11-18"),
            Self.entry("g", "said", at: 3, eventOn: "2026-11-01"),  // past: told her
        ]
        let s = MemoryScreen.sections(entries, today: "2026-11-16")
        #expect(s.map(\.group) == [.comingUp, .toldHer, .people, .workedOut])
        #expect(s[0].entries.map(\.key) == ["f", "e"])
        #expect(s[1].entries.map(\.key) == ["b", "a", "g"])
        #expect(s.flatMap(\.entries).count == entries.count, "every fact is shown once")
        #expect(MemoryScreen.sections(entries, today: "2026-11-16", query: "zoe").flatMap(\.entries).map(\.key) == ["d"])
        #expect(MemoryScreen.sections(entries, today: "2026-11-16", query: "GATE").flatMap(\.entries).map(\.key) == ["a"])
        #expect(MemoryScreen.sections(entries, today: "2026-11-16", query: "nothing like it").isEmpty)
        #expect(MemoryScreen.sections([], today: "2026-11-16").isEmpty)
    }

    @Test("Her words: limits only near a limit; a row's label says only what is known")
    func words() {
        #expect(MemoryScreenText.limitsLine(MemoryLimits(facts: 10, maxFacts: 2000, turns: 10, keepTurns: 5000)) == nil)
        let near = MemoryScreenText.limitsLine(MemoryLimits(facts: 1850, maxFacts: 2000, turns: 10, keepTurns: 5000))
        #expect(near == "She holds 1850 of 2000 things about you. When she's full, the oldest go first.")
        let both = MemoryScreenText.limitsLine(MemoryLimits(facts: 2000, maxFacts: 2000, turns: 4600, keepTurns: 5000)) ?? ""
        #expect(both.contains("2000 of 2000") && both.contains("last 5000 messages"))
        let unknown = Self.entry("x", "said", at: 1, source: nil)
        #expect(MemoryScreenText.accessibilityLabel(unknown, group: .toldHer, date: "Nov 16") == "Made-up fact x.. You told her, Nov 16")
        let mind = Self.entry("y", "learned", at: 1, source: "mind")
        #expect(MemoryScreenText.accessibilityLabel(mind, group: .workedOut, date: "Nov 16").hasSuffix(MemoryScreenText.workedOutLine))
        let said = Self.entry("z", "said", at: 1, said: "I fixed the gate.")
        #expect(MemoryScreenText.accessibilityLabel(said, group: .toldHer, date: "Nov 16").hasSuffix("You said: \u{201C}I fixed the gate.\u{201D}"))
    }

    @Test("The sheets never say more than is true: removed by count, and she may still know it from other things said")
    func neverSaysMoreThanTrue() {
        let shown = [MemoryScreenText.forgetMessage, MemoryScreenText.forgetMessage(mentions: 2), MemoryScreenText.goingFactsTitle,
                     MemoryScreenText.undoNote, MemoryScreenText.forgotten, MemoryScreenText.removed(3),
                     MemoryScreenText.afterForget, MemoryScreenText.fixFooter, MemoryScreenText.afterFix]
        for text in shown {
            for claim in ["won't remember", "no longer", "forgotten", "not kept", "gone for good", "for good"] {
                #expect(!text.lowercased().contains(claim), "\(text) says \(claim)")
            }
        }
        #expect(MemoryScreenText.removed(3) == "Removed 3.")
        #expect(MemoryScreenText.afterForget.contains("may still know it from other things you said"))
        #expect(MemoryScreenText.afterForget
                == "She may still know it from other things you said. Search what she remembers to check.")
        #expect(MemoryScreenText.afterFix.contains(MemoryScreenText.searchPrompt))
        #expect(MemoryScreenText.afterFix.contains("old words may still stand"))
    }

    @Test("Round 4's words: the sheet's progress row, and a plan that changed since says so")
    func roundFourWords() {
        #expect(MemoryScreenText.preparing == "Working out what goes\u{2026}")
        #expect(MemoryScreenText.changedSince.contains("nothing went yet"))
        #expect(MemoryScreenText.fixChangedSince.contains("nothing changed yet"))
    }

    @Test("Round 3's words: what goes is counted, the second heading says the person decides, Forget's limit is said")
    func roundThreeWords() throws {
        #expect(MemoryScreenText.removed(3) == "Removed 3.")
        #expect(MemoryScreenText.removed(0) == "Removed 1.", "the fact itself always goes")
        #expect(MemoryScreenText.going(1) == "1 thing goes.")
        #expect(MemoryScreenText.going(4) == "4 things go.")
        #expect(MemoryScreenText.showMore(5) == "Show 5 more")
        #expect(MemoryScreenText.otherWords
                == "She may still hold this in other words. If it comes back, you can forget it here too.")
        #expect(MemoryScreenText.maybeLabel(nil, ticked: false).hasPrefix(MemoryScreenText.flaggedLine))
        #expect(MemoryScreenText.maybeLabel("A made-up line.", ticked: true) == "A made-up line., ticked: it goes")
        // the count the Undo row says: the fact and the line it was said in
        let store = try F.store(F.Clock(F.noon))
        try F.say(store, "c1", F.cello, at: F.noon - 60)
        let key = try #require(try store.facts().first { $0.text.contains(F.needle) }?.key)
        let plan = try #require(try store.forgetPlan(key: key))
        let gone = try #require(try store.forget(key: key))
        #expect(gone.removed == plan.going(ticked: 0), "the Undo row counts what the sheet said goes")
        #expect(plan.listed(["turn:not-listed"]).isEmpty)
    }

    @Test("Undo: within 10 seconds it gives the rows back; after, they are dropped")
    func undoWindow() throws {
        let store = try F.store(F.Clock(F.noon))
        try F.say(store, "c1", F.cello, at: F.noon - 60)
        let key = try #require(try store.facts().first { $0.text.contains(F.needle) }?.key)
        let gone = try #require(try store.forget(key: key))
        var undo = MemoryUndo()
        undo.hold(gone, now: 100)
        #expect(undo.take(now: 109.9) == gone)
        #expect(undo.held == nil)
        undo.hold(gone, now: 100)
        #expect(undo.take(now: 110.1) == nil)
        undo.hold(gone, now: 100)
        undo.expire(now: 105)
        #expect(undo.held != nil)
        undo.expire(now: 111)
        #expect(undo.held == nil)
        undo.hold(gone, now: 100)
        undo.expire(now: 101, force: true)
        #expect(undo.held == nil)
    }
}

@Suite("What she remembers: the UI tests' seed")
struct MemoryScreenSeedTests {
    @Test("MS-2: the seed's fern, fixed, asks first: the later line that says the old words is offered first, goes when ticked")
    func seedFixAsks() throws {
        let store = try MemoryStoreForgetTests.store(MemoryStoreForgetTests.Clock(MemoryStoreForgetTests.noon))
        try MemoryScreenSeed.seed(store, now: MemoryStoreForgetTests.noon)
        let before = try MemoryStoreForgetTests.allRows(store)
        let plan = try #require(try store.fixPlan(key: "seed:said:3", text: "He keeps a fern called Doris in the kitchen."))
        #expect(try MemoryStoreForgetTests.allRows(store) == before, "the plan changes nothing")
        // blind round 69's ruling: it leads the second heading (the first group, unticked), not the first
        #expect(plan.reachesBeyond && plan.lines.isEmpty && plan.saysGroup.map(\.id).contains("turn:seed-t9"), "\(plan)")
        #expect(MemoryScreenText.fixLines(1) == "This also removes 1 line of your talk that says the old words.")
        #expect(MemoryScreenText.fixFacts(2) == "2 other things she remembers say the old words. They go, and this says it from now on.")
        #expect(try store.fix(key: "seed:said:3", text: plan.text, shown: plan, also: Set(plan.saysGroup.map(\.id))) == .fixed)
        #expect(try store.entries().count == MemoryScreenSeed.count)
        #expect(try !store.entries().contains { $0.text.contains("stairs") })
        #expect(try store.read("SELECT 1 FROM turns WHERE turn_id = 'seed-t9'").isEmpty)
    }

    @Test("The seed holds 12 facts in all four groups, three with their words")
    func seed() throws {
        let store = try MemoryStoreForgetTests.store(MemoryStoreForgetTests.Clock(MemoryStoreForgetTests.noon))
        try MemoryScreenSeed.seed(store, now: MemoryStoreForgetTests.noon)
        let entries = try store.entries()
        #expect(entries.count == MemoryScreenSeed.count)
        let today = MemoryDay.from(timestamp: MemoryStoreForgetTests.noon, zone: store.zone).iso
        let s = MemoryScreen.sections(entries, today: today)
        #expect(s.map(\.group) == [.comingUp, .toldHer, .people, .workedOut])
        #expect(s.map(\.entries.count) == [2, 5, 2, 3])
        #expect(entries.filter { $0.said != nil }.count == 6)  // three said, and three worked out from those turns
        // Forget one: 11, and its turn goes; Undo: 12 again
        let first = try #require(entries.first { $0.key == "seed:said:0" })
        let gone = try #require(try store.forget(key: first.key))
        #expect(try store.entries().count == 11)
        try store.restore(gone)
        #expect(try store.entries().count == 12)
    }
}

@Suite("The \"She learned\" card")
struct MemoryLearnedCardTests {
    typealias F = MemoryStoreForgetTests

    final class Cards: @unchecked Sendable {
        private let lock = NSLock()
        private var list: [MemoryLearnedCard] = []
        func add(_ c: MemoryLearnedCard) { lock.withLock { list.append(c) } }
        var all: [MemoryLearnedCard] { lock.withLock { list } }

        final class Ids: @unchecked Sendable {
            private let lock = NSLock()
            private var list: [String] = []
            func add(_ ids: [String]) { lock.withLock { list += ids } }
            var all: [String] { lock.withLock { list } }
        }
    }

    static let toldTwo = "My sister Wren keeps bees. I love jazz. Isn't that lovely?"

    /// The app's learner (PhoneHerMind): their words are read once the verdict is in, and her mind is never asked.
    static func appLearner(_ store: MemoryStore, _ clock: F.Clock, _ mind: BrainLearnTests.FakeLearnMind) -> BrainLearner {
        BrainLearner(mind: mind, store: store, idle: .zero, now: { Date(timeIntervalSince1970: clock.now) },
                     zone: BrainMemoryStoreTests.zone, learnsHisWords: true, asksTheMind: false)
    }

    /// The app's keep: the words are stored, and read by her learner once the verdict is in.
    static func appKeep(_ id: String, _ said: String, _ store: MemoryStore) {
        _ = MemoryStoreBrainMemory(store: store, learnsAtKeep: false).keep(BrainKeptTurn(turnId: id, text: said, reply: "Mm.", raw: "Mm."))
    }

    /// Her mind, if she were asked: a guess and a "he". None of it may ever be kept.
    static func guessing() -> BrainLearnTests.FakeLearnMind {
        BrainLearnTests.FakeLearnMind { _ in #"{"facts": ["He is interested in bees.", "He is a jazz lover."]}"# }
    }

    @Test("What a turn told her is on the card, written to them, a line a thing; her mind is not asked; Forget on one leaves one")
    func card() async throws {
        let clock = F.Clock(F.noon)
        let store = try F.store(clock)
        Self.appKeep("k1", Self.toldTwo, store)
        let mind = Self.guessing(), learner = Self.appLearner(store, clock, mind), cards = Cards()
        await learner.setOnKept { cards.add($0) }
        await learner.turnEnded(BrainKeptTurn(turnId: "k1", text: Self.toldTwo, reply: "It is.", raw: "It is."), verdict: nil)
        await learner.settled()
        #expect(mind.prompts.isEmpty, "her mind neither writes nor sorts what she knows")
        #expect(await learner.queuedExchanges().isEmpty)
        var card = try #require(cards.all.first)
        #expect(cards.all.count == 1 && card.turnId == "k1")
        let shown = card.entries.map(\.text).joined(separator: " | ")
        #expect(shown.contains("Your sister Wren keeps bees.") && shown.contains("You love jazz."), "\(shown)")
        #expect(!shown.contains("lovely") && !shown.contains("said") && !shown.contains("He ") && !shown.contains("They "), "\(shown)")
        #expect(try !store.facts().contains { $0.kind == "learned" })
        let jazz = try #require(card.entries.first { $0.text.contains("jazz") })
        _ = try store.forget(key: jazz.key)
        card.answered(jazz.key)
        card.now(try store.stillLearned(card.entries))
        #expect(!card.entries.contains { $0.text.contains("jazz") } && !card.entries.isEmpty)
        #expect(try !store.knowledge().contains { $0.text.contains("jazz") }, "a Forget takes the knowledge with the fact")
        #expect(!card.entries.contains { $0.text.contains("bees") }, "one note held both: the card shows that both went")
        #expect(try store.knowledge().map(\.text) == ["Wren is your sister."])
    }

    @Test("A question, an order, a remark about her or small talk: no card, and nothing kept",
          arguments: ["What do you think of jazz?", "Can you set a timer for ten minutes?", "Remind me to water the ferns tomorrow.",
                      "You sound tired today.", "Morning! Not bad, you?", "lol ok", "I have eggs and rice, what can I make?"])
    func noCard(_ said: String) async throws {
        let clock = F.Clock(F.noon)
        let store = try F.store(clock)
        Self.appKeep("q1", said, store)
        let learner = Self.appLearner(store, clock, Self.guessing()), cards = Cards()
        await learner.setOnKept { cards.add($0) }
        await learner.turnEnded(BrainKeptTurn(turnId: "q1", text: said, reply: "Mm.", raw: "Mm."), verdict: nil)
        await learner.settled()
        #expect(cards.all.isEmpty, "\(cards.all.flatMap(\.entries).map(\.text))")
        let facts = try store.facts().map(\.text)
        #expect(facts.isEmpty, "\(facts)")
        #expect(try store.recentTurns(4).map(\.turnId) == ["q1"], "it stays in the talk, as before")
    }

    @Test("MS-4: a crisis verdict on the next turn takes the card's turn back: the card goes, and nothing of the pair is offered")
    func cardTakenBack() async throws {
        for (name, verdict) in try FableRound11Tests.verdicts() {
            let clock = F.Clock(F.noon - 30)
            let store = try F.store(clock)
            Self.appKeep("k1", Self.toldTwo, store)
            let learner = Self.appLearner(store, clock, Self.guessing())
            let cards = Cards()
            let takenBack = Cards.Ids()
            await learner.setOnKept { cards.add($0) }
            await learner.setOnTakenBack { takenBack.add($0) }
            await learner.turnEnded(BrainKeptTurn(turnId: "k1", text: Self.toldTwo, reply: "It is.", raw: "It is."), verdict: nil)
            await learner.settled()
            #expect(cards.all.first?.turnId == "k1", "\(name)")
            #expect(try !store.knowledge().isEmpty, "\(name)")
            // the next turn, flagged: it pairs with k1, which is taken back
            clock.set(F.noon)
            try store.addTurn(turnId: "k2", userText: "Made-up flagged words.", replyText: "I'm here.", replyRaw: "I'm here.", at: F.noon)
            await learner.turnEnded(BrainKeptTurn(turnId: "k2", text: "Made-up flagged words.", reply: "I'm here.", raw: "I'm here."),
                                    verdict: verdict)
            await learner.settled()
            #expect(takenBack.all.contains("k1"), "\(name): the card's holder hears of it: \(takenBack.all)")
            #expect(try store.learnedCard(turnId: "k1") == nil, "\(name): nothing of a flagged pair is offered")
            #expect(try store.learnedCard(turnId: "k2") == nil, "\(name)")
            let known = try store.knowledge().map(\.text)
            #expect(known.isEmpty, "\(name): nor does she know it: \(known)")
        }
    }

    @Test("What her mind drew, kept by an older build, is on her screen with its mark, and never what she knows")
    func drawnIsNotKnowledge() throws {
        let store = try F.store(F.Clock(F.noon))
        try store.addTurn(turnId: "a", userText: "Out again with the canoe.", replyText: "Nice.", replyRaw: "Nice.", at: F.noon - 30)
        _ = try store.learnInferred([.string("He is restoring an old canoe.")], at: F.noon - 30, said: "Out again with the canoe.", turnId: "a")
        #expect(try store.facts().map(\.text).contains { $0.contains("restoring") })
        #expect(try !store.knowledge().contains { $0.text.contains("restoring") })
        #expect(try store.learnedCard(turnId: "a").map { $0.entries.contains { $0.text.contains("restoring") } } != true)
    }

    @Test("MS-4: a fact kept by a flagged turn is never on a card, even while it is still held")
    func flaggedNeverOffered() throws {
        let clock = F.Clock(F.noon - 100)
        let store = try F.store(clock)
        try F.say(store, "a", F.cello, at: F.noon - 100)
        #expect(try !store.keptBy(turnId: "a").isEmpty)
        try store.markFlagged(turnId: "a")
        #expect(try store.keptBy(turnId: "a").isEmpty)
    }

    @Test("A fact only said again is not on the card; the person's own words are not marked")
    func saidAgain() throws {
        let clock = F.Clock(F.noon - 100)
        let store = try F.store(clock)
        try F.say(store, "a", F.cello, at: F.noon - 100)
        let first = try store.keptBy(turnId: "a")
        #expect(!first.isEmpty && first.allSatisfy { MemoryLearnedCard.mark($0) == nil })
        clock.set(F.noon)
        try F.say(store, "b", F.cello, at: F.noon)
        #expect(try store.keptBy(turnId: "b").isEmpty)
    }
}
