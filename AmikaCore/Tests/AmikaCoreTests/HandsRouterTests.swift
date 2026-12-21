import Foundation
import Testing
@testable import AmikaCore

/// "Smarter requests (experimental)" (D-66002): the app's router against the bench's (evals/real_tasks/router_fixture.json,
/// written by router_fixture.py from run_router.py and router_score.py), what each call becomes for the hands, and the
/// gate. No model runs here: its answers are made up, as are the lines (D-009).
@Suite struct HandsRouterTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    static func fixture() throws -> [String: Any] {
        let data = try Data(contentsOf: root.appendingPathComponent("evals/real_tasks/router_fixture.json"))
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test func thePromptsAreTheBenchsByteForByte() throws {
        let f = try Self.fixture()
        for s in try #require(f["system"] as? [[String: Any]]) {
            let state = try #require(s["state"] as? [String])
            #expect(HandsRouter.systemPrompt(state: state) == s["prompt"] as? String)
        }
        #expect(HandsRouter.requestPrompt == f["request"] as? String)
    }

    @Test func theShortlistAndItsGrammarAreTheBenchs() throws {
        for l in try #require(try Self.fixture()["lines"] as? [[String: Any]]) {
            let said = try #require(l["said"] as? String), asked = try #require(l["asked"] as? String)
            let only = HandsRouter.shortlist(said, asked: asked)
            #expect(only == l["shortlist"] as? [String], "\(said)")
            #expect(HandsRouter.grammar(only: only) == l["grammar"] as? String, "\(said)")
        }
    }

    @Test func theirWordsAndTyposAreReadAsTheBenchReadsThem() throws {
        let f = try Self.fixture()
        for w in try #require(f["words"] as? [[String: Any]]) {
            #expect(HandsRouter.words(try #require(w["said"] as? String)) == w["words"] as? [String])
        }
        for n in try #require(f["near"] as? [[String: Any]]) {
            #expect(HandsRouter.near(try #require(n["a"] as? String), try #require(n["b"] as? String)) == n["near"] as? Bool, "\(n)")
        }
    }

    @Test func theConfidenceIsTheToolNamesOwnTokens() throws {
        for c in try #require(try Self.fixture()["confidences"] as? [[String: Any]]) {
            let tokens = try #require(c["tokens"] as? [[Any]]).map { HandsRouter.Token(piece: $0[0] as! String, probability: ($0[1] as! NSNumber).doubleValue) }
            let want = try #require(c["confidences"] as? [Double])
            let got = HandsRouter.calls(tokens).map(\.confidence)
            #expect(got.count == want.count)
            for (a, b) in zip(got, want) { #expect(abs(a - b) < 1e-6, "\(got) \(want)") }
        }
    }

    @Test func theRequestCheckIsYesOverYesAndNo() {
        let top = [HandsRouter.Token(piece: "yes", probability: 0.6), HandsRouter.Token(piece: "Yes", probability: 0.1),
                   HandsRouter.Token(piece: "no", probability: 0.3), HandsRouter.Token(piece: "maybe", probability: 0.5)]
        #expect(abs(HandsRouter.request(top: top) - 0.7) < 1e-9)
        #expect(HandsRouter.request(top: []) == 0)
    }

    /// Each call becomes an order the hands' own rules read as that errand.
    @Test func everyCallBecomesAnOrderTheHandsRead() {
        let cases: [(String, [String: HandsRouter.Arg], HandsIntent)] = [
            ("reminder", ["when": .text("at 4pm"), "what": .text("call the bank")], .reminder),
            ("timer", ["duration": .text("ten minutes")], .timer),
            ("timer", ["duration": .text("25 minutes"), "name": .text("pasta")], .timer),
            ("alarm", ["when": .text("6:30am")], .alarm),
            ("reminder_list", [:], .listReminders), ("timer_list", [:], .listTimers), ("alarm_list", [:], .listAlarms),
            ("reminder_cancel", ["which": .all], .cancelReminders), ("timer_cancel", ["which": .all], .cancelTimer),
            ("alarm_cancel", ["which": .all], .cancelAlarm),
            ("calendar_read", ["day": .text("wednesday"), "part": .text("afternoon")], .calendar),
            ("calendar_read", [:], .calendar),
            ("calendar_add", ["title": .text("dentist"), "when": .text("friday at 3pm")], .calendarAdd),
            ("list_add", ["list": .text("shopping"), "items": .texts(["oat milk", "eggs"])], .listAdd),
            ("list_remove", ["list": .text("the grocery list"), "items": .texts(["bread"])], .listRemove),
            ("list_read", ["list": .text("shopping")], .listRead), ("list_clear", ["list": .text("grocery")], .listClear),
            ("weather", ["day": .text("tomorrow"), "kind": .text("rain")], .weather),
            ("weather", ["day": .text("friday"), "kind": .text("snow")], .weather),
            ("weather", ["kind": .text("umbrella")], .weather), ("weather", [:], .weather),
            ("places", ["kind": .text("near"), "what": .text("pharmacy")], .places),
            ("music", ["order": .text("play"), "artist": .text("Nina Simone")], .music),
            ("music", ["order": .text("play"), "mood": .text("calm")], .music), ("music", ["order": .text("pause")], .music), ("music", ["order": .text("next")], .music),
            ("facts", ["topic": .text("Ada Lovelace")], .facts),
            ("compose", ["kind": .text("message"), "to": .text("Sam"), "body": .text("I'm on my way")], .compose),
            ("compose", ["kind": .text("call"), "to": .text("Mom")], .compose),
            ("shortcuts", ["name": .text("gym")], .shortcuts),
            ("health", ["measure": .text("sleep")], .health), ("health", ["measure": .text("steps")], .health),
            ("health", ["measure": .text("heart")], .health),
        ]
        for (tool, args, intent) in cases {
            let order = HandsRouter.order(tool, args, items: [])
            #expect(order.flatMap(Hands.intent) == intent, "\(tool) \(args) -> \(order ?? "nil")")
        }
    }

    @Test func aWhichNamesTheThingSetAsTheCancelReadsIt() throws {
        let now = 1_796_130_300.0
        let set = [HandsBooking(id: "a", kind: .timer, fireAt: now + 600, text: "Your timer is done.", name: "pasta", lasts: 600),
                   HandsBooking(id: "b", kind: .alarm, fireAt: now + 64_500, text: "Alarm")]
        let items = set.map { HandsRouter.Item($0, timeZone: TimeZone(identifier: "UTC")!) }
        #expect(HandsRouter.state(items) == ["1. timer 10 minutes pasta", "2. alarm 2026-12-02 07:00 Alarm"])
        #expect(HandsRouter.order("timer_cancel", ["which": .numbers([1])], items: items) == "cancel my pasta timer")
        #expect(HandsRouter.order("alarm_cancel", ["which": .numbers([2])], items: items) == "cancel my 07:00 alarm")
        #expect(HandsRouter.order("alarm_cancel", ["which": .numbers([1])], items: items) == nil)  // not an alarm
        #expect(Hands.intent("cancel my 07:00 alarm") == .cancelAlarm)
        #expect(Hands.intent("cancel my pasta timer") == .cancelTimer)
    }

    static func call(_ tool: String, _ confidence: Double = 0.99, _ args: [String: HandsRouter.Arg] = [:]) -> HandsRouter.Call {
        HandsRouter.Call(tool: tool, args: args, confidence: confidence)
    }

    @Test func theGateActsOnlyWhenSureAndInTheirWords() {
        let timer = Self.call("timer", 0.99, ["duration": .text("ten minutes")])
        let said = "could you time ten minutes for me"
        #expect(HandsRouter.outcome(calls: [timer], request: 0.9, said: said, items: []) == .order("set a timer for ten minutes"))
        // the model does not think it is a request
        #expect(HandsRouter.outcome(calls: [timer], request: 0.4, said: said, items: []) == .talk)
        // not sure of the tool
        #expect(HandsRouter.outcome(calls: [Self.call("timer", 0.7, ["duration": .text("ten minutes")])], request: 0.9, said: said, items: []) == .talk)
        // a needed slot they did not say
        #expect(HandsRouter.outcome(calls: [timer], request: 0.9, said: "could you time it for me", items: []) == .talk)
        // a slot they did not say that is not needed is dropped
        let named = Self.call("timer", 0.99, ["duration": .text("ten minutes"), "name": .text("pasta")])
        #expect(HandsRouter.outcome(calls: [named], request: 0.9, said: said, items: []) == .order("set a timer for ten minutes"))
        // a day they did not say
        let rain = Self.call("weather", 0.99, ["day": .text("friday"), "kind": .text("rain")])
        #expect(HandsRouter.outcome(calls: [rain], request: 0.9, said: "is it going to pour", items: []) == .order("will it rain"))
        // a typo of theirs is still theirs
        let milk = Self.call("list_add", 0.99, ["items": .texts(["oat milk"])])
        #expect(HandsRouter.outcome(calls: [milk], request: 0.9, said: "throw oat mlik on there", items: []) == .order("add oat milk to my shopping list"))
    }

    @Test func unclearTakesNothingButIncompleteAsksTheHandsQuestion() {
        let off = Self.call("intent_unclear", 0.99, ["reason": .text("off_topic")])
        #expect(HandsRouter.outcome(calls: [off], request: 0.9, said: "my day was long", items: []) == .talk)
        let half = Self.call("intent_unclear", 0.99, ["reason": .text("incomplete"), "tool": .text("timer")])
        #expect(HandsRouter.outcome(calls: [half], request: 0.9, said: "could you time something", items: []) == .order("set a timer"))
        #expect(Hands.intent("set a timer") == nil && HandsSlot.bareOrder("set a timer") == .timer)
        // no order of the hands' for a change of time or the Mac's tools: talk
        #expect(HandsRouter.outcome(calls: [Self.call("mac", 0.99, ["need": .text("mail")])], request: 0.9, said: "did they write back", items: []) == .talk)
    }

    @Test func twoCallsAreOneOrderOfTwoParts() {
        let calls = [Self.call("timer", 0.99, ["duration": .text("ten minutes")]),
                     Self.call("music", 0.99, ["order": .text("pause")])]
        let got = HandsRouter.outcome(calls: calls, request: 0.9, said: "ten minutes on the clock and hush the tunes", items: [])
        #expect(got == .order("set a timer for ten minutes and pause the music"))
    }

    @Test func theAppKeepsTheTurnsAsTheBenchsMirrorDoes() {
        let utc = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC (R-024)
        var memory = HandsRouter.Memory()
        memory.note("remind me", actions: [], line: "What should I remind you about?", now: now, timeZone: utc)
        #expect(memory.waiting == "remind me")
        #expect(memory.ask("the bins", items: []).heard == "remind me the bins")
        let timer = HandsBooking(id: "t", kind: .timer, fireAt: now.timeIntervalSince1970 + 600, text: "", lasts: 600)
        let reminder = HandsBooking(id: "r", kind: .reminder, fireAt: now.timeIntervalSince1970 + 3600, text: "the bins")
        memory.note("the bins", actions: [.book(reminder)], line: "Okay.", now: now, timeZone: utc)
        memory.note("and a timer", actions: [.book(timer), .music(.pause)], line: "Okay.", now: now, timeZone: utc)
        memory.note("how are you", actions: [], line: nil, now: now, timeZone: utc)
        #expect(memory.waiting == nil)
        #expect(memory.turns.map(\.did) == ["asked: What should I remind you about?", "set reminder 2026-12-01 14:05 the bins",
                                            "started a 10 minute timer; music pause", "talked with them"])
        for n in 0..<10 { memory.note("turn \(n)", actions: [], line: nil, now: now, timeZone: utc) }
        #expect(memory.turns.count == HandsRouter.historyKept)
        memory.wipe()
        #expect(memory.turns.isEmpty && memory.waiting == nil)
    }

    /// The lead's place-remind merge: a place lookup and a place reminder are noted in RouteMirror's words.
    @Test func aPlaceReminderIsNotedAsTheMirrorNotesIt() {
        let now = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC (R-024)
        let ask = PlaceRemindAsk(trigger: .arrive, place: .home, what: "water the plants")
        let order = PlaceRemindOrder(id: "p1", ask: ask, spot: PlaceSpot(name: "home", latitude: 40.1, longitude: -75.2))
        let lookup = PlaceLookup(id: "p2", query: "Zephyr Market",
                                 ask: PlaceRemindAsk(trigger: .arrive, place: .named, name: "Zephyr Market", what: "buy eggs"))
        let utc = TimeZone(identifier: "UTC")!
        #expect(HandsRouter.Memory.did([.placeRemind(order)], line: "Okay.", now: now, timeZone: utc) == "place remind")
        #expect(HandsRouter.Memory.did([.placeLookup(lookup)], line: "x", now: now, timeZone: utc) == "place lookup")
    }

    /// review-55, MUST 4 (D-67002, one wait): the router's order goes through the turn's full screen and crisis-late's
    /// one wait list like any order; a flagged turn is never kept for its next read, and a flag forgets the slot and
    /// what it kept. Pinned in the app's own source (the app does not build on Linux).
    @Test func theRoutersOrderWaitsAndAFlaggedTurnIsNeverKept() throws {
        let hands = try String(contentsOf: Self.root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        func at(_ s: String, after: String.Index? = nil) throws -> String.Index {
            try #require(hands.range(of: s, range: (after ?? hands.startIndex)..<hands.endIndex), "\(s)").lowerBound
        }
        // the screen is required (no default), and the one wait is crisis-late's
        #expect(hands.contains("fullScreen: @escaping HandsFullScreen.Screen, screened: CareNotice?,"))
        #expect(!hands.contains("fullScreen: HandsFullScreen.Screen? = nil") && !hands.contains("composedCare"))
        let body = try at("private func lineNow(")
        let routed = try at("read = await routed(text, choice: choice, macAway: macAway, screened: screened)", after: body)
        // crisis-late's item 7: who started the order is read from the final read, the router's included
        let started = try at("let startedBy = LateFlag.startedBy(heard: text, said: read?.1, previous: lastReadTurn, turn: turnId)", after: routed)
        let screen = try at("let care = await HandsFullScreen.care(heard: text, said: read?.1", after: started)
        _ = try at("reply = LateFlag.stamped(reply, turn: turnId, startedBy: startedBy)", after: screen)
        let held = try at("if care != nil { routerHeld = true }", after: screen)
        let wait = try at("switch await waitsCleared(reply, turnId: turnId, text: text, said: read?.1) {", after: held)
        let flagged = try at("case .flagged: slot.forget(); after.forget(); routerHeld = true; return nil", after: wait)
        _ = try at("let acted = await act(reply)", after: flagged)
        // nothing of a flagged turn is noted
        let line = try at("func line(for text: String")
        let note = try at("routerMemory.note(text, actions: routerActions, line: said", after: line)
        let guardAt = try at("if RouterDownload.shared.on, !routerHeld, HandsVet.care(bridge: nil, screened: screened) == nil, !lateFlagged.contains(turnId),\n           !SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date()) {", after: line)
        #expect(guardAt < note && note < body)
        // a flag, on time or late, forgets the slot and the router's memory
        let flag = try at("SpeaksFirstPhone.book.onFlagged { [weak self] in")
        let flagEnd = try at("}\n        }\n", after: flag)
        let slotGone = try at("self?.slot.forget()", after: flag), memoryGone = try at("self?.routerMemory.wipe()", after: flag)
        #expect(slotGone < flagEnd && memoryGone < flagEnd)
        let undo = try at("func undo(turn: String) async -> (undone: Bool, refused: [HandsBooking.Kind]) {")
        #expect(try at("routerMemory.wipe()", after: undo) < at("let undo = LateFlag.undo(", after: undo))
    }

    /// The lead's ask on merging crisis-late step 10: a late flag on a turn the router read takes its booking back
    /// through LateFlag.undo, as on any turn the hands read (PhoneHands.lineNow stamps the router's read the same way).
    @Test func aLateFlagOnARouterReadTurnUndoesItsBooking() throws {
        let now = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC (R-024)
        let utc = TimeZone(identifier: "UTC")!
        let heard = "can you make sure I don't forget the bins, like 4pm"  // the word rules read nothing here
        var slot = HandsSlot()
        slot.began()
        #expect(slot.turn(heard, now: now) == nil)
        // the router's call, as the gate passes it, becomes the order the hands read
        let order = try #require(HandsRouter.order("reminder", ["when": .text("4pm"), "what": .text("the bins")], items: []))
        let composed = slot.turn(order, now: now)
        let read = try #require(composed)
        let startedBy = LateFlag.startedBy(heard: heard, said: read.text, previous: "t1", turn: "t2")
        #expect(startedBy == "t1", "the order is not their words, so the turn before is stamped too")
        let reply = try #require(Hands.reply(to: read.text, intent: read.intent, clock: HandsClock(now: now, timeZone: utc),
                                             ledger: HandsLedger()))
        let stamped = LateFlag.stamped(reply, turn: "t2", startedBy: startedBy)
        let booked = stamped.actions.compactMap { action -> HandsBooking? in
            if case .book(let b) = action { return b } else { return nil }
        }
        #expect(booked.count == 1 && booked.first?.turnId == "t2")
        let ledger = HandsLedger(items: booked)
        // the flag on the router-read turn, and on the turn before it, each take the booking back
        #expect(LateFlag.undo(turn: "t2", ledger: ledger, places: []).bookings == booked)
        #expect(LateFlag.undo(turn: "t1", ledger: ledger, places: []).bookings == booked)
        #expect(LateFlag.undo(turn: "t3", ledger: ledger, places: []).bookings.isEmpty)
    }

    @Test func itIsOffByDefaultAndHiddenUntilItWaitsForTheCrisisVerdict() {
        let defaults = UserDefaults(suiteName: "HandsRouterTests-\(UUID().uuidString)")!
        #expect(defaults.bool(forKey: HandsRouter.defaultsKey) == false)
        // review-55: with it on, 3 must-card lines the phrase screen misses were acted on; hidden until the router
        // waits for the model's verdict (the lead's ruling, 2026-12-20).
        #expect(HandsRouter.settingShown == false)
    }

    @Test func aSettingTurnedOnBeforeItWasHiddenReadsOff() throws {
        let app = Self.root.appendingPathComponent("AmikaPhone")
        let router = try String(contentsOf: app.appendingPathComponent("Services/PhoneRouter.swift"), encoding: .utf8)
        #expect(router.contains("var on: Bool { HandsRouter.settingShown && UserDefaults.standard.bool(forKey: HandsRouter.defaultsKey) }"))
        let settings = try String(contentsOf: app.appendingPathComponent("Views/SettingsGroupViews.swift"), encoding: .utf8)
        #expect(settings.contains("if HandsRouter.settingShown { SmarterRequestsSection() }"))
        // every use in the app goes through `on` (the router's file is nil while it is off)
        let hands = try String(contentsOf: app.appendingPathComponent("Services/PhoneHands.swift"), encoding: .utf8)
        #expect(!hands.contains("HandsRouter.defaultsKey") && !router.replacingOccurrences(of: "var on: Bool { HandsRouter.settingShown && UserDefaults.standard.bool(forKey: HandsRouter.defaultsKey) }", with: "").contains("bool(forKey: HandsRouter.defaultsKey)"))
    }
}
