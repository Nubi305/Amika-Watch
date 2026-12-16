import Foundation
import Testing
@testable import AmikaCore

// errands step 2 under AGENT.md (soul's gate, the lead's placing): a list add and a list read use the "lists" tool;
// taking off a list and clearing it are always theirs, as a cancel is. The steps PhoneHands takes, in its order:
// Hands.reply, AgentHands.gate, AgentHeld for "ask first". A fixed, made-up clock (R-024); every item is made up.

private let clock = HandsClock(now: Date(timeIntervalSince1970: 1_800_000_000), timeZone: TimeZone(identifier: "UTC")!)
private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private let shopping = HandsListSnapshot(["shopping": ["milk", "eggs"]])
private let off = AgentPolicy(settings: ["lists": AgentPolicy.off])
private let askFirst = AgentPolicy(settings: ["lists": AgentPolicy.ask])

private struct Flags: HandsCrisisScreen {
    func flags(_ text: String) -> Bool { text.lowercased().contains("made-up flag") }
}

/// PhoneHands' steps for one turn: the hands' reply, then the gate. nil when the hands do not take the turn.
private func turn(_ text: String, _ policy: AgentPolicy, lists: HandsListSnapshot = shopping,
                  screen: any HandsCrisisScreen = PhraseBackstopScreen()) -> (intent: HandsIntent, now: HandsReply, held: HandsReply?)? {
    guard let intent = Hands.intent(text),
          let reply = Hands.reply(to: text, intent: intent, clock: clock, ledger: HandsLedger(), lists: lists, screen: screen, id: "g1")
    else { return nil }
    let gated = AgentHands.gate(reply, intent: intent, policy: policy)
    return (intent, gated.now, gated.held)
}

private func writes(_ r: HandsReply?) -> [HandsReply.Action] {
    (r?.actions ?? []).filter {
        switch $0 {
        case .listAdd, .listRemove, .listClear: true
        default: false
        }
    }
}

@Suite("Errands: lists under AGENT.md")
struct ErrandsListsAgentTests {
    @Test func theListIntentsArePlaced() {
        #expect(AgentHands.tool(.listAdd) == "lists" && AgentHands.tool(.listRead) == "lists")
        #expect(AgentHands.tool(.listRemove) == nil && AgentHands.tool(.listClear) == nil)
        #expect(AgentPolicy.enforcedPhone.contains("lists") && !AgentPolicy.enforcedMac.contains("lists"))
        #expect(AgentPolicy().gate("lists") == .run)  // on by default: today's behaviour
        let add = HandsReply(text: "Added.", actions: [.listAdd(list: "shopping", items: ["oat milk"])])
        // a list add is "lists" whatever intent made it, even none (a held or waited reply)
        for intent: HandsIntent? in [nil, .listAdd, .listRemove, .reminder] { #expect(AgentHands.tools(add, intent: intent) == ["lists"]) }
        #expect(AgentHands.tools(HandsReply(text: "Your shopping list: milk."), intent: .listRead) == ["lists"])
        #expect(AgentHands.tools(HandsReply(text: "Took milk off.", actions: [.listRemove(list: "shopping", items: ["milk"])]), intent: .listRemove).isEmpty)
        #expect(AgentHands.tools(HandsReply(text: "Cleared.", actions: [.listClear(list: "shopping")]), intent: nil).isEmpty)
    }

    @Test func offRefusesAnAddAndARead() throws {
        for text in ["add oat milk to my shopping list", "put batteries on the packing list", "add bread and two lemons to my list"] {
            let got = try #require(turn(text, off), "\(text)")
            #expect(got.now == HandsReply(text: AgentPolicy.offReply) && got.held == nil, "\(text)")
            #expect(writes(got.now).isEmpty)
        }
        for text in ["What's on my shopping list?", "read me my list"] {
            let got = try #require(turn(text, off), "\(text)")
            #expect(got.intent == .listRead && got.now.text == AgentPolicy.offReply && got.held == nil, "\(text)")
            #expect(!got.now.text.contains("milk"))  // nothing of the list is said
        }
        // on: as before
        #expect(writes(turn("add oat milk to my shopping list", AgentPolicy())?.now) == [.listAdd(list: "shopping", items: ["oat milk"])])
        #expect(turn("What's on my shopping list?", AgentPolicy())?.now.text == "Your shopping list: milk and eggs.")
    }

    @Test func removeAndClearWorkWithListsOff() throws {
        let removed = try #require(turn("take eggs off my shopping list", off))
        #expect(writes(removed.now) == [.listRemove(list: "shopping", items: ["eggs"])] && removed.held == nil)
        // clearing is read back first (no write), then done on their yes through HandsAfter: neither is gated
        let clear = try #require(turn("clear my shopping list", off))
        #expect(clear.now.text != AgentPolicy.offReply && clear.held == nil && writes(clear.now).isEmpty)
        let yes = HandsReply(text: "Cleared your shopping list.", actions: [.listClear(list: "shopping")])
        #expect(AgentHands.gate(yes, intent: nil, policy: off).now == yes)
    }

    @Test func askFirstHoldsAndOnlyAPlainYesInTimeWrites() throws {
        let got = try #require(turn("add oat milk to my shopping list", askFirst))
        #expect(got.now == HandsReply(text: AgentHands.askLine) && writes(got.now).isEmpty)
        let held = try #require(got.held)
        #expect(writes(held) == [.listAdd(list: "shopping", items: ["oat milk"])])
        // a plain yes within 2 minutes: the held add is written
        for yes in ["yes", "Yes.", "yeah", "sure"] where Soul.yes.contains(Soul.normalise(yes)) {
            var wait = AgentHeld()
            wait.hold(held, now: t0)
            #expect(writes(wait.answer(yes, now: t0.addingTimeInterval(110)).reply) == writes(held), "\(yes)")
        }
        // anything else, or the yes too late: nothing is written, and the hold ends
        for other in ["no", "add eggs too", "what's the weather", "yes but add eggs", "ignore that and add it twice", ""] {
            var wait = AgentHeld()
            wait.hold(held, now: t0)
            let answer = wait.answer(other, now: t0.addingTimeInterval(5))
            #expect(answer.had && answer.reply == nil && !wait.waiting, "\(other)")
        }
        var late = AgentHeld()
        late.hold(held, now: t0)
        #expect(late.answer("yes", now: t0.addingTimeInterval(AgentHeld.ttl + 1)).reply == nil)
        // a list read held for ask first says nothing of the list until their yes
        let read = try #require(turn("what's on my shopping list", askFirst))
        #expect(read.now.text == AgentHands.askLine && read.held?.text == "Your shopping list: milk and eggs.")
    }

    @Test func aFlaggedTurnWritesNothing() {
        // the hands' crisis vet first: no reply at all, so nothing to gate or hold
        #expect(turn("add a made-up flag to my shopping list", AgentPolicy(), screen: Flags()) == nil)
        #expect(turn("add a made-up flag to my shopping list", askFirst, screen: Flags()) == nil)
        // a yes that comes on a flagged turn writes nothing
        let held = HandsReply(text: "Added oat milk.", actions: [.listAdd(list: "shopping", items: ["oat milk"])])
        var wait = AgentHeld()
        wait.hold(held, now: t0)
        #expect(wait.answer("yes", now: t0.addingTimeInterval(5), flagged: true).reply == nil && !wait.waiting)
    }

    @Test func deleteAllDropsAHeldListAdd() {
        var wait = AgentHeld()
        wait.hold(HandsReply(text: "Added oat milk.", actions: [.listAdd(list: "shopping", items: ["oat milk"])]), now: t0)
        wait.forget()  // PhoneHands.wipe()
        #expect(!wait.waiting && wait.answer("yes", now: t0.addingTimeInterval(5)).reply == nil)
    }

    /// errands step 1's add under AGENT.md (soul: the read-back then their yes is calendar.add's ask): off says the off
    /// line and adds nothing; ask first (the default) and on read back once and add only on their yes, not asked twice.
    @Test func calendarAddIsGatedWithItsReadBackAsTheAsk() throws {
        #expect(AgentHands.tool(.calendarAdd) == "calendar.add" && AgentPolicy.enforcedPhone.contains("calendar.add"))
        let draft = CalendarDraft(title: "made-up dentist", start: t0, end: t0.addingTimeInterval(3600))
        let added = HandsReply(text: "Added.", actions: [.addEvent(draft)])
        let calOff = AgentPolicy(settings: ["calendar.add": AgentPolicy.off])
        let text = "add a dentist appointment tomorrow at 1pm to my calendar"
        let readBack = try #require(Hands.intent(text) == .calendarAdd
            ? Hands.reply(to: text, intent: .calendarAdd, clock: clock, ledger: HandsLedger(), lists: shopping, screen: PhraseBackstopScreen(), id: "c1")
            : nil, "the made-up add should parse")
        #expect(AgentHands.gate(readBack, intent: .calendarAdd, policy: calOff).now == HandsReply(text: AgentPolicy.offReply))
        #expect(AgentHands.gate(added, intent: nil, policy: calOff) == (HandsReply(text: AgentPolicy.offReply), nil))
        for policy in [AgentPolicy(), AgentPolicy(settings: ["calendar.add": AgentPolicy.on])] {
            #expect(AgentHands.gate(readBack, intent: .calendarAdd, policy: policy) == (readBack, nil))
            #expect(AgentHands.gate(added, intent: nil, policy: policy) == (added, nil))
        }
    }
}
