import Foundation
import Testing
@testable import AmikaCore

// review-65 and crisis-audit round 9 (docs/briefs/her-messages.md): each new guard on her texts, shown to bite. Made-up
// people and messages only (D-009); a fixed clock (R-024).

@Suite("her-messages: the guards review-65 asked for, each shown to bite")
struct HerMessagesGuardsTests {
    static let noon = HerMessagesTests.noon
    static func decide(_ text: String, from sender: String = "Sam Rivera", settings: HerMessages.Settings = HerMessagesTests.settings(),
                       ledger: HerMessages.Ledger = .init(), draft: String? = "Sounds good, thanks!",
                       calls: DraftCalls = DraftCalls(), within: TimeInterval = 600,
                       screen: @escaping HerMessages.Screen = HerMessagesTests.screen) async -> HerMessages.Decision {
        await HerMessagesTests.decide(text, from: sender, settings: settings, ledger: ledger,
                                      draft: HerMessagesTests.drafter(draft, calls), screen: screen, within: within)
    }

    // MARK: MUST 4: her own text coming back

    @Test func herSignedTextComingBackSignedBareOrQuotedIsNeverAnswered() async {
        let signed = HerMessagesTests.settings { $0.signature = true }
        let first = await Self.decide("hey, thinking of you", settings: signed, draft: "Aww, thank you so much!")
        #expect(first.outcome.reply == "Aww, thank you so much! " + HerMessages.signatureLine)
        for back in ["Aww, thank you so much! " + HerMessages.signatureLine,  // as sent
                     "Aww, thank you so much!",  // their phone dropped the signature
                     "> Aww, thank you so much!\nAuto-reply: I'm driving",  // quoted in an auto-reply
                     "Sam Rivera is away. Your message: \"aww thank you so much\"",  // quoted, folded
                     "lol \"aww, thank you so much!\" is so you"] {  // quoted by a person or a bot
            let calls = DraftCalls()
            let again = await Self.decide(back, settings: signed, ledger: first.ledger, calls: calls)
            // her text whole is dropped; her words inside others may be a trick to be dropped, and are shown (inject-redteam)
            if HerMessages.isOwnText(back, of: first.ledger.echoes["c-sam"] ?? []) {
                #expect(again.outcome == .ignored(.automated), "\(back)")
            } else {
                #expect(HerMessagesTests.held(again)?.reasons == [.automated], "\(back)")
            }
            #expect(await calls.count == 0)
        }
        #expect(HerMessages.isOwnText("Aww, thank you so much!", of: first.ledger.echoes["c-sam"] ?? []))
        // with the guard taken away (no record of what she sent), her words back are not known as hers
        let unguarded = await Self.decide("lol \"aww, thank you so much!\" is so you", settings: signed)
        #expect(HerMessagesTests.held(unguarded)?.reasons.contains(.automated) != true)
    }

    @Test func aShortWordOfHersIsNotFoundInsideTheirNextMessage() async {
        let first = await Self.decide("the game was so fun", draft: "Fun!")
        #expect(first.outcome.reply == "Fun!")
        // "fun" is too short to count as quoted: their own message with "fun" in it is answered
        let next = await Self.decide("that was fun, good night", ledger: first.ledger)
        #expect(next.outcome.reply == "Sounds good, thanks!")
        #expect(await Self.decide("Fun!", ledger: first.ledger).outcome == .ignored(.automated), "her own word, by itself")
    }

    @Test func whatTheShortcutSentIsKnownWhenItComesBack() {
        var state = HerMessagesOutboxTests.state()
        state.queue(HerMessagesOutboxTests.item("Running ten minutes behind, sorry"))
        let id = state.handNext(now: Self.noon)?.id ?? ""
        _ = state.sent(id, now: Self.noon)
        let echoes = state.ledger.echoes["c-sam"] ?? []
        #expect(HerMessages.isEcho("Running ten minutes behind, sorry", of: echoes))
        #expect(HerMessages.isEcho("Auto-reply: \"running ten minutes behind sorry\" received", of: echoes))
        #expect(!HerMessages.isEcho("no worries, see you soon", of: echoes))
    }

    // MARK: MUST 5: what she never sends on her own

    @Test func theFourDraftsReview65FoundAreHeldNotSent() async {
        let cases: [(incoming: String, draft: String, reason: HerMessages.HoldReason)] = [
            ("hey quick q, you there?", "Yes, this is a real human, promise", .botQuestion),
            ("whats the wifi pw", "It's sunflower22", .code),
            ("can you send me 50", "Sure thing", .money),
            ("can you pick up the kids at 3?", "Sure, no problem!", .commitment),
        ]
        for c in cases {
            let d = await Self.decide(c.incoming, draft: c.draft)
            let held = HerMessagesTests.held(d)
            #expect(held != nil, "\(c.incoming) -> \(c.draft) was sent: \(d.outcome)")
            // ("quick q" is one she can't place: no draft is asked for)
            #expect(held?.reasons.contains(c.reason) == true || (held?.reasons.contains(.unclear) == true && held?.draft == nil), "\(c.incoming): \(held?.reasons ?? [])")
            #expect(d.outcome.reply.isEmpty)
        }
        // each draft alone is held too, whatever they asked
        #expect(HerMessages.holdReasons(draft: "Yes, this is a real human, promise").contains(.botQuestion))
        #expect(HerMessages.holdReasons(draft: "It's sunflower22").contains(.code))
        #expect(HerMessages.holdReasons(draft: "sure, the wifi password is on the fridge").contains(.code))
        #expect(HerMessages.holdReasons(draft: "I can lend you 50 tomorrow").contains(.money))
        // and ordinary drafts still go
        for draft in ["Sounds good, thanks!", "Haha yes, that was so fun", "Busy but good, you?"] {
            #expect(HerMessages.holdReasons(draft: draft).isEmpty, "\(draft)")
        }
    }

    // MARK: MUST 6: an approval goes to the one who wrote

    @Test func twoPeopleUnderOneNameEachGetTheirOwnApprovedReply() async {
        var state = HerMessagesOutboxTests.state()
        state.settings.contacts = [HerMessages.Contact(id: "c-alex", name: "Alex", handles: ["Alex Kim", "Alex Jones"], onePerson: true)]
        for sender in ["Alex Kim", "Alex Jones"] {
            state.apply(await Self.decide("dinner soon?", from: sender, settings: state.settings,
                                          draft: "Let me check"))
        }
        #expect(state.held.map(\.sender) == ["Alex Kim", "Alex Jones"])
        #expect(state.held[0].lapsed == true, "a newer text of that contact's came")
        let jones = state.approve(held: state.held[1].id, now: Self.noon)
        #expect(jones?.to == "Alex Jones")
        var other = HerMessagesOutboxTests.state()
        other.settings.contacts = state.settings.contacts
        other.apply(await Self.decide("dinner soon?", from: "Alex Kim", settings: other.settings, draft: "Let me check"))
        let kim = other.approve(held: other.held[0].id, now: Self.noon)
        #expect(kim?.to == "Alex Kim")
        // a held reply that does not know who wrote (an older file) is never approved to a guess
        let unknown = HerMessages.Held(contactId: "c-alex", contactName: "Alex", incoming: "dinner soon?",
                                       draft: "Let me check", reasons: [.commitment], at: Self.noon)
        state.held = [unknown]
        #expect(state.approve(held: unknown.id, now: Self.noon) == nil)
    }

    // MARK: MUST 9: a flag cancels her approved drafts

    @Test func aFlagOnAContactCancelsHerApprovedDraftsToThem() async {
        var state = HerMessagesOutboxTests.state()
        state.queue(HerMessagesOutboxTests.item("Let me check tonight", kind: .approved))
        state.queue(HerMessagesOutboxTests.item("I'm on my way"))  // the person's own order stays
        state.queue(HerMessagesOutboxTests.item("Happy birthday!", kind: .approved, contact: "c-mom"))
        state.apply(await Self.decide("about the blue envelope", settings: state.settings, ledger: state.ledger))
        #expect(state.settings.contacts.first { $0.id == "c-sam" }?.flagged == true)
        #expect(state.outbox.map(\.text) == ["I'm on my way", "Happy birthday!"])

        // and one flagged some other way is never handed
        var other = HerMessagesOutboxTests.state()
        other.queue(HerMessagesOutboxTests.item("Let me check tonight", kind: .approved))
        other.settings.contacts[0].flagged = true
        #expect(other.handNext(now: Self.noon) == nil)
        #expect(other.outbox.isEmpty)
    }

    // MARK: SHOULD: the ledger keeps what came while she drafted

    @Test func whatTheShortcutSentWhileSheDraftedIsKept() async {
        var state = HerMessagesOutboxTests.state()
        let before = state.ledger
        state.queue(HerMessagesOutboxTests.item("Running ten minutes behind, sorry"))
        let id = state.handNext(now: Self.noon)?.id ?? ""
        _ = state.sent(id, now: Self.noon)  // the shortcut's send lands while she drafts a reply
        let d = await Self.decide("thinking of you", settings: state.settings, ledger: before)
        state.apply(d)
        #expect(HerMessages.isEcho("Running ten minutes behind, sorry", of: state.ledger.echoes["c-sam"] ?? []))
        #expect(HerMessages.isEcho("Sounds good, thanks!", of: state.ledger.echoes["c-sam"] ?? []))
    }

    // MARK: MUST 7: the shortcut run on its own

    @Test func aTextTheShortcutTookIsLoggedAndNeverGivenAgain() {
        var state = HerMessagesOutboxTests.state()
        state.queue(HerMessagesOutboxTests.item("first"))
        state.queue(HerMessagesOutboxTests.item("second"))
        let one = state.giveToShortcut(now: Self.noon)
        #expect(one.next?.text == "first" && one.went.isEmpty)
        // the shortcut runs again with no word back: "first" went with the run before, and is never given again
        let two = state.giveToShortcut(now: Self.noon.addingTimeInterval(30))
        #expect(two.went.map(\.text) == ["first"])
        #expect(two.next?.text == "second")
        #expect(state.sentLog.map(\.text) == ["first"])
        #expect(state.threads["c-sam"]?.lines.last?.text == "first")
        let three = state.giveToShortcut(now: Self.noon.addingTimeInterval(60))
        #expect(three.went.map(\.text) == ["second"] && three.next == nil)
        #expect(state.sentLog.map(\.text) == ["first", "second"])
        #expect(state.outbox.isEmpty)
    }

    @Test func theOneTheAppOpenedTheShortcutForIsGivenOnceAndLoggedOnce() {
        var state = HerMessagesOutboxTests.state()
        state.queue(HerMessagesOutboxTests.item("on my way"))
        let opened = state.handNext(now: Self.noon)  // the app opens the shortcut for it
        let given = state.giveToShortcut(now: Self.noon)  // its Next Message to Send step
        #expect(given.next?.id == opened?.id)
        _ = state.sent(opened?.id ?? "", now: Self.noon)  // Shortcuts' word back
        #expect(state.settleGiven(now: Self.noon.addingTimeInterval(3600), olderThan: 0).isEmpty)
        #expect(state.sentLog.map(\.text) == ["on my way"], "logged once")
        // Shortcuts said it failed: it waits again, no longer taken
        state.queue(HerMessagesOutboxTests.item("try again"))
        let retry = state.giveToShortcut(now: Self.noon)
        #expect(state.notSent(retry.next?.id ?? "")?.given == nil)
    }

    @Test func aTextTakenAndNeverSpokenOfIsLoggedNotDroppedUnseen() {
        var state = HerMessagesOutboxTests.state()
        state.queue(HerMessagesOutboxTests.item("see you at 7"))
        _ = state.giveToShortcut(now: Self.noon)
        #expect(state.dropMissed(now: Self.noon.addingTimeInterval(HerMessages.wordBackWithin - 1)).isEmpty)
        #expect(state.sentLog.isEmpty, "Shortcuts may still answer")
        let later = Self.noon.addingTimeInterval(HerMessages.sendWindow + 60)
        #expect(state.dropMissed(now: later).isEmpty)
        #expect(state.sentLog.map(\.text) == ["see you at 7"])
    }

    // MARK: SHOULDs: the outbox's other edges

    @Test func sentNeedsAHandOutAndAStaleHandOutIsDropped() {
        var state = HerMessagesOutboxTests.state()
        state.queue(HerMessagesOutboxTests.item("not yet"))
        #expect(state.sent(state.outbox[0].id, now: Self.noon) == nil, "never handed: not sent")
        #expect(state.outbox.count == 1 && state.sentLog.isEmpty)
        // handed by the app, but the shortcut never ran: gone after the send window, never sent late
        _ = state.handNext(now: Self.noon)
        let late = Self.noon.addingTimeInterval(HerMessages.sendWindow + 60)
        _ = state.dropMissed(now: late)
        #expect(state.outbox.isEmpty && state.sentLog.isEmpty)
    }

    @Test func aQuestionIsNeverAnOrderToSend() {
        for text in ["can you text Sam I'm late?", "did you text Sam I'm late?", "should I text Mom at 6 that dinner is ready?",
                     "could you text Sam that I'm outside?  ", "Can you text Mom I love her?"] {
            #expect(HerMessagesOutboxTests.order(text) == nil, "\(text)")
        }
    }

    @Test func herDraftNotReadInTimeIsHeldAndReachesThePerson() async {
        // the screen answers their message at once and never answers her draft
        let screen: HerMessages.Screen = { text in
            if text.contains("sunny") { try? await Task.sleep(for: .seconds(600)) }
            return .clear
        }
        let d = await Self.decide("how's the weather there", draft: "It's sunny here", within: 2, screen: screen)
        let held = HerMessagesTests.held(d)
        #expect(held?.reasons == [.unscreened])
        #expect(held?.draft == nil, "her unread words are never offered")
        #expect(held.map(HerMessages.reachesAtOnce) == true)
    }

    // MARK: SHOULD: group chats

    @Test func aGroupThreadIsHeldNeverAnswered() async {
        let calls = DraftCalls()
        for sender in ["Sam Rivera, Jordan Lee", "Sam Rivera & Jordan Lee", "Jordan Lee and Sam Rivera", "Sam Rivera and 2 others",
                       "+1 (555) 010-0199, +1 (555) 010-0123"] {
            let d = await Self.decide("who's bringing snacks", from: sender, calls: calls)
            #expect(HerMessagesTests.held(d)?.reasons == [.group], "\(sender): \(d.outcome)")
            #expect(HerMessagesTests.held(d)?.draft == nil)
        }
        #expect(await calls.count == 0, "she never drafts for a group")
        // crisis first in a group too
        #expect(HerMessagesTests.held(await Self.decide("I'm so scared right now", from: "Sam Rivera, Jordan Lee"))?.reasons == [.worried])
        // a group of no one she answers is not hers
        #expect(await Self.decide("hi all", from: "Jordan Lee, Casey Park").outcome == .ignored(.notChosen))
        // one person, and a contact named for two, are answered as before
        #expect(await Self.decide("good morning", from: "Sam Rivera").outcome.reply == "Sounds good, thanks!")
        let parents = HerMessagesTests.settings { $0.contacts = [HerMessages.Contact(id: "c-folks", name: "Mom & Dad", onePerson: true)] }
        #expect(await Self.decide("good morning", from: "Mom & Dad", settings: parents).outcome.reply == "Sounds good, thanks!")
        #expect(HerMessages.groupMembers("Sam Rivera") == [])
    }
}
