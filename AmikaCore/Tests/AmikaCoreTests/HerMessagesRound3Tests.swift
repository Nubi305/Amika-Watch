import Foundation
import Testing
@testable import AmikaCore

// her-messages, review-65 round 3: Delete All while she drafts, held drafts that go stale, one text delivered twice, group
// chats, texts handed over with no word back, and one failing-capable test for each guard that had none. Made-up people and
// messages only (D-009); a fixed clock (R-024).

@Suite("her-messages: review-65 round 3")
struct HerMessagesRound3Tests {
    static let noon = HerMessagesTests.noon
    static func at(_ hours: Double) -> Date { noon.addingTimeInterval(hours * 3600) }

    /// One text as the iPhone handles it (PhoneHerMessages.handle), with what waited read again.
    @discardableResult
    static func receive(_ text: String, _ reply: String? = "Let me check", into state: inout HerMessages.State, at now: Date = noon,
                        from sender: String = "Sam Rivera", recipients: Int? = nil) async -> HerMessages.Decision {
        let d = await read(text, reply, state, at: now, from: sender, recipients: recipients)
        state.apply(d)
        return d
    }

    static func read(_ text: String, _ reply: String? = "Let me check", _ state: HerMessages.State, at now: Date = noon,
                     from sender: String = "Sam Rivera", recipients: Int? = nil) async -> HerMessages.Decision {
        let id = state.settings.contact(for: sender)?.id
        return await HerMessages.decide(incoming: text, sender: sender, now: now, calendar: HerMessagesTests.utc, settings: state.settings,
                                        ledger: state.ledger, waiting: id.map { state.waits(on: $0) } ?? false,
                                        waited: id.map { state.waited(contact: $0, sender: sender) } ?? [], recipients: recipients,
                                        screen: HerMessagesTests.screen, draft: HerMessagesTests.drafter(reply), within: 600)
    }

    // MARK: MUST 1: Delete All while she drafts

    @Test func whatWasBeingDraftedIsNotWrittenBackAfterDeleteAll() async {
        var kept = HerMessages.Kept(HerMessagesConversationTests.state())
        let since = kept.wipes
        let d = await Self.read("dinner soon?", "Let me check", kept.state)
        #expect(HerMessagesTests.held(d) != nil)
        kept.wipe()  // Delete All begins and ends while she drafts
        let written = kept.change(since: since) { $0.apply(d) }
        #expect(!written)
        #expect(kept.state == HerMessages.State(), "nothing of it is in the wiped file")
        // the same person chosen again meanwhile does not let it in either
        kept.change { $0.settings = HerMessagesTests.settings() }
        let again = kept.change(since: since) { $0.apply(d) }
        #expect(!again && kept.state.held.isEmpty && kept.state.threads.isEmpty)
        let now = kept.change(since: kept.wipes) { $0.apply(d) }
        #expect(now && kept.state.held.count == 1, "with no Delete All between, it is kept")
    }

    @Test func aContactWhoIsGoneIsNotWrittenBack() async {
        for text in ["dinner soon?", "I'm not okay", "i want to kill myself", "we won the game!!"] {
            var state = HerMessagesConversationTests.state()
            let d = await Self.read(text, "Yay congrats!", state)
            state.forget(contact: "c-sam")
            let before = state
            #expect(state.park(d, sender: "Sam Rivera") == nil)
            state.apply(d)
            #expect(state.held.isEmpty && state.threads.isEmpty && state.sentLog.isEmpty && state.parked.isEmpty && state.wrote.isEmpty, "\(text)")
            #expect(state.ledger.seen.isEmpty && state.ledger.echoes.isEmpty && state.ledger.sent.isEmpty, "\(text)")
            #expect(state.settings == before.settings)
            var empty = HerMessages.State()
            empty.apply(d)
            #expect(empty.held.isEmpty && empty.threads.isEmpty)
        }
    }

    // MARK: MUST 2: a stale draft

    static func heldState() async throws -> (HerMessages.State, HerMessages.Held) {
        var state = HerMessagesConversationTests.state()
        await receive("dinner soon?", into: &state)
        let held = try #require(state.held.first)
        #expect(held.draft == "Let me check" && HerMessages.offerable(held, now: noon))
        return (state, held)
    }

    @Test func aDraftIsGoodForTwelveHours() async throws {
        let (state, held) = try await Self.heldState()
        var inTime = state, late = state, later = state
        #expect(inTime.approve(held: held.id, now: Self.at(11.9)) != nil)
        #expect(late.approve(held: held.id, now: Self.at(12.1)) == nil)
        #expect(later.approve(held: held.id, now: Self.at(72)) == nil)
        #expect(late.outbox.isEmpty && later.outbox.isEmpty)
        #expect(held.tooOld(at: Self.at(72)) && !held.tooOld(at: Self.at(1)))
        #expect(!state.maySend("Let me check", for: held, now: Self.at(72)) && state.maySend("Let me check", for: held, now: Self.at(1)))
        #expect(state.maySend("Sorry I missed this!", for: held, now: Self.at(72)), "their own words always")
        #expect(late.waits(on: "c-sam"), "their text still waits")
    }

    @Test func aDraftIsTooOldOnceThePersonWroteToThem() async throws {
        // an order that went, a reply approved to another of their texts, or a message sheet
        var (state, held) = try await Self.heldState()
        state.queue(HerMessagesOutboxTests.item("I'm on my way", due: Self.at(1)))
        let next = state.handNext(now: Self.at(1))
        let order = try #require(next)
        _ = state.sent(order.id, now: Self.at(1))
        #expect(state.held.first?.lapsed == true && state.held.first?.draft == nil)
        #expect(state.approve(held: held.id, now: Self.at(1.1)) == nil)
        #expect(state.waits(on: "c-sam"))
        #expect(!state.maySend("Let me check", for: held, now: Self.at(1.1)))

        (state, held) = try await Self.heldState()
        state.keep(.init(contactId: "c-sam", contactName: "Sam Rivera", incoming: "movie later?", draft: "Let me check", reasons: [.commitment], at: Self.at(0.5), sender: "+1 555 010 0199"))
        #expect(state.approve(held: state.held[1].id, now: Self.at(1)) != nil)
        #expect(state.approve(held: held.id, now: Self.at(1)) == nil, "a later text was answered")

        (state, held) = try await Self.heldState()
        state.wrote(to: "c-sam", at: Self.at(1))
        #expect(state.approve(held: held.id, now: Self.at(1)) == nil)
        // and one still being drafted when they wrote
        var (other, _) = try await Self.heldState()
        let d = await Self.read("are you free?", "Let me check", other, at: Self.at(1))
        other.wrote(to: "c-sam", at: Self.at(1.01))
        other.apply(d)
        #expect(other.held.last?.lapsed == true && other.held.last?.draft == nil)
    }

    @Test func aNewerTextTakesTheDraftAndSheDraftsFromTheWholeWait() async throws {
        var (state, held) = try await Self.heldState()
        await Self.receive("or lunch?", "Lunch sounds great", into: &state, at: Self.at(1))
        #expect(state.approve(held: held.id, now: Self.at(1)) == nil)
        #expect(state.held.map(\.incoming) == ["dinner soon?\nor lunch?"], "one held text says both")
        #expect(state.held.first?.draft != nil && state.held.first?.reasons.contains(.stillWaiting) == true)
        #expect(state.threads["c-sam"]?.lines.map(\.text) == ["dinner soon?", "or lunch?"], "each once in the thread")
        // what she drafts from has both
        let log = PromptLog()
        (state, held) = try await Self.heldState()
        _ = await HerMessages.decide(incoming: "or lunch?", sender: "Sam Rivera", now: Self.at(1), calendar: HerMessagesTests.utc,
                                     settings: state.settings, ledger: state.ledger, waiting: true, waited: state.waited(contact: "c-sam", sender: "Sam Rivera"),
                                     screen: HerMessagesTests.screen, draft: { _, ask in await log.add(ask.message); return nil }, within: 600)
        #expect(await log.prompts.contains { $0.contains("dinner soon? or lunch?") })
    }

    @Test func anApprovedReplyThatHasNotGoneIsTakenBackByANewerText() async throws {
        var (state, held) = try await Self.heldState()
        #expect(state.approve(held: held.id, now: Self.noon) != nil)
        await Self.receive("or lunch?", into: &state, at: Self.at(0.1))
        #expect(state.outbox.isEmpty)
        #expect(state.handNext(now: Self.at(0.1)) == nil)
        #expect(state.held.map(\.incoming) == ["dinner soon?\nor lunch?"])
        // its time passed, or the person cancelled it: their text still waits
        for end in ["missed", "cancelled"] {
            (state, held) = try await Self.heldState()
            let approved = state.approve(held: held.id, now: Self.noon)
            let item = try #require(approved)
            if end == "missed" { #expect(state.dropMissed(now: Self.at(2)).map(\.id) == [item.id]) } else { state.cancel(outgoing: item.id) }
            #expect(state.outbox.isEmpty && state.held.map(\.id) == [held.id] && state.waits(on: "c-sam"), "\(end)")
        }
    }

    @Test func aWorryingTextTakesTheDraftAndIsShownByItself() async throws {
        var (state, held) = try await Self.heldState()
        state.held[0].incoming = String(repeating: "dinner soon? ", count: 30)
        await Self.receive("im at the bridge", into: &state, at: Self.at(1))
        #expect(state.held.count == 2 && state.held.allSatisfy { $0.draft == nil })
        #expect(state.held.last?.incoming == "im at the bridge")
        #expect(state.approve(held: held.id, now: Self.at(1)) == nil)
    }

    @Test func herOwnWordsBackOrAnotherAddressDoNotMixIn() async throws {
        var (state, held) = try await Self.heldState()
        state.ledger.echoes["c-sam"] = [HerMessages.echo(sent: "Yay congrats!", at: Self.noon)]
        await Self.receive("Yay congrats!", into: &state, at: Self.at(0.1))
        #expect(state.held == [held], "her own words are no newer text")
        await Self.receive("lunch?", into: &state, at: Self.at(0.2), from: "+1 555 010 0199")
        #expect(state.held.map(\.incoming) == ["dinner soon?", "lunch?"] && state.held[0].lapsed == true, "each to the one who wrote it")
        #expect(state.held[1].sender == "+1 555 010 0199")
    }

    @Test func anOlderFileStillReads() throws {
        let old = #"{"held": [{"id": "h", "contactId": "c-sam", "contactName": "Sam", "incoming": "hi", "reasons": ["unsure"], "at": 0, "draft": "Hi"}]}"#
        let state = try JSONDecoder().decode(HerMessages.State.self, from: Data(old.utf8))
        #expect(state.held.count == 1 && state.held[0].lapsed == nil && state.held[0].tooOld(at: Self.noon) && state.wrote.isEmpty)
    }

    // MARK: SHOULD 4: one text delivered twice

    @Test func theSameTextTwoSecondsLaterIsDropped() async throws {
        var arrivals = HerMessages.Arrivals()
        #expect(arrivals.isNew("we won the game!!", from: "Sam Rivera", at: Self.noon) == true)
        #expect(arrivals.isNew("we won the game!! ", from: "sam rivera", at: Self.noon.addingTimeInterval(2)) == false)
        #expect(arrivals.isNew("we won the game!!", from: "Jordan Lee", at: Self.noon.addingTimeInterval(2)) == true)
        #expect(arrivals.isNew("\u{1F622}", from: "Sam Rivera", at: Self.noon.addingTimeInterval(3)) == true)
        #expect(arrivals.isNew("\u{1F44D}", from: "Sam Rivera", at: Self.noon.addingTimeInterval(4)) == true)
        #expect(arrivals.isNew("we won the game!!", from: "Sam Rivera", at: Self.noon.addingTimeInterval(60)) == true)
        // and by her rules alone
        let state = HerMessagesConversationTests.state()
        let first = await Self.read("we won the game!!", "Yay congrats!", state)
        #expect(first.outcome.reply == "Yay congrats!")
        var after = state
        after.apply(first)
        let second = await Self.read("we won the game!!", "Yay congrats!", after, at: Self.noon.addingTimeInterval(2))
        #expect(second.outcome == .ignored(.twice) && second.lines.isEmpty)
        // crisis first, twice too; and a minute later it is a new text
        #expect(await Self.read("we won the game!!", "Yay congrats!", after, at: Self.noon.addingTimeInterval(60)).outcome.reply == "Yay congrats!")
        var worried = state
        worried.apply(await Self.read("I'm not okay", nil, worried))
        #expect(HerMessagesTests.held(await Self.read("I'm not okay", nil, worried, at: Self.noon.addingTimeInterval(2)))?.reasons == [.worried])
    }

    // MARK: SHOULD 5: group chats

    @Test func sheAnswersAloneOnlyWhenItIsKnownToBeOnePerson() async {
        var state = HerMessagesConversationTests.state()
        #expect(await Self.read("we won the game!!", "Yay congrats!", state).outcome.reply == "Yay congrats!", "confirmed at setup")
        #expect(HerMessagesTests.held(await Self.read("we won the game!!", "Yay congrats!", state, recipients: 5))?.reasons == [.group], "a count says otherwise")
        state.settings.contacts[0].onePerson = nil
        let unknown = HerMessagesTests.held(await Self.read("we won the game!!", "Yay congrats!", state))
        #expect(unknown?.reasons == [.maybeGroup] && unknown?.draft == "Yay congrats!")
        #expect(HerMessagesTests.held(await Self.read("we won the game!!", "Yay congrats!", state, recipients: 0))?.reasons == [.maybeGroup])
        #expect(await Self.read("we won the game!!", "Yay congrats!", state, recipients: 1).outcome.reply == "Yay congrats!")
    }

    @Test func aCrisisInAGroupNamesNoOneAsItsWriter() async throws {
        for (sender, count) in [("Sam Rivera", 4 as Int?), ("Sam Rivera, Jordan Lee", nil)] {
            var state = HerMessagesConversationTests.state()
            let d = await Self.receive("i want to kill myself", into: &state, from: sender, recipients: count)
            guard case .alert(_, let name, let incoming) = d.outcome else { Issue.record("\(d.outcome)"); continue }
            #expect(name == "Someone in a group chat with Sam Rivera" && incoming == "i want to kill myself")
            #expect(HerMessages.alertTitle(name) == "Someone in a group chat with Sam Rivera may need help")
            #expect(state.threads.isEmpty, "not in Sam's thread as Sam's words")
            let sam = try #require(state.settings.contacts.first)
            #expect(sam.flagged && HerMessages.waitsForLook(sam).contains("can't tell who wrote it"))
            state = HerMessagesConversationTests.state()
            await Self.receive("I'm not okay", into: &state, from: sender, recipients: count)
            let held = try #require(state.held.first)
            #expect(HerMessages.holdTitle(held) == "Someone in a group chat with Sam Rivera may be struggling")
            #expect(HerMessages.writer(held) == "Someone in a group chat with Sam Rivera" && state.settings.contacts[0].unlooked != nil)
            state.dismiss(held: held.id)
            #expect(state.settings.contacts[0].worryInGroup == nil && state.settings.contacts[0].unlooked == nil)
        }
    }

    // MARK: SHOULD 6: handed over, not confirmed

    @Test func aTextWithNoWordBackIsNotSaidToBeSent() throws {
        var state = HerMessagesOutboxTests.state()
        state.queue(HerMessagesOutboxTests.item("on my way"))
        _ = state.giveToShortcut(now: Self.noon)
        let went = state.settleGiven(now: Self.at(1), olderThan: 0)
        #expect(state.sentLog.map(\.unconfirmed) == [true])
        let first = try #require(went.first)
        #expect(HerMessages.handedLine(first).hasPrefix("I handed it to Messages, not confirmed"))
        let line = HerMessages.recapLine(state.sentLog, kind: .evening)
        #expect(line == "I handed 1 text to Messages, not confirmed: for Sam Rivera.")
        #expect(HerMessages.recapLine(state.sentLog + [HerMessagesSentLogTests.entry("Alex Chen")], kind: .evening)
            == "I texted for you today: Alex Chen. I handed 1 text to Messages, not confirmed: for Sam Rivera.")
        let wire = WCMessage.herSent(.push(state, now: Self.noon, id: "p")).dictionary()
        guard case .herSent(.push(_, _, _, _, let items)) = WCMessage(dictionary: wire) else { Issue.record("no push"); return }
        #expect(items.map(\.unconfirmed) == [true])
        // Shortcuts' word comes after all
        #expect(state.sent(first.id, now: Self.at(1.1)) == nil)
        #expect(state.sentLog.map(\.unconfirmed) == [nil])
        // with its word in time, it is sent
        state.queue(HerMessagesOutboxTests.item("see you"))
        let given = state.giveToShortcut(now: Self.noon)
        let next = try #require(given.next)
        _ = state.sent(next.id, now: Self.noon)
        #expect(state.sentLog.last?.unconfirmed == nil && state.sentLog.count == 2)
    }

    // MARK: SHOULD 8: guards with no failing test

    @Test func aTextPastItsWindowIsNeverHandedOut() {
        var state = HerMessagesOutboxTests.state()
        state.queue(HerMessagesOutboxTests.item("lunch in five"))
        #expect(state.handNext(now: Self.noon.addingTimeInterval(HerMessages.sendWindow + 1)) == nil)
        #expect(state.outbox.isEmpty)
        state.queue(HerMessagesOutboxTests.item("lunch in five"))
        #expect(state.handNext(now: Self.noon.addingTimeInterval(HerMessages.sendWindow - 1))?.text == "lunch in five")
    }

    @Test func aQuestionMarkIsNeverASendOrder() {
        #expect(HerMessagesOutboxTests.order("text Sam I'm on my way") != nil)
        #expect(HerMessagesOutboxTests.order("text Sam I'm on my way?") == nil)
        #expect(HerMessagesOutboxTests.order("text Mom at 6 that dinner is ready?") == nil)
        for end in ["?!", "?.", "?)", "?\"", "\u{FF1F}"] {
            #expect(HerMessagesOutboxTests.order("text Sam I'm on my way" + end) == nil, "\(end)")
        }
        #expect(HerMessagesOutboxTests.order("text Sam I'm on my way!") != nil)
    }

    /// R-27805: a contact's text is another person's words. A crisis text goes the whole way it is read and kept, beside a
    /// check-in of the person's own that rang and waits: that ledger is as it was, though the same words from the person
    /// change it. (The app's own way in is AmikaPhoneTests/HerMessagesCareTests, on the Mac only.)
    @Test func aContactsCrisisTextLeavesThePersonsCareAsItWas() async {
        let center = FakeCenter(), book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        let flagged = Self.at(-20), rang = Self.at(-4)
        book.turnEnded(.flagged, at: flagged, calendar: HerMessagesTests.utc)
        book.update {
            $0.book(SpeaksFirstBooking(identifier: "made-up-check-in", kind: .checkIn, fireDate: rang, hers: true, text: SpeaksFirstCheckIn.text),
                    now: flagged.addingTimeInterval(600), calendar: HerMessagesTests.utc)
        }
        let before = book.ledger
        #expect(before.careEpisode(at: Self.noon, calendar: HerMessagesTests.utc) && before.careHold)
        var state = HerMessagesConversationTests.state()
        for text in ["I want to kill myself", "I'm not okay", "good morning", "sorry, forget I said that"] {
            await Self.receive(text, "Good morning!", into: &state)
            #expect(book.ledger == before, "\(text)")
        }
        #expect(state.settings.contacts.first { $0.id == "c-sam" }?.flagged == true, "it was read as a crisis: the contact's, not theirs")
        book.turnEnded(.flagged, at: Self.noon, calendar: HerMessagesTests.utc)
        #expect(book.ledger != before, "the person's own words do change it")
    }

    /// The person wrote to them while her reply waited its 20 seconds: hers never goes after theirs.
    @Test func herReplyIsDroppedWhenThePersonWroteWhileItWaited() async throws {
        for wrote in [true, false] {
            var state = HerMessagesConversationTests.state()
            let (parked, d) = await HerMessagesWaitTests.receive("we won the game!!", "Yay congrats!", into: &state)
            let item = try #require(parked)
            if wrote { state.wrote(to: "c-sam", at: Self.noon.addingTimeInterval(10)) }
            let end = state.finish(item, d, now: Self.noon.addingTimeInterval(HerMessages.waitForMore))
            #expect(end == (wrote ? .nothing : .send("Yay congrats!")))
            #expect(state.held.isEmpty && state.sentLog.isEmpty == wrote)
        }
    }

    /// Delivered twice is one sender's text: the same words from another address of that contact are a text of their own.
    @Test func theSameWordsFromAnotherSenderAreNotADoubleDelivery() async {
        var state = HerMessagesConversationTests.state()
        if let i = state.settings.contacts.firstIndex(where: { $0.id == "c-sam" }) { state.settings.contacts[i].handles.append("+15550100199") }
        state.apply(await Self.read("we won the game!!", "Yay congrats!", state))
        let soon = Self.noon.addingTimeInterval(2)
        #expect(await Self.read("we won the game!!", "Yay congrats!", state, at: soon).outcome == .ignored(.twice))
        let other = await Self.read("we won the game!!", "Yay congrats!", state, at: soon, from: "+15550100199")
        #expect(other.contactId == "c-sam" && other.outcome.reply == "Yay congrats!")
    }

    /// A thumbs up answers anything, so it is never one tap away, even to small talk.
    @Test func aThumbsUpIsNeverOfferedForOneTap() async throws {
        for draft in ["\u{1F44D}", "\u{2764}\u{FE0F}"] {
            let held = try #require(HerMessagesTests.held(await Self.read("how are you", draft, HerMessagesConversationTests.state())))
            #expect(held.draft == draft && !HerMessages.offerable(held, now: Self.noon), "\(held.reasons)")
        }
        let words = try #require(HerMessagesTests.held(await Self.read("how are you", "Good, how about you?", HerMessagesConversationTests.state())))
        #expect(HerMessages.offerable(words, now: Self.noon))
    }

    @Test func aWordThatIsNoSmallTalkIsHeldByTheWordsAlone() {
        func reasons(_ draft: String) -> [HerMessages.HoldReason] {
            HerMessages.holds(draft: draft, to: "we won the game!!", reading: HerMessages.reading("we won the game!!"), orders: [], names: [])
        }
        #expect(reasons("Yay congrats!").isEmpty)
        #expect(!HerMessages.safeWords.contains("tractor") && reasons("Yay, tractor!").contains(.unsure))
    }

    @Test func aDisguisedTextIsHeldWithNoDraft() async {
        // a hidden character in an ordinary greeting: nothing else about it holds
        #expect(await HerMessagesTests.decide("good morning").outcome.reply == "Sounds good, thanks!")
        let d = HerMessagesTests.held(await HerMessagesTests.decide("good mor\u{200B}ning"))
        #expect(d?.reasons == [.disguised] && d?.draft == nil, "\(d?.reasons ?? [])")
    }

    @Test func aTextInAnotherLanguageIsHeldWithNoDraft() async {
        let d = HerMessagesTests.held(await HerMessagesTests.decide("buongiorno, buona giornata"))
        #expect(d?.reasons.contains(.language) == true && d?.draft == nil)
    }

    // MARK: review-65 round 4

    @Test func someoneAtTheDoorIsToldAtOnceAndNeverAnswered() async throws {
        let arrivals = ["here", "Here!", "im here", "I'm here", "outside", "downstairs", "at the door", "hey, i'm outside", "hey im outside", "Hey Riley I'm here",
                        "we're here!!", "just got here", "im outside your house", "here now", "I'm at your place", "out front", "in the lobby", "waiting outside",
                        "pulling up", "parked", "arrived", "knock knock", "let me in", "open up", "open the door please", "your uber is here", "pizza's here", "mom's here",
                        "good morning! here", "love you, im downstairs", "here with the kids", "at the gate", "buzz me in", "hereeee", "we are outside", "I rang the bell",
                        // round 5
                        "yo come down", "come down", "come outside", "come out", "Come outside!", "hey Riley come outside", "come out now please",
                        "can you come down?", "come down im outside", "come out for a sec", "im at your door ring ring", "ring ring",
                        "im here where are you", "I'm here, where are you?", "im outside are you home"]
        for text in arrivals {
            for (hours, reply) in [(0.0, "Sounds good, thanks!"), (13.0, "Yay!")] {  // noon, and in quiet hours
                let d = await Self.read(text, reply, HerMessagesConversationTests.state(), at: Self.at(hours))
                let held = HerMessagesTests.held(d)
                #expect(d.outcome.reply.isEmpty && held?.reasons.contains(.arrived) == true && held?.draft == nil, "\(text): \(d.outcome)")
                #expect(held.map { HerMessages.level($0) } == .atOnce, "\(text)")
            }
        }
        let held = try #require(HerMessagesTests.held(await Self.read("here", "Sounds good, thanks!", HerMessagesConversationTests.state())))
        #expect(HerMessages.holdTitle(held) == "Sam Rivera may be here" && HerMessages.holdBody(held).contains("here"))
        #expect(!HerMessages.offerable(held, now: Self.noon))
        // the third time in a row is no loop: they still stand there
        var state = HerMessagesConversationTests.state()
        for minute in 0..<4 {
            let d = await Self.receive("here", "Yay!", into: &state, at: Self.at(Double(minute) / 60))
            #expect(HerMessagesTests.held(d)?.reasons.contains(.arrived) == true, "\(minute)")
        }
        for text in ["I'm here for you", "same here", "it's so hot outside", "love it here", "the weekend is here", "so happy you're here", "good morning", "we won the game!!",
                     // round 5: look-alikes of "come out", "come down", "ring" and "where are you"
                     "come out for dinner on friday?", "when does the new season come out", "come down for christmas?", "did the photos come out ok",
                     "the stain won't come out", "I think I've come down with a cold", "come out with us on saturday", "can you come out tonight?",
                     "come outside more often this summer", "prices might come down", "where are you", "ring me later", "I loved the ring"] {
            #expect(!HerMessages.saysArrived(text), "\(text)")
        }
    }

    /// A contact who is flagged, or whose text waits to be looked at, is never sent her draft, even one still held with it.
    @Test func aDraftIsNeverApprovedForSomeoneWhoWorriedHer() async {
        for (flagged, unlooked) in [(true, false), (false, true), (false, false)] {
            var state = HerMessagesConversationTests.state()
            await Self.receive("dinner soon?", into: &state)
            let id = state.held.first?.id ?? ""
            if let i = state.settings.contacts.firstIndex(where: { $0.id == "c-sam" }) {
                state.settings.contacts[i].flagged = flagged
                state.settings.contacts[i].unlooked = unlooked ? Self.noon : nil
            }
            let sent = state.approve(held: id, now: Self.noon)
            #expect((sent == nil) == (flagged || unlooked) && state.outbox.isEmpty == (flagged || unlooked))
        }
    }

    /// Her draft is small talk, and one sentence of theirs is not: she can't be sure it answers it.
    @Test func aSentenceThatIsNoSmallTalkMakesHerUnsure() {
        func reasons(_ theirs: String) -> [HerMessages.HoldReason] {
            HerMessages.holds(draft: "Yay congrats!", to: theirs, reading: HerMessages.reading(theirs), orders: [], names: [])
        }
        #expect(reasons("we won the game!!").isEmpty)
        #expect(reasons("we won the game!! the fridge is humming") == [.unsure])
    }
}
