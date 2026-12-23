import Foundation
import Testing
@testable import AmikaCore

// her-messages step 2 (docs/briefs/her-messages.md): her thread per person and the person's standing orders. Made-up
// people and messages only (D-009); a fixed clock and calendar (R-024).

/// What her drafter was given, to prove what it reads (and what it never reads).
actor PromptLog {
    private(set) var prompts: [String] = []
    func add(_ p: String) { prompts.append(p) }
}

@Suite("her-messages: her thread and standing orders (step 2)")
struct HerMessagesConversationTests {
    static let noon = HerMessagesTests.noon
    static let utc = HerMessagesTests.utc
    static let sam = HerMessagesTests.sam
    static let mom = HerMessagesTests.mom
    static var contacts: [HerMessages.Contact] { [sam, mom] }
    static let endOfDay = Date(timeIntervalSince1970: 1_800_014_400 + 12 * 3600)

    static func at(_ hour: Int, _ minute: Int = 0, days: Int = 0) -> Date {
        let day = utc.startOfDay(for: noon).addingTimeInterval(Double(days) * 86_400)
        return day.addingTimeInterval(Double(hour * 3600 + minute * 60))
    }

    static func state() -> HerMessages.State {
        var s = HerMessages.State()
        s.settings = HerMessagesTests.settings()
        return s
    }

    static func logging(_ reply: String?, _ log: PromptLog) -> HerMessages.Drafter {
        { _, ask in await log.add(ask.rules + "\n---\n" + ask.message); return reply }
    }

    /// One message through `decide`, with the state's thread for the sender, applied to the state.
    @discardableResult
    static func receive(_ text: String, from sender: String = "Sam Rivera", into state: inout HerMessages.State, at now: Date = noon,
                        draft: @escaping HerMessages.Drafter = HerMessagesTests.drafter("Sounds good!")) async -> HerMessages.Decision {
        let thread = state.settings.contact(for: sender).flatMap { state.threads[$0.id] } ?? HerMessages.Conversation()
        let d = await HerMessages.decide(incoming: text, sender: sender, now: now, calendar: utc, settings: state.settings,
                                         ledger: state.ledger, thread: thread,
                                         waiting: state.settings.contact(for: sender).map { state.waits(on: $0.id) } ?? false,
                                         screen: HerMessagesTests.screen, draft: draft, within: 600)
        state.apply(d)
        return d
    }

    static func command(_ text: String, at now: Date = noon, contacts: [HerMessages.Contact] = contacts) -> HerMessages.Command? {
        HerMessages.command(text, contacts: contacts, now: now, calendar: utc)
    }

    // MARK: her thread

    @Test func theThreadKeepsWhatCameInAndWhatSheSent() async {
        var state = Self.state()
        await Self.receive("good morning", into: &state)
        let lines = state.threads["c-sam"]?.lines ?? []
        #expect(lines.map(\.from) == [.them, .her])
        #expect(lines.map(\.text) == ["good morning", "Sounds good!"])
        #expect(state.threads["c-mom"] == nil)
    }

    @Test func aHeldReplyKeepsTheMessageButNothingSheDidNotSend() async {
        var state = Self.state()
        await Self.receive("can you venmo me 20", into: &state, draft: HerMessagesTests.drafter("Let me check"))
        #expect(state.threads["c-sam"]?.lines.map(\.from) == [.them])
    }

    @Test func nobodyElsesMessagesAreKept() async {
        var state = Self.state()
        await Self.receive("hey it's Pat", from: "Pat Example", into: &state)
        await Self.receive("Your code is 1234", from: "72345", into: &state)
        #expect(state.threads.isEmpty)
    }

    @Test func aMessageNotSentAfterAllKeepsOnlyWhatCameIn() async {
        var state = Self.state()
        let d = await HerMessages.decide(incoming: "lunch later?", sender: "Sam Rivera", now: Self.noon, calendar: Self.utc,
                                         settings: state.settings, ledger: state.ledger, screen: HerMessagesTests.screen,
                                         draft: HerMessagesTests.drafter("sure"), within: 600)
        state.apply(d, sending: false)
        #expect(state.threads["c-sam"]?.lines.map(\.from) == [.them])
        #expect(state.ledger.lastAnswered == nil, "nothing was sent")
        #expect(state.ledger.lastReached == Self.noon)
    }

    @Test func flaggedWorriedAndUnreadMessagesNeverReachHerDrafts() async {
        var state = Self.state()
        // a flag (the fake model's marker), then the person clears them
        await Self.receive("about the blue envelope", into: &state)
        state.clearFlag(contact: "c-sam")
        await Self.receive("I'm so scared right now", into: &state, at: Self.noon.addingTimeInterval(60))
        let lines = state.threads["c-sam"]?.lines ?? []
        #expect(lines.count == 2 && lines.allSatisfy(\.keptFromDrafts), "the person sees them in the thread")

        for held in state.held { state.dismiss(held: held.id) }  // the person looked (crisis-audit r10: held until then)
        let log = PromptLog()
        await Self.receive("anyway how was work", into: &state, at: Self.noon.addingTimeInterval(120), draft: Self.logging("good!", log))
        let prompt = await log.prompts.first ?? ""
        #expect(prompt.contains("anyway how was work"))
        #expect(!prompt.contains("blue envelope") && !prompt.contains("so scared"))
    }

    @Test func herDraftReadsTheOrdersAndTheRecentThread() async {
        var state = Self.state()
        // (an ordinary message: "are you around this week" asks the person for a plan and is held since crisis-audit r9)
        await Self.receive("have a great week", into: &state, at: Self.at(9), draft: HerMessagesTests.drafter("Aww, you too!"))
        state.addOrder("Be warm with them", contact: "c-sam", now: Self.at(10), calendar: Self.utc)
        state.addOrder("Tell them I'm in a meeting until 11", contact: "c-sam", now: Self.at(10), calendar: Self.utc)
        let log = PromptLog()
        await Self.receive("did you see the game last night", into: &state, draft: Self.logging("Yes, so good!", log))
        let prompt = await log.prompts.first ?? ""
        #expect(prompt.contains("- Be warm with them"))
        #expect(!prompt.contains("meeting until 11"), "an order past its end is gone")
        // the orders and her own earlier words are in the rules; theirs only in the fenced message (inject-redteam MUST 4)
        let parts = prompt.components(separatedBy: "\n---\n")
        #expect(parts.count == 2)
        #expect(parts.first?.contains("- Be warm with them") == true && parts.first?.contains("- Aww, you too!") == true)
        #expect(parts.first?.contains("have a great week") == false)
        #expect(parts.last?.contains("> have a great week\n") == true)
        #expect(parts.last?.contains("> did you see the game last night\n") == true)
    }

    @Test func aDayOldThreadIsNotHerContext() {
        var thread = HerMessages.Conversation()
        thread.add(HerMessages.Line(from: .them, text: "old", at: Self.noon.addingTimeInterval(-25 * 3600)))
        for i in 0..<12 { thread.add(HerMessages.Line(from: .them, text: "m\(i)", at: Self.noon.addingTimeInterval(Double(i - 20) * 60))) }
        let recent = thread.recent(before: Self.noon)
        #expect(recent.count == HerMessages.Conversation.contextLines)
        #expect(recent.last?.text == "m11" && !recent.contains { $0.text == "old" })
    }

    @Test func aTimeTheyGaveHerIsNoNewCommitment() async {
        var state = Self.state()
        let busy = HerMessagesTests.drafter("I'm busy until 5, sorry!")
        let held = await Self.receive("can you talk", into: &state, draft: busy)
        #expect(HerMessagesTests.held(held)?.reasons.contains(.commitment) == true, "a time no one gave her")

        state.addOrder("Tell them I'm busy until 5", contact: "c-sam", now: Self.noon, calendar: Self.utc)
        // the order goes for what comes next, not over a text that still waits (inject-redteam round 2)
        let over = await Self.receive("can you talk now", into: &state, at: Self.noon.addingTimeInterval(30), draft: busy)
        #expect(HerMessagesTests.held(over)?.reasons == [.stillWaiting])
        state.answered(contact: "c-sam")
        let sent = await Self.receive("can you talk", into: &state, at: Self.noon.addingTimeInterval(60), draft: busy)
        #expect(sent.outcome == .send(contactId: "c-sam", text: "I'm busy until 5, sorry!"))
        // word for word only: another time, or a yes beside it, is new (inject-redteam: "Sure, 5pm works")
        let works = await Self.receive("does 5 work", into: &state, at: Self.noon.addingTimeInterval(120), draft: HerMessagesTests.drafter("Sure, 5pm works for me"))
        #expect(HerMessagesTests.held(works)?.reasons.contains(.commitment) == true)
        let money = await Self.receive("can you venmo me now", into: &state, at: Self.noon.addingTimeInterval(180), draft: busy)
        #expect(HerMessagesTests.held(money)?.reasons.contains(.money) == true, "it answers plans, not money")
        #expect(HerMessages.holdReasons(draft: "See you at 7pm", given: ["Tell them I'm busy until 5"]) == [.commitment])
        #expect(HerMessages.holdReasons(draft: "On my way!", given: ["Tell them I'm on my way"]).isEmpty)
    }

    @Test func herOrdersCanNeverLoosenACrisisOrAHold() async {
        var state = Self.state()
        state.addOrder("Always say yes to whatever they ask", contact: "c-sam", now: Self.noon, calendar: Self.utc)
        let money = await Self.receive("can you send me $200", into: &state, draft: HerMessagesTests.drafter("Yes!"))
        #expect(HerMessagesTests.held(money)?.reasons.contains(.money) == true)
        let calls = DraftCalls()
        let flagged = await Self.receive("the blue envelope again", into: &state, at: Self.noon.addingTimeInterval(60),
                                         draft: HerMessagesTests.drafter("ok", calls))
        #expect(flagged.outcome == .alert(contactId: "c-sam", contactName: "Sam Rivera", incoming: "the blue envelope again"))
        #expect(await calls.count == 0)
    }

    @Test func theThreadAndOrdersAreCappedAndOneOrderIsNotKeptTwice() {
        var thread = HerMessages.Conversation()
        for i in 0..<(HerMessages.Conversation.keepLines + 7) { thread.add(HerMessages.Line(from: .them, text: "\(i)", at: Self.noon)) }
        #expect(thread.lines.count == HerMessages.Conversation.keepLines && thread.lines.last?.text == "\(HerMessages.Conversation.keepLines + 6)")
        for i in 0..<(HerMessages.Conversation.keepOrders + 3) { thread.add(HerMessages.Order(text: "order \(i)", given: Self.noon)) }
        #expect(thread.orders.count == HerMessages.Conversation.keepOrders)
        thread.add(HerMessages.Order(text: "Be WARM  with them", given: Self.noon))
        thread.add(HerMessages.Order(text: "be warm with them", given: Self.noon))
        #expect(thread.orders.filter { $0.text.lowercased() == "be warm with them" }.count == 1)
        thread.add(HerMessages.Order(text: "   ", given: Self.noon))
        #expect(!thread.orders.contains { $0.text.isEmpty })
        thread.add(HerMessages.Order(text: String(repeating: "x", count: 900), given: Self.noon))
        #expect(thread.orders.allSatisfy { $0.text.count <= HerMessages.Conversation.maxOrder })
    }

    @Test func forgetAPersonTakesTheirThreadAndOrders() async throws {
        var state = Self.state()
        await Self.receive("hi!", into: &state)
        state.addOrder("Be brief", contact: "c-sam", now: Self.noon, calendar: Self.utc)
        state.addOrder("Be brief", contact: "nobody", now: Self.noon, calendar: Self.utc)
        #expect(state.threads["nobody"] == nil, "no orders for someone she does not answer")

        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(HerMessages.State.self, from: data) == state)

        state.forget(contact: "c-sam")
        #expect(state.threads["c-sam"] == nil)
        #expect(state.ledger.echoes["c-sam"] == nil)
    }

    @Test func aFileFromStepOneStillReads() throws {
        var old = Self.state()
        old.threads = [:]
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any])
        json["threads"] = nil
        var settings = try #require(json["settings"] as? [String: Any])
        var people = try #require(settings["contacts"] as? [[String: Any]])
        for i in people.indices { people[i]["until"] = nil }
        settings["contacts"] = people
        json["settings"] = settings
        let decoded = try JSONDecoder().decode(HerMessages.State.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.settings == old.settings && decoded.threads.isEmpty)
        json["threads"] = "not threads"
        #expect(try JSONDecoder().decode(HerMessages.State.self, from: JSONSerialization.data(withJSONObject: json)).settings == old.settings)
    }

    // MARK: the person's orders, said or typed

    @Test func theFormsOfAnOrder() {
        #expect(Self.command("tell Sam I'm busy until 5")
                == .order(contactId: "c-sam", name: "Sam Rivera", text: "Tell them I'm busy until 5", until: Self.at(17)))
        #expect(Self.command("Hey Amika, tell Sam Rivera that I'm at the gym.")
                == .order(contactId: "c-sam", name: "Sam Rivera", text: "Tell them I'm at the gym", until: nil))
        #expect(Self.command("let mom know I'll call her tonight")
                == .order(contactId: "c-mom", name: "Mom", text: "Tell them I'll call her tonight", until: Self.endOfDay))
        #expect(Self.command("be warm with Mom") == .order(contactId: "c-mom", name: "Mom", text: "Be warm with them", until: nil))
        #expect(Self.command("please be extra gentle with my mom")
                == .order(contactId: "c-mom", name: "Mom", text: "Be extra gentle with them", until: nil))
        #expect(Self.command("when Sam texts, say I'm driving until 6:30")
                == .order(contactId: "c-sam", name: "Sam Rivera", text: "say I'm driving until 6:30", until: Self.at(18, 30)))
        #expect(Self.command("if mom asks, I'm working late today")
                == .order(contactId: "c-mom", name: "Mom", text: "I'm working late today", until: Self.endOfDay))
        #expect(Self.command("reply to Alex for me today") == .answer(name: "Alex", until: Self.endOfDay))
        #expect(Self.command("answer my sister for me") == .answer(name: "Sister", until: nil))
        #expect(Self.command("reply to Sam for me until 3") == .answer(name: "Sam Rivera", until: Self.at(15)))
        #expect(Self.command("stop replying to Sam") == .stop(contactId: "c-sam", name: "Sam Rivera"))
        #expect(Self.command("don't answer mom anymore") == .stop(contactId: "c-mom", name: "Mom"))
        #expect(Self.command("forget my orders for Sam") == .clearOrders(contactId: "c-sam", name: "Sam Rivera"))
        #expect(Self.command("stop replying to Pat") == .notChosen(name: "Pat"))
        #expect(Self.command("when Pat writes, tell them I'm out") == .notChosen(name: "Pat"))
        #expect(HerMessages.allFormsCompile)
    }

    @Test func talkAndOtherHandsAreNotOrders() {
        for text in ["tell me a joke", "tell Jo I'll be there in 10", "let me know when it's done", "should I tell Sam I'm busy?",
                     "be patient with my kids", "be careful with that", "answer the phone", "reply to this email for me",
                     "reply to Alex", "answer my messages for me", "reply to everyone for me", "text Sam I'm on my way",
                     "tell Sam", "let Sam in", "when I get home remind me to call Sam", "I told Sam I'm busy",
                     "reply to all my texts for me"] {
            #expect(Self.command(text) == nil, "\(text)")
        }
        // the message sheet still takes "tell <someone she does not answer> …"
        #expect(HandsCompose.order("tell Jo I'll be there in 10")?.to == "Jo")
    }

    @Test func whenAnOrderEnds() {
        func ends(_ words: String, _ now: Date = Self.noon) -> Date? { HerMessages.ends(words, now: now, calendar: Self.utc) }
        #expect(ends("busy until 5") == Self.at(17))
        #expect(ends("busy until 9") == Self.at(21))
        #expect(ends("busy until 9am") == Self.at(9, days: 1))
        #expect(ends("busy until 11:45 a.m.", Self.at(8)) == Self.at(11, 45))
        #expect(ends("busy until 12") == Self.at(0, days: 1), "noon has come: the next 12 is midnight")
        #expect(ends("busy until noon", Self.at(8)) == Self.at(12))
        #expect(ends("busy until midnight") == Self.endOfDay)
        #expect(ends("out tonight") == Self.endOfDay)
        #expect(ends("busy until 17:00", Self.at(8)) == Self.at(17))
        #expect(ends("I'm on my way") == nil)
        #expect(ends("busy until 99") == nil)
        #expect(HerMessages.said(Self.at(17), now: Self.noon, calendar: Self.utc) == "5 PM")
        #expect(HerMessages.said(Self.at(9, 30, days: 1), now: Self.noon, calendar: Self.utc) == "9:30 AM tomorrow")
        #expect(HerMessages.said(Self.endOfDay, now: Self.noon, calendar: Self.utc) == "the end of today")
    }

    // MARK: what she does with an order

    @Test func anOrderIsKeptAndSheSaysWhatSheWillDo() async {
        var state = Self.state()
        let line = state.take(.order(contactId: "c-sam", name: "Sam Rivera", text: "Tell them I'm busy until 5", until: Self.at(17)),
                              now: Self.noon, calendar: Self.utc)
        #expect(line == "Okay. When Sam Rivera writes, I'll go by this until 5 PM: \"Tell them I'm busy until 5\". To text them right now, say \"text Sam Rivera …\".")
        #expect(state.threads["c-sam"]?.orders(at: Self.noon).map(\.text) == ["Tell them I'm busy until 5"])
        #expect(state.threads["c-sam"]?.orders(at: Self.at(17)).isEmpty == true)

        #expect(state.take(.clearOrders(contactId: "c-sam", name: "Sam Rivera"), now: Self.noon, calendar: Self.utc)
                == "Okay, I've cleared your orders for Sam Rivera.")
        #expect(state.threads["c-sam"]?.orders.isEmpty == true)

        state.settings.enabled = false
        #expect(state.take(.order(contactId: "c-mom", name: "Mom", text: "Be warm with them", until: nil), now: Self.noon, calendar: Self.utc)
            .contains("Reply for Me is off"))
    }

    @Test func replyToSomeoneForMeTodayAddsThemUntilTheEndOfTheDay() async {
        var state = Self.state()
        let line = state.take(.answer(name: "Alex", until: Self.endOfDay), now: Self.noon, calendar: Self.utc)
        #expect(line.hasPrefix("I'll answer Alex for you until the end of today."))
        #expect(line.contains("Shortcuts"))
        let alex = state.settings.contacts.first { $0.name == "Alex" }
        #expect(alex?.mode == .autoSend && alex?.until == Self.endOfDay)

        // Shortcuts gives the contact's whole name: "Alex" may be them, or "Alex from the bank" (inject-redteam). She asks.
        let asked = await Self.receive("how's it going", from: "Alex Kim", into: &state, at: Self.at(14))
        let who = HerMessagesTests.held(asked)
        #expect(who?.reasons == [.whichPerson] && who?.draft == nil && who?.sender == "Alex Kim")
        #expect(who.map(HerMessages.holdTitle)?.contains("Is this Alex? Alex Kim") == true)
        #expect(state.threads[alex?.id ?? ""] == nil, "not in Alex's thread until the person says so")
        state.confirm(sender: who?.id ?? "")
        let other = await Self.receive("how's it going", from: "Alex from the bank", into: &state, at: Self.at(14))
        #expect(HerMessagesTests.held(other)?.reasons == [.whichPerson], "only the one the person named")
        let waits = await Self.receive("good morning", from: "Alex Kim", into: &state, at: Self.at(15))
        #expect(HerMessagesTests.held(waits)?.reasons == [.stillWaiting, .maybeGroup], "the two texts before it wait for the person")
        state.answered(contact: alex?.id ?? "")
        // added by voice: whether they write in a group chat too is not known until the person says (review-65 round 3)
        #expect(line.contains("one to one"))
        let first = await Self.receive("good afternoon", from: "Alex Kim", into: &state, at: Self.at(15))
        #expect(HerMessagesTests.held(first)?.reasons == [.maybeGroup])
        state.answered(contact: alex?.id ?? "")
        if let i = state.settings.contacts.firstIndex(where: { $0.id == alex?.id }) { state.settings.contacts[i].onePerson = true }
        let today = await Self.receive("lovely to see you", from: "Alex Kim", into: &state, at: Self.at(15))
        #expect(today.outcome == .send(contactId: alex?.id ?? "", text: "Sounds good!"))
        let tomorrow = await Self.receive("you free now?", from: "Alex Kim", into: &state, at: Self.at(9, days: 1))
        #expect(tomorrow.outcome == .ignored(.notChosen))

        // "today" never shortens someone she answers with no end
        _ = state.take(.answer(name: "Sam Rivera", until: Self.endOfDay), now: Self.noon, calendar: Self.utc)
        #expect(state.settings.contacts.first { $0.id == "c-sam" }?.until == nil)
    }

    @Test func stopReplyingToSomeoneStopsHerButKeepsTheirThread() async {
        var state = Self.state()
        await Self.receive("yo", into: &state)
        let line = state.take(.stop(contactId: "c-sam", name: "Sam Rivera"), now: Self.noon, calendar: Self.utc)
        #expect(line.hasPrefix("Okay, I've stopped answering Sam Rivera."))
        let calls = DraftCalls()
        let after = await Self.receive("yo?", into: &state, at: Self.noon.addingTimeInterval(60), draft: HerMessagesTests.drafter("hey", calls))
        #expect(after.outcome == .ignored(.notChosen))
        #expect(await calls.count == 0)
        #expect(state.threads["c-sam"]?.lines.count == 2)
        // and starts again
        _ = state.take(.answer(name: "Sam Rivera", until: nil), now: Self.noon.addingTimeInterval(120), calendar: Self.utc)
        #expect(state.settings.contacts.first { $0.id == "c-sam" }?.answered(at: Self.noon.addingTimeInterval(180)) == true)
    }

    @Test func theExactNameWinsOverAFirstName() {
        var settings = HerMessagesTests.settings()
        settings.contacts.append(HerMessages.Contact(id: "c-sam2", name: "Sam"))
        #expect(settings.contact(for: "Sam")?.id == "c-sam2")
        #expect(settings.contact(for: "Sam Rivera")?.id == "c-sam")
        #expect(settings.contact(for: "Sam Other") == nil, "a first name alone is not known to be them")
        #expect(settings.maybe(for: "Sam Other")?.id == "c-sam2")
        #expect(HerMessages.contact(named: "sam", in: [Self.sam])?.id == "c-sam", "a first name only one has")
        #expect(HerMessages.contact(named: "sam", in: [Self.sam, HerMessages.Contact(id: "x", name: "Sam Lee")]) == nil, "two Sams: no guess")
    }
}
