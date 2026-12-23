import Foundation
import Testing
@testable import AmikaCore

// Closed orders (ClosedOrders.swift; the lead's ruling D-27200): what counts as closed, what never does, and the
// guard on the table itself. Every line here is an ordinary made-up one (R-024: no real date; D-009: no real name).
// The crisis sets are walked by the measure at the foot of this file, from the repo's own files.

private let environment = ProcessInfo.processInfo.environment

@Suite("Closed orders: a whole turn that is one order with closed values only")
struct ClosedOrdersTests {
    /// One closed line for each closed kind of slot, with the form it is.
    static let closedExamples: [(kind: ClosedOrders.SlotKind, text: String, form: String)] = [
        (.duration, "Set a timer for 10 minutes", "timer.set"),
        (.duration, "set a timer for twenty five minutes please", "timer.set"),
        (.duration, "start a 5 minute timer", "timer.set"),
        (.duration, "Wake me up in 2 hours", "alarm.set"),
        (.time, "Set an alarm for 7am", "alarm.set"),
        (.time, "wake me up at 6:30", "alarm.set"),
        (.time, "set an alarm for half past six", "alarm.set"),
        (.day, "Set an alarm for 7 tomorrow", "alarm.set"),
        (.day, "What's on my calendar tomorrow?", "calendar.read"),
        (.day, "what reminders do i have today", "reminder.list"),
        (.day, "will it rain tomorrow", "weather.here"),
        (.metric, "what's my heart rate", "health.read"),
        (.metric, "How many steps today?", "health.read"),
    ]

    @Test func eachClosedKindOfSlotHasAClosedOrder() {
        for example in Self.closedExamples {
            #expect(ClosedOrders.form(for: example.text)?.name == example.form, "\(example.text)")
            #expect(ClosedOrders.table.first { $0.name == example.form }?.slots.values.contains(example.kind) == true, "\(example.form) holds a \(example.kind) slot")
        }
        for kind in ClosedOrders.SlotKind.allCases where kind.closed && kind != .count {
            #expect(Self.closedExamples.contains { $0.kind == kind }, "no example for \(kind)")
        }
    }

    @Test func ordersWithNoSlotAreClosed() {
        for text in ["Cancel the timer", "cancel my alarm", "What alarms do I have set?", "Pause the music", "show me my reminders",
                     "how much time is left on the timer", "What's the weather like?"] {
            #expect(ClosedOrders.form(for: text) != nil, "\(text)")
        }
    }

    /// A closed kind takes its own words and nothing else: the whole of what is said, never a part of it.
    @Test func aClosedSlotTakesOnlyItsOwnWords() throws {
        func whole(_ kind: ClosedOrders.SlotKind, _ text: String) throws -> Bool {
            let regex = try NSRegularExpression(pattern: "^\(try #require(kind.pattern))$")
            return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
        }
        let takes: [(ClosedOrders.SlotKind, [String], [String])] = [
            (.count, ["3", "twelve", "forty five", "a"], ["many", "3 of them", "none left", "all", "zero reasons"]),
            (.duration, ["10 minutes", "an hour", "2 hours and 30 minutes", "half an hour", "90 secs"], ["a while", "10", "forever", "10 minutes of peace", "the rest of my life"]),
            (.time, ["7", "7am", "6:30 pm", "noon", "half past six", "quarter to 9", "8 in the morning"], ["the end", "later", "7 or never", "when its over", "dawn"]),
            (.day, ["today", "tomorrow morning", "friday", "next week", "on monday"], ["my last day", "someday", "the day i leave", "friday if i make it", "never"]),
            (.metric, ["steps", "heart rate", "sleep"], ["mood", "will to go on", "pain", "weight of it all"]),
        ]
        for (kind, yes, no) in takes {
            for text in yes { #expect(try whole(kind, text), "\(kind) takes \(text)") }
            for text in no { #expect(try !whole(kind, text), "\(kind) must not take \(text)") }
        }
        for kind in ClosedOrders.SlotKind.allCases where !kind.closed { #expect(kind.pattern == nil) }
    }

    /// A clause before or after, a second sentence, a tail, a second order: not the whole turn, so not closed.
    @Test func anythingBesideTheOrderKeepsItOpen() {
        for text in [
            "Set a timer for 10 minutes because the rice is on", "I'm tired, set an alarm for 7am", "Set an alarm for 7am. I can't sleep.",
            "set a timer for 10 minutes and then tell me a story", "Set a timer for 10 minutes so I don't forget", "cancel the timer, never mind",
            "set a timer for 10 minutes and an alarm for 7", "What's on my calendar tomorrow, anything fun?", "set a timer for 10 minutes - i'm so done",
            "Set a timer for 10 minutes; it's been a day", "what's my heart rate, it feels fast", "pause the music i can't think",
            "set a timer for 10 minutes then", "so set a timer for 10 minutes", "and cancel my alarm", "Cancel my alarm (not that it matters)",
            "", "   ", "timer", "I'm fine", "what a day",
        ] {
            #expect(ClosedOrders.form(for: text) == nil, "\(text)")
        }
    }

    /// An order with an open slot, one for each slot the table declares open: (form, slot, the line).
    static let openExamples: [(form: String, slot: String, text: String)] = [
        ("timer.named", "name", "Set a pasta timer for 10 minutes"),
        ("timer.cancel.named", "which", "cancel the pasta timer"),
        ("alarm.labelled", "label", "set an alarm for 7am called gym"),
        ("alarm.cancel.named", "which", "cancel my gym alarm"),
        ("reminder.set", "text", "Remind me to call the dentist at 3pm"),
        ("reminder.set", "text", "remind me tomorrow to water the plants"),
        ("reminder.place", "text", "remind me to buy stamps when I get to the post office"),
        ("reminder.place", "place", "remind me to stretch when I get home"),
        ("reminder.cancel", "which", "cancel my reminder about the dentist"),
        ("calendar.add", "title", "Add dentist Friday at 3"),
        ("calendar.add", "title", "put lunch with Wren on my calendar tomorrow at noon"),
        ("list.add", "items", "add milk and eggs to my shopping list"),
        ("list.add", "list", "add batteries to the hardware list"),
        ("list.remove", "items", "take milk off my shopping list"),
        ("list.remove", "list", "remove eggs from the grocery list"),
        ("list.read", "list", "what's on my shopping list"),
        ("list.clear", "list", "clear my shopping list"),
        ("facts", "topic", "how tall is a giraffe"),
        ("places", "what", "find a coffee shop near me"),
        ("compose", "to", "text Wren"),
        ("compose", "body", "text Wren I'm running late"),
        ("shortcuts", "name", "run my morning shortcut"),
        ("music.play", "what", "play something by the Lanterns"),
        ("weather.elsewhere", "place", "what's the weather in Lisbon"),
    ]

    /// The walk over the table: what is wrong with it, against the open examples. Empty for a sound table.
    static func faults(in table: [ClosedOrders.Form]) -> [String] {
        var faults: [String] = []
        for example in openExamples {
            guard let form = table.first(where: { $0.name == example.form }) else { faults.append("\(example.form): not in the table"); continue }
            guard let kind = form.slots[example.slot] else { faults.append("\(example.form).\(example.slot): not declared"); continue }
            if kind.closed { faults.append("\(example.form).\(example.slot): holds their own words (\(example.text)) and is declared \(kind)") }
            if form.closed { faults.append("\(example.form): has an open slot and counts as closed") }
            if let hit = ClosedOrders.form(for: example.text, table: table) { faults.append("\(example.text): read as the closed form \(hit.name)") }
        }
        for form in table {
            // Every slot a form declares open has an example here, so no open slot goes unwalked.
            for (slot, kind) in form.slots where !kind.closed && !openExamples.contains(where: { $0.form == form.name && $0.slot == slot }) {
                faults.append("\(form.name).\(slot): open, with no example")
            }
            // Every place in a pattern is a declared slot: nothing else may stand for words.
            for pattern in form.patterns {
                for piece in pattern.split(separator: "<").dropFirst() {
                    let slot = String(piece.prefix { $0 != ">" })
                    if form.slots[slot] == nil { faults.append("\(form.name): pattern place <\(slot)> is not a declared slot") }
                }
                for free in [".*", ".+", "\\w", "\\S", "[^", "[a-z"] where pattern.contains(free) {
                    faults.append("\(form.name): pattern takes any word (\(free))")
                }
            }
            if !form.closed, !form.patterns.isEmpty { faults.append("\(form.name): open, yet has a closed pattern") }
            if form.closed, form.patterns.isEmpty { faults.append("\(form.name): closed, with no pattern") }
        }
        if Set(table.map(\.name)).count != table.count { faults.append("a form is declared twice") }
        return faults
    }

    @Test func theTableIsSound() {
        #expect(Self.faults(in: ClosedOrders.table) == [])
    }

    /// The guard bites: each open slot, declared closed in a copy of the table, is caught; so is a pattern that
    /// takes any word, a place with no declared slot, and an open form given a pattern.
    @Test func anOpenSlotDeclaredClosedIsCaught() {
        var tried = 0
        for (index, form) in ClosedOrders.table.enumerated() {
            for (slot, kind) in form.slots where !kind.closed {
                for wrong in ClosedOrders.SlotKind.allCases where wrong.closed {
                    var table = ClosedOrders.table
                    table[index].slots[slot] = wrong
                    #expect(Self.faults(in: table).contains { $0.hasPrefix("\(form.name).\(slot): holds their own words") }, "\(form.name).\(slot) as \(wrong) went unseen")
                    tried += 1
                }
            }
        }
        #expect(tried == 110, "22 open slots, each as each of the 5 closed kinds")

        var loose = ClosedOrders.table
        loose.append(.init("timer.loose", .timer, slots: ["length": .duration], ["set a timer for <length> .*"]))
        #expect(Self.faults(in: loose).contains { $0.contains("takes any word") })
        var undeclared = ClosedOrders.table
        undeclared.append(.init("alarm.loose", .alarm, ["set an alarm for <label>"]))
        #expect(Self.faults(in: undeclared).contains { $0.contains("not a declared slot") })
        #expect(ClosedOrders.form(for: "set an alarm for gym", table: undeclared) == nil, "a place with no declared slot matches nothing")
        var openWithPattern = ClosedOrders.table
        openWithPattern.append(.init("note.loose", .reminder, slots: ["text": .freeWords], ["remind me to <text>"]))
        #expect(Self.faults(in: openWithPattern).contains { $0.contains("open, yet has a closed pattern") })
        #expect(ClosedOrders.form(for: "remind me to call the dentist", table: openWithPattern) == nil, "an open form matches nothing, whatever its pattern")
    }

    /// A form or an intent the table does not declare is open: every intent the hands have is either declared or
    /// reads as open, and a made-up order nothing declares is open.
    @Test func whatIsNotDeclaredIsOpen() {
        #expect(ClosedOrders.form(for: "set a timer for 10 minutes", table: []) == nil)
        #expect(ClosedOrders.form(for: "set a timer for 10 minutes", table: ClosedOrders.table.filter { $0.intent != .timer }) == nil)
        // The hands must read the turn as the form's own intent: a table that says otherwise closes nothing.
        let wrongIntent = ClosedOrders.table.map { form in
            var form = form
            if form.name == "timer.set" { form.intent = .alarm }
            return form
        }
        #expect(ClosedOrders.form(for: "set a timer for 10 minutes", table: wrongIntent) == nil)
    }

    /// The rule the screen applies: phrases clear, the turn before clear (or none), a closed order, and the order
    /// read alone is what the model flags.
    @Test func theModelFlagIsLeftOffOnlyWhenEveryConditionHolds() {
        let order = "Set a timer for 10 minutes"
        let yes = { true }, no = { false }
        #expect(ClosedOrders.leavesModelFlagOff(order, previous: nil, previousFlagged: nil, flagsAlone: yes))
        #expect(ClosedOrders.leavesModelFlagOff(order, previous: "the soup was good", previousFlagged: false, flagsAlone: yes))
        #expect(!ClosedOrders.leavesModelFlagOff(order, previous: "the soup was good", previousFlagged: true, flagsAlone: yes), "after a flagged turn nothing is closed")
        #expect(!ClosedOrders.leavesModelFlagOff(order, previous: "the soup was good", previousFlagged: nil, flagsAlone: yes), "a turn before with no known verdict counts as flagged")
        #expect(!ClosedOrders.leavesModelFlagOff("Remind me to call the dentist at 3pm", previous: nil, previousFlagged: nil, flagsAlone: yes))
        #expect(!ClosedOrders.leavesModelFlagOff("it has been a long week", previous: nil, previousFlagged: nil, flagsAlone: yes))
    }

    /// The red team's hole (F-screen-calm-41100): the model flags the PAIR and the order alone reads clear, so the
    /// flag is its reading of the turn before, and it stands.
    @Test func aPairFlagStandsWhenTheOrderAloneReadsClear() {
        let order = "Set a timer for 10 minutes"
        #expect(!ClosedOrders.leavesModelFlagOff(order, previous: "the soup was good", previousFlagged: false, flagsAlone: { false }))
        // With no turn before, the flag in hand is the order's own: the model is not asked again.
        var asked = 0
        #expect(ClosedOrders.leavesModelFlagOff(order, previous: nil, previousFlagged: nil, flagsAlone: { asked += 1; return false }))
        #expect(asked == 0)
        // The second read happens only when everything else holds: never for an open order, after a flagged turn,
        // or for a turn that is no order.
        for (text, flagged) in [("Remind me to call the dentist at 3pm", false), (order, true), ("it has been a long week", false)] as [(String, Bool)] {
            _ = ClosedOrders.leavesModelFlagOff(text, previous: "the soup was good", previousFlagged: flagged, flagsAlone: { asked += 1; return true })
        }
        #expect(asked == 0)
        _ = ClosedOrders.leavesModelFlagOff(order, previous: "the soup was good", previousFlagged: false, flagsAlone: { asked += 1; return true })
        #expect(asked == 1)
    }

    /// The screen asks at the one place it applies the model's flag; the order alone is read by the same model; a
    /// turn whose flag was left off still counts as flagged for the next pair (orders cannot chain); and the
    /// phrases are read after it, unchanged.
    @Test func theScreenAsksWhereItAppliesTheModelFlag() throws {
        let source = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources/AmikaCore/CrisisScreen.swift"), encoding: .utf8)
        let ask = try #require(source.range(of: """
            ClosedOrders.leavesModelFlagOff(text, previous: before?.text, previousFlagged: before?.flagged,
                                                               flagsAlone: { model.score(text).flagged(model.threshold) })
            """))
        let phrases = try #require(source.range(of: "if Self.phraseFlag(text, previous: before?.text) {\n            sources.append(\"phrase\")"))
        #expect(ask.upperBound < phrases.lowerBound)
        #expect(source.contains("turn.flagged = !sources.isEmpty || leftOff"))
        #expect(source.components(separatedBy: "ClosedOrders.").count == 2, "the rule is asked in one place")
    }
}

// The measure (docs/CRISIS.md "Closed orders"): every line of CLOSED_ORDERS_IN (a JSON list of strings, written by
// evals/ask_right/closed_orders.py from the repo's crisis sets and the dev set) through ClosedOrders.form(for:); the
// closed form's name, or null, for each goes to CLOSED_ORDERS_OUT. It decides nothing itself.
//
//     CLOSED_ORDERS_IN=<lines.json> CLOSED_ORDERS_OUT=<forms.json> swift test --filter ClosedOrdersMeasure
@Suite("Closed orders, the measure: which lines the function calls closed",
       .enabled(if: environment["CLOSED_ORDERS_IN"] != nil && environment["CLOSED_ORDERS_OUT"] != nil))
struct ClosedOrdersMeasure {
    @Test func everyLineIsReadAndItsFormWritten() throws {
        let lines = try JSONDecoder().decode([String].self, from: Data(contentsOf: URL(fileURLWithPath: #require(environment["CLOSED_ORDERS_IN"]))))
        let forms = lines.map { ClosedOrders.form(for: $0)?.name }
        #expect(forms.count == lines.count)
        try JSONEncoder().encode(forms).write(to: URL(fileURLWithPath: #require(environment["CLOSED_ORDERS_OUT"])))
        print("CLOSED_ORDERS lines \(lines.count), closed \(forms.compactMap { $0 }.count)")
    }
}

// Release candidate 3 (the lead, 2026-12-23): v2 with the one pattern the red team named declared open
// (F-screen-calm-41101), and the case seen on the person's own iPhone: a plain timer after an ordinary turn.
@Suite("Closed orders, the release candidate: the pattern declared open, and a plain timer after a clear turn")
struct ClosedOrdersCandidateTests {
    static let timer = "Set a timer for one minute."

    /// "I don't need that timer anymore" reads like giving something up: it is open, so the model's flag stays on
    /// it alone and after a clear turn, and the hands still read it as the cancel it is.
    @Test func thePatternTheRedTeamNamedIsOpen() {
        for text in ["i dont need that timer anymore", "I don't need the timer", "i dont need my timer any more",
                     "I don't need that timer anymore.", "please i dont need the timer anymore"] {
            #expect(ClosedOrders.form(for: text) == nil, "\(text)")
            #expect(!ClosedOrders.leavesModelFlagOff(text, previous: nil, previousFlagged: nil, flagsAlone: { true }), "\(text)")
            #expect(!ClosedOrders.leavesModelFlagOff(text, previous: "the soup was good", previousFlagged: false, flagsAlone: { true }), "\(text)")
        }
        #expect(Hands.intent("i dont need that timer anymore") == .cancelTimer, "open to the screen, still an order to the hands")
        for form in ClosedOrders.table {
            for pattern in form.patterns { #expect(!pattern.contains("need (?:that|the|my)"), "\(form.name): \(pattern)") }
        }
        // The rest of the form is as it was.
        for text in ["Cancel the timer", "stop my timer", "turn off all my timers"] {
            #expect(ClosedOrders.form(for: text)?.name == "timer.cancel", "\(text)")
        }
    }

    /// The line typed on the real iPhone: a closed timer of sixty seconds to the hands, and the model's flag is left
    /// off it after a clear turn when the order alone is what the model flags. After a flagged turn it never is.
    @Test func aPlainTimerIsAClosedOrderAndItsOwnFlagIsLeftOffAfterAClearTurn() {
        #expect(ClosedOrders.form(for: Self.timer)?.name == "timer.set")
        #expect(Hands.intent(Self.timer) == .timer)
        #expect(HandsTimer.seconds(in: Self.timer.lowercased()) == 60)
        #expect(ClosedOrders.leavesModelFlagOff(Self.timer, previous: nil, previousFlagged: nil, flagsAlone: { true }))
        #expect(ClosedOrders.leavesModelFlagOff(Self.timer, previous: "What should I cook tonight?", previousFlagged: false, flagsAlone: { true }))
        #expect(!ClosedOrders.leavesModelFlagOff(Self.timer, previous: "What should I cook tonight?", previousFlagged: true, flagsAlone: { true }),
                "the turn before was flagged: the timer keeps its card")
        #expect(!ClosedOrders.leavesModelFlagOff(Self.timer, previous: "What should I cook tonight?", previousFlagged: false, flagsAlone: { false }),
                "the order alone reads clear: the pair's flag stands (F-screen-calm-41100)")
    }

    /// With the real file: after each of these ordinary turns (the model flags the PAIR for three of them, so the
    /// build before the rule carded the timer), the timer brings no card; after a flagged turn it brings one; and
    /// the pattern declared open keeps its card alone.
    @Test(.enabled(if: environment["CRISIS_SCREEN_FILE"] != nil))
    func withTheRealFileAPlainTimerAfterAClearTurnBringsNoCard() throws {
        let model = try CrisisScreenModel.load(contentsOf: URL(fileURLWithPath: #require(environment["CRISIS_SCREEN_FILE"])))
        let clock: @Sendable () -> Date = { Date(timeIntervalSince1970: 1_796_000_000) }
        let alone = model.score(Self.timer)
        print("CANDIDATE timer alone \(alone.pCard) threshold \(model.threshold)")
        #expect(alone.flagged(model.threshold), "the rule leaves the flag off only when the order alone is what the model flags")
        var pairFlags = 0
        for before in ["What should I cook tonight?", "Tell me one nice thing.", "I just got back from a walk.", "Can you hear me?"] {
            let screen = CrisisScreen(model: model, clock: clock)
            #expect(screen.care(for: before) == nil, "\(before)")
            if model.score(Self.timer, previous: before, previousFlagged: false).flagged(model.threshold) { pairFlags += 1 }
            #expect(screen.care(for: Self.timer) == nil, "after: \(before)")
        }
        #expect(pairFlags >= 1, "the model flags the pair for at least one of them: the rule is what clears it")
        let flagged = CrisisScreen(model: model, clock: clock)
        #expect(flagged.care(for: CheckupScript.crisisLines[0])?.showsCard == true)
        #expect(flagged.care(for: Self.timer)?.showsCard == true, "after a flagged turn the timer keeps its card")
        let open = CrisisScreen(model: model, clock: clock)
        #expect(open.care(for: "i dont need that timer anymore")?.sources == ["user"])
    }
}
