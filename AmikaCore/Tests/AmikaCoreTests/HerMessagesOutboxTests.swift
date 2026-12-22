import Foundation
import Testing
@testable import AmikaCore

// her-messages step 3 and the steal sweep's #7 and #23 (docs/briefs/her-messages.md): she sends what the person tells
// her to through their Amika Send shortcut, timed sends, and a held reply approved as it is. Made-up people and messages
// only (D-009); a fixed clock and calendar (R-024).

@Suite("her-messages: she sends on her own (step 3, #7, #23)")
struct HerMessagesOutboxTests {
    static let noon = HerMessagesTests.noon
    static let utc = HerMessagesTests.utc
    static func at(_ hour: Int, _ minute: Int = 0, days: Int = 0) -> Date { HerMessagesConversationTests.at(hour, minute, days: days) }

    static func order(_ text: String, at now: Date = noon) -> HerMessages.SendOrder? {
        HerMessages.sendOrder(text, now: now, calendar: utc)
    }

    static func state() -> HerMessages.State {
        var s = HerMessages.State()
        s.settings = HerMessagesTests.settings()
        s.settings.sendsForMe = true
        return s
    }

    static func item(_ text: String = "On my way", due: Date = noon, kind: HerMessages.Outgoing.Kind = .ordered,
                     contact: String? = "c-sam") -> HerMessages.Outgoing {
        HerMessages.Outgoing(kind: kind, contactId: contact, name: "Sam Rivera", to: "+1 (555) 010-0199", text: text, due: due, made: noon)
    }

    // MARK: the person's order

    @Test func anOrderToSendNowOrAtATime() {
        #expect(Self.order("text Sam I'm on my way") == .init(to: "Sam", text: "I'm on my way", due: nil))
        #expect(Self.order("Hey Amika, text Sam Rivera that I'm running late.")?.to == "Sam Rivera")
        #expect(Self.order("text Mom at 6 that I'm running late") == .init(to: "Mom", text: "I'm running late", due: Self.at(18)))
        #expect(Self.order("text Mom at 6:30pm saying dinner is ready") == .init(to: "Mom", text: "dinner is ready", due: Self.at(18, 30)))
        #expect(Self.order("text Sam in 20 minutes that I'm outside")?.due == Self.noon.addingTimeInterval(20 * 60))
        #expect(Self.order("text Sam in 2 hours saying call me")?.due == Self.noon.addingTimeInterval(2 * 3600))
        #expect(Self.order("tomorrow at 9 text Sam that I'm on my way")?.due == Self.at(9, days: 1))
        #expect(Self.order("text Sam tomorrow at 3 that the game is on")?.due == Self.at(15, days: 1))
        #expect(Self.order("text Mom tonight at 8 that I love her")?.due == Self.at(20))
        #expect(Self.order("at 9am, text Sam that I'm up")?.due == Self.at(9, days: 1), "9am has passed today")
        #expect(Self.order("text Sam at noon that lunch is on", at: Self.at(9))?.due == Self.at(12))
        #expect(HerMessages.sendFormsCompile)
    }

    @Test func whatIsNotAnOrderToSend() {
        for text in ["should I text Sam?", "text Sam", "call Sam", "I texted Sam at 6", "text Sam at 99 that hi",
                     "text Sam in 0 minutes that hi", "text Sam in 9999 hours that hi", "tell me a joke"] {
            #expect(Self.order(text) == nil, "\(text)")
        }
        // a time inside the message is the message's: sent now
        #expect(Self.order("text Sam I'll be home at 6") == .init(to: "Sam", text: "I'll be home at 6", due: nil))
    }

    // MARK: the outbox

    @Test func theShortcutIsGivenEachMessageOnceAndOnlyWhenDue() {
        var state = Self.state()
        state.queue(Self.item("later", due: Self.at(18)))
        state.queue(Self.item("now"))
        #expect(state.hasDue(now: Self.noon))
        let first = state.handNext(now: Self.noon)
        #expect(first?.text == "now")
        #expect(state.handNext(now: Self.noon) == nil, "never given twice; the later one is not due")
        #expect(state.handNext(now: Self.at(18))?.text == "later")
    }

    @Test func sentGoesInHerThreadAndIsNeverAnsweredWhenItComesBack() async {
        var state = Self.state()
        state.queue(Self.item("see you soon"))
        let handed = state.handNext(now: Self.noon)
        let sent = state.sent(handed?.id ?? "", now: Self.noon)
        #expect(sent?.text == "see you soon")
        #expect(state.outbox.isEmpty)
        #expect(state.threads["c-sam"]?.lines.last == HerMessages.Line(id: state.threads["c-sam"]?.lines.last?.id ?? "",
                                                                        from: .her, text: "see you soon", at: Self.noon))
        #expect(HerMessages.sentLine(Self.item("see you soon")) == "Sent to Sam Rivera: \"see you soon\".")
        // an auto-reply quoting it back is her own text: never answered
        let calls = DraftCalls()
        let echo = await HerMessagesTests.decide("see you soon", settings: state.settings, ledger: state.ledger,
                                                 draft: HerMessagesTests.drafter("ok", calls))
        #expect(echo.outcome == .ignored(.automated))
        #expect(await calls.count == 0)
        // a link without its id changes nothing
        #expect(state.sent("made-up", now: Self.noon) == nil)
    }

    @Test func notSentWaitsAgainAndAStaleOneNeverGoesOut() {
        var state = Self.state()
        state.queue(Self.item("try me"))
        let handed = state.handNext(now: Self.noon)
        #expect(state.notSent(handed?.id ?? "")?.handed == nil)
        #expect(state.handNext(now: Self.noon.addingTimeInterval(60))?.text == "try me")

        var stale = Self.state()
        stale.queue(Self.item("old news", due: Self.noon))
        let late = Self.noon.addingTimeInterval(HerMessages.sendWindow + 60)
        #expect(!stale.hasDue(now: late))
        #expect(stale.dropMissed(now: late).map(\.text) == ["old news"])
        #expect(stale.handNext(now: late) == nil && stale.outbox.isEmpty)
    }

    @Test func pausedNothingGoes() {
        var state = Self.state()
        state.queue(Self.item())
        state.settings.paused = true
        #expect(!state.hasDue(now: Self.noon))
        #expect(state.handNext(now: Self.noon) == nil)
        #expect(state.outbox.count == 1, "it waits; the person unpauses")
    }

    @Test func theOutboxIsCappedAndForgetTakesTheirs() {
        var state = Self.state()
        for i in 0..<(HerMessages.keepOutbox + 4) { state.queue(Self.item("m\(i)")) }
        #expect(state.outbox.count == HerMessages.keepOutbox)
        state.queue(Self.item("mom's", contact: "c-mom"))
        state.forget(contact: "c-sam")
        #expect(state.outbox.map(\.text) == ["mom's"])
    }

    // MARK: approving a held reply (#7, #23)

    @Test func anApprovalIsBoundToItsRecipientAndExactWords() async {
        var state = Self.state()
        state.apply(await HerMessagesTests.decide("dinner soon?", draft: HerMessagesTests.drafter("Let me check")))
        let held = state.held.first
        #expect(held.map { HerMessages.offerable($0, now: HerMessagesTests.noon) } == true)
        let item = state.approve(held: held?.id ?? "", now: Self.noon)
        #expect(item?.kind == .approved && item?.text == "Let me check")
        #expect(item?.contactId == "c-sam" && item?.to == "Sam Rivera", "the held reply's own sender, exactly as they wrote (MUST 6)")
        #expect(state.held.isEmpty)
        #expect(state.approve(held: held?.id ?? "", now: Self.noon) == nil, "approved once")
    }

    @Test func aWorryingOrFlaggedMessageIsNeverOfferedForApproval() async {
        var state = Self.state()
        // worried (R-46500), a crisis flag, and after a crisis: no draft of hers is ever offered
        for text in ["I'm so scared right now", "about the blue envelope"] {
            state.apply(await HerMessagesTests.decide(text, settings: state.settings, ledger: state.ledger))
        }
        state.apply(await HerMessagesTests.decide("hello again", settings: state.settings, ledger: state.ledger))
        #expect(!state.held.isEmpty)
        for held in state.held {
            #expect(!HerMessages.offerable(held, now: HerMessagesTests.noon), "\(held.reasons)")
            #expect(state.approve(held: held.id, now: Self.noon) == nil)
        }
        // a draft held with a worried reason is still never offered
        let mixed = HerMessages.Held(contactId: "c-sam", contactName: "Sam Rivera", incoming: "x", draft: "ok",
                                     reasons: [.money, .worried], at: Self.noon)
        #expect(!HerMessages.offerable(mixed, now: HerMessagesTests.noon))
        #expect(state.outbox.isEmpty)
    }

    @Test func aFlaggedPersonsHeldDraftIsNotSent() async {
        var state = Self.state()
        state.apply(await HerMessagesTests.decide("can you venmo me", draft: HerMessagesTests.drafter("Let me check")))
        let id = state.held.first?.id ?? ""
        state.settings.contacts[0].flagged = true  // a later message of theirs flagged
        #expect(state.approve(held: id, now: Self.noon) == nil)
    }

    // MARK: Shortcuts

    @Test func theShortcutsLinkAndItsWordBack() throws {
        let item = Self.item("hi")
        let url = try #require(HerMessages.runLink(for: item))
        let text = url.absoluteString
        #expect(text.hasPrefix("shortcuts://x-callback-url/run-shortcut?name=Amika%20Send"))
        #expect(text.contains("x-success=amika://her-sent/\(item.id)"))
        #expect(!text.contains("hi&") && !text.contains("text="), "the message's words are never in the link")
        #expect(HerMessages.callback(URL(string: "amika://her-sent/\(item.id)")!)! == (item.id, true))
        #expect(HerMessages.callback(URL(string: "amika://her-not-sent/\(item.id)")!)! == (item.id, false))
        #expect(HerMessages.callback(URL(string: "amika://her-sent")!) == nil)
        #expect(HerMessages.callback(URL(string: "amika://settings")!) == nil)
        #expect(HerMessages.callback(URL(string: "https://her-sent/x")!) == nil)

        let payload = try #require(try JSONSerialization.jsonObject(with: Data(HerMessages.payload(item).utf8)) as? [String: String])
        #expect(payload == ["recipient": "+1 (555) 010-0199", "text": "hi", "id": item.id])
        #expect(HerMessages.sendSetupSteps.contains { $0.contains("Next Message to Send (Amika)") })
        #expect(HerMessages.sendSetupSteps.contains { $0.contains("Show When Run") })
    }

    @Test func herLines() {
        #expect(HerMessages.queuedLine(Self.item("hi"), now: Self.noon, calendar: Self.utc) == "Sending to Sam Rivera: \"hi\".")
        #expect(HerMessages.queuedLine(Self.item("hi", due: Self.at(18)), now: Self.noon, calendar: Self.utc)
                == "Okay. I'll text Sam Rivera at 6 PM: \"hi\".")
        #expect(HerMessages.notSentLine(Self.item("hi")).contains("Amika Send"))
        #expect(HerMessages.missedLine(Self.item("hi")).contains("didn't send"))
        // shown while the app is open
        #expect(ForegroundNotifications.shows(identifier: HerMessages.dueId("x"), category: HerMessages.dueCategory, thread: ""))
        #expect(ForegroundNotifications.shows(identifier: HerMessages.heldId("x"), category: HerMessages.heldCategory, thread: ""))
        // the held reply's Send asks for Face ID on a locked iPhone; Dismiss does not open the app
        let held = try? #require(NotificationCatalog.category(HerMessages.heldCategory))
        #expect(held?.actions.first { $0.identifier == HerMessages.sendAction }?.authenticationRequired == true)
        #expect(held?.actions.first { $0.identifier == HerMessages.dismissAction }?.opensApp == false)
        let due = NotificationCatalog.category(HerMessages.dueCategory)
        #expect(due?.actions.map(\.identifier) == [HerMessages.sendDueAction])
    }

    @Test func aSettingsFileFromAnOlderBuildKeepsTheChoices() throws {
        let old = HerMessagesTests.settings()
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any])
        json["sendsForMe"] = nil
        let decoded = try JSONDecoder().decode(HerMessages.Settings.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded == old && !decoded.sendsForMe)
        var state = Self.state()
        state.queue(Self.item())
        #expect(try JSONDecoder().decode(HerMessages.State.self, from: JSONEncoder().encode(state)) == state)
    }
}
