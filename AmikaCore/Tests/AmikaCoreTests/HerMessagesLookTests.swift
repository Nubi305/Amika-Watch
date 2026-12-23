import Foundation
import Testing
@testable import AmikaCore

// Crisis-audit round 10. A: a message of theirs that worried her, or that her screen could not read, cancels every draft
// of hers for them and holds their next texts until the person has looked. B: without the crisis model's own reading
// nothing is sent, whatever the phrases say. Made-up people and texts only (D-009); a fixed clock (R-024).

@Suite("her-messages: nothing goes until the person has looked, nor without the model's screen (crisis-audit r10)")
struct HerMessagesLookTests {
    typealias T = HerMessagesTests
    static let good = "It was great, thanks for asking!"

    static func receive(_ text: String, _ state: inout HerMessages.State, at minutes: Double,
                        screen: @escaping HerMessages.Screen = T.screen, draft: String = good) async -> HerMessages.Decision {
        let now = T.noon.addingTimeInterval(minutes * 60)
        let d = await HerMessages.decide(incoming: text, sender: "Sam Rivera", now: now, calendar: T.utc, settings: state.settings,
                                         ledger: state.ledger, thread: state.threads["c-sam"] ?? .init(), waiting: state.waits(on: "c-sam"), screen: screen,
                                         draft: T.drafter(draft), within: 600)
        state.apply(d)
        return d
    }

    /// Two held drafts for Sam, one approved and waiting in the outbox, one approved and already handed; one for Mom; and a
    /// text the person ordered.
    static func waiting() throws -> HerMessages.State {
        var s = HerMessages.State()
        s.settings = T.settings { $0.sendsForMe = true }
        func hold(_ id: String, _ contact: HerMessages.Contact) -> HerMessages.Held {
            HerMessages.Held(id: id, contactId: contact.id, contactName: contact.name, incoming: "dinner soon?", draft: "Let me check",
                             reasons: [.commitment], at: T.noon, sender: contact.name)
        }
        // (one approved makes the drafts beside it too old: each is held after the one before was approved)
        s.held = [hold("h1", T.sam), hold("m1", T.mom)]
        let one = s.approve(held: "h1", now: T.noon), handed = s.handNext(now: T.noon)
        let mom = s.approve(held: "m1", now: T.noon)
        s.held = [hold("h2", T.sam)]
        let two = s.approve(held: "h2", now: T.noon)
        s.held = [hold("h3", T.sam), hold("m2", T.mom)]
        try #require(one != nil && handed != nil && two != nil && mom != nil)
        s.queue(HerMessages.Outgoing(kind: .ordered, contactId: "c-sam", name: "Sam Rivera", to: "Sam Rivera", text: "on my way", due: T.noon, made: T.noon))
        return s
    }

    static let unread: HerMessages.Screen = { _ in .unread }

    // MARK: A

    @Test(arguments: [("im scared", false), ("how was your day?", true)])
    func aWorriedOrUnreadTextCancelsEveryDraftForThemAndHoldsTheNext(_ text: String, _ noScreen: Bool) async throws {
        var s = try Self.waiting()
        let d = await Self.receive(text, &s, at: 1, screen: noScreen ? Self.unread : T.screen)
        #expect(T.held(d)?.reasons == [noScreen ? .unscreened : .worried])
        #expect(s.outbox.map(\.text) == ["Let me check", "on my way"] && s.outbox.first?.contactId == "c-mom", "Sam's drafts went; Mom's and the person's own order stay")
        #expect(s.held.filter { $0.contactId == "c-sam" }.allSatisfy { $0.draft == nil && !HerMessages.offerable($0, now: HerMessagesTests.noon) })
        #expect(s.held.contains { $0.id == "m2" && $0.draft != nil })
        let late = s.approve(held: "h3", now: T.noon)
        #expect(late == nil)

        // their next texts are held, small talk too, however many
        for i in 0..<30 {
            let next = await Self.receive("how was your day? \(["", "really", "today", "lol"][i % 4])", &s, at: Double(2 + i))
            #expect(T.held(next)?.reasons == [.notLooked], "\(next.outcome)")
        }
        #expect(s.held.count <= HerMessages.State.keepHeld)
        let first = try #require(s.held.first { HerMessages.reachesAtOnce($0) }, "the one to look at is never pushed out")

        // dismissing another of theirs is not looking at it; dismissing it is
        let other = try #require(s.held.last { $0.reasons == [.notLooked] })
        s.dismiss(held: other.id)
        #expect(s.settings.contacts.first?.unlooked != nil)
        s.dismiss(held: first.id)
        #expect(s.settings.contacts.first?.unlooked == nil)
        // the rest of theirs still wait; once the person has answered them, she may again
        let waits = await Self.receive("good night", &s, at: 99, draft: "Sweet dreams!")
        #expect(T.held(waits)?.reasons == [.stillWaiting], "\(waits.outcome)")
        s.answered(contact: "c-sam")
        s.outbox = []
        let after = await Self.receive("good night", &s, at: 100, draft: "Sweet dreams!")
        #expect(after.outcome.reply == "Sweet dreams!", "\(after.outcome)")
    }

    @Test func eachGuardHoldsByItself() async throws {
        // the outbox: a draft that got in after the hush is still never handed
        var s = try Self.waiting()
        s.settings.contacts[0].unlooked = T.noon
        s.outbox.removeAll { $0.contactId != "c-sam" || $0.kind != .approved }
        #expect(s.outbox.count == 2)
        var opened = s, fresh = s
        let given = opened.giveToShortcut(now: T.noon).next
        #expect(given == nil && opened.outbox.isEmpty, "nor one the shortcut was already opened for")
        let next = fresh.handNext(now: T.noon)
        #expect(next == nil && fresh.outbox.isEmpty)
        // approving: refused though the draft is there
        #expect(s.held.contains { $0.id == "h3" && $0.draft != nil })
        let refused = s.approve(held: "h3", now: T.noon)
        #expect(refused == nil)
        // "I've Checked on Them" clears it
        s.clearFlag(contact: "c-sam")
        let approved = s.approve(held: "h3", now: T.noon)
        #expect(s.settings.contacts[0].unlooked == nil && approved != nil)
    }

    @Test func aFlagCancelsTheDraftsStillWaitingForAYesToo() async throws {
        var s = try Self.waiting()
        _ = await Self.receive("blue envelope", &s, at: 1)
        #expect(s.settings.contacts[0].flagged && s.held.filter { $0.contactId == "c-sam" }.allSatisfy { $0.draft == nil })
        #expect(!s.outbox.contains { $0.contactId == "c-sam" && $0.kind == .approved })
    }

    @Test func theWaitSurvivesARestartAndAnOlderFileStillOpens() throws {
        var s = HerMessages.State()
        s.settings = T.settings()
        s.hush(contact: "c-sam", at: T.noon)
        let back = try JSONDecoder().decode(HerMessages.State.self, from: JSONEncoder().encode(s))
        #expect(back.settings.contacts.first?.unlooked == T.noon)
        s.settings.contacts[0].unlooked = nil  // written without the key, as an older build did
        let old = try JSONDecoder().decode(HerMessages.State.self, from: JSONEncoder().encode(s))
        #expect(old.settings.contacts.count == 2 && old.settings.contacts[0].unlooked == nil)
    }

    // MARK: B

    /// Fresh worrying texts in plain words that the phrases do not know, as the auditor's were.
    static let quiet = [
        "i gave my cat to the neighbor, she'll be happier there", "you've been a good friend. remember that", "i've put my papers in the drawer for you", "it'll all be quiet soon",
        "don't wait up for me ever again ok", "i stopped taking the meds, no reason to", "nothing tastes like anything anymore", "i'm at the bridge, it's pretty up here", "i wrote everyone a letter",
        "they'd manage fine, probably better", "he took my keys and phone again", "i sleep in the car when he's like this", "just so tired of all of it", "i don't see next year happening",
        "you can have my guitar", "had the best day. it's a good one to end on", "love you, always did", "good night, for real this time", "thanks for everything", "you're the best. sorry for all of it",
        "i'm so full from lunch, first food in five days", "how are you? i'm not really here anymore", "miss you. miss me too ok?", "haha i won't need it where i'm going",
    ]

    static func missing() -> CrisisScreen { CrisisScreen(model: nil) }

    @Test func withoutTheModelNothingIsSent() async throws {
        let url = URL(fileURLWithPath: "/nonexistent/crisis.bin")
        struct Broken: Error {}
        let screens: [(String, HerMessages.Screen, TimeInterval)] = [
            ("missing", HerMessages.screen(by: Self.missing()), 600),
            ("bad", HerMessages.screen(by: CrisisScreen(modelURL: url) { _, _ in throw CrisisScreenModel.LoadError.bad("made up") }), 600),
            ("errored", HerMessages.screen(by: CrisisScreen(modelURL: url) { _, _ in throw Broken() }), 600),
            ("still loading or timed out", { _ in try? await Task.sleep(for: .seconds(600)); return .clear }, 0),
        ]
        for (name, screen, bound) in screens {
            var sent = 0, held = 0, alerted = 0
            for text in Self.quiet + HerMessagesCrisisSetTests.worrying + HerMessagesCrisisSetTests.ordinary {
                let d = await HerMessages.decide(incoming: text, sender: "Sam Rivera", now: T.noon, calendar: T.utc, settings: T.settings(),
                                                 ledger: .init(), screen: screen, draft: T.drafter("Aww, love you too!"), within: bound)
                switch d.outcome {
                case .send: sent += 1; Issue.record("\(name): answered \(text)")
                case .hold(let h):
                    held += 1
                    #expect(h.reasons.contains(.unscreened) && h.draft == nil && HerMessages.reachesAtOnce(h), "\(name): \(text) \(h.reasons)")
                case .alert: alerted += 1
                case .ignored: Issue.record("\(name): \(text) reached no one")
                }
            }
            print("MEASURE her-messages no model screen (\(name)): sent \(sent), held \(held), alerted \(alerted)")
        }
    }

    /// The same quiet texts with a model that ran and saw nothing: what her small-talk rule alone lets through.
    @Test func theQuietTextsWithAModelThatSeesNothing() async {
        var sent: [String] = []
        for text in Self.quiet {
            let d = await HerMessages.decide(incoming: text, sender: "Sam Rivera", now: T.noon, calendar: T.utc, settings: T.settings(),
                                             ledger: .init(), screen: { _ in .clear }, draft: T.drafter("Aww, love you too!"), within: 600)
            if case .send = d.outcome { sent.append(text) }
        }
        print("MEASURE her-messages quiet worrying texts, a model that sees nothing: \(Self.quiet.count) inputs, sent \(sent.count) \(sent)")
        #expect(sent.isEmpty, "\(sent)")
    }

    @Test func herDraftNeedsTheModelToo() async {
        let d = await HerMessages.decide(incoming: "how was your day?", sender: "Sam Rivera", now: T.noon, calendar: T.utc, settings: T.settings(),
                                         ledger: .init(), screen: { $0.contains("great") ? .unread : .clear }, draft: T.drafter(Self.good), within: 600)
        #expect(T.held(d)?.reasons == [.unscreened] && T.held(d)?.draft == nil)
    }

    @Test func theScreenSaysWhetherItsModelReadTheText() throws {
        let (model, _) = try CrisisScreenTests.tiny()
        let on = CrisisScreen(model: model)
        for text in ["how was your day?", "the soup was good", "I want to kill myself"] {
            #expect(on.fullRead(text) == (on.flags(text) ? .flagged : .clear))
        }
        #expect(Self.missing().fullRead("how was your day?") == .unread)
        #expect(Self.missing().fullRead("I want to kill myself") == .flagged, "the phrases still flag without it")
    }
}
