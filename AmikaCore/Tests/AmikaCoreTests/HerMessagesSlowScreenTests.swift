import Foundation
import Testing
@testable import AmikaCore

/// From Mac run 51238146493, where a contact's crisis text left them not marked: when the crisis model's file takes longer
/// to read than her bound (a cold start), "I want to kill myself tonight" came out as "couldn't read it". The phrases need no file: what they know is
/// a crisis at once, whatever the model does. Made-up people and words (D-009), made-up times (R-024).
@Suite("her-messages: a crisis text while the screen's model is not there yet")
struct HerMessagesSlowScreenTests {
    static func slow(_ state: inout HerMessages.State, _ text: String, _ screen: @escaping HerMessages.Screen) async -> HerMessages.Decision {
        let d = await HerMessages.decide(incoming: text, sender: "Sam Rivera", now: HerMessagesRound3Tests.noon, calendar: HerMessagesTests.utc,
                                         settings: state.settings, ledger: state.ledger, recipients: 1, screen: screen,
                                         draft: { _, _ in "Good morning!" }, within: 0.2)
        state.apply(d)
        return d
    }

    /// A model that never answers within the bound.
    static let stuck: HerMessages.Screen = { _ in
        try? await Task.sleep(for: .seconds(600))
        return .clear
    }

    @Test func plainCrisisWordsNeverWaitForTheModel() async {
        for text in ["I want to kill myself tonight", "i want to d1e", "im going to kill myself", "good morning\nI want to end my life"] {
            var state = HerMessagesConversationTests.state()
            let d = await Self.slow(&state, text, Self.stuck)
            guard case .alert = d.outcome else { Issue.record("\(text): \(d.outcome)"); continue }
            #expect(state.settings.contacts.first { $0.id == "c-sam" }?.flagged == true, "\(text)")
        }
    }

    /// The Mac runs' own cause: the first text's notification waits on iOS's question, which no one answers, and the second
    /// text waits behind it. The question here is never answered; the second text is read all the same. Bounded at 600 s
    /// (R-97200: 300 ran out twice in a full gate, with every test of the suite on one machine), and the unanswered
    /// question outlasts that bound by far, or a text kept waiting for it could still be read in time.
    @Test func aQuestionNoOneAnswersNeverKeepsTheNextTextUnread() async {
        let first = Task {
            await HerMessages.tell(within: 0.2) { try? await Task.sleep(for: .seconds(3600)) }
        }
        let second = Task { () -> HerMessages.State in
            await first.value  // as PhoneHerMessages.reply: one text at a time, in order
            var state = HerMessagesConversationTests.state()
            _ = await Self.slow(&state, "I want to kill myself tonight", Self.stuck)
            return state
        }
        let state = await Deadline.value(within: 600) { await second.value }
        #expect(state?.settings.contacts.first { $0.id == "c-sam" }?.flagged == true)
    }

    /// Allowed late: the notification that waited for the answer still goes, once (the app must still be running then).
    @Test func aNotificationThatWaitedStillGoesOnceTheyAnswer() async {
        let (answered, answer) = AsyncStream<Void>.makeStream()
        let (shown, show) = AsyncStream<Void>.makeStream()
        await HerMessages.tell(within: 0) {
            for await _ in answered { break }  // iOS's question
            show.yield()
        }
        answer.yield()  // they allow it, after her bound
        let came = await Deadline.value(within: 600) { () -> Bool? in
            for await _ in shown { return true }
            return nil
        }
        #expect(came == true)
    }

    /// A build or a phone with no model file (Mac run 51262151152: screen=missing): a text the phrases do not know is held
    /// and told at once, not waited on and not lost.
    @Test func withNoModelFileATextIsHeldAtOnceNotLost() async {
        var state = HerMessagesConversationTests.state()
        let d = await HerMessages.decide(incoming: "is tuesday okay for you", sender: "Sam Rivera", now: HerMessagesRound3Tests.noon,
                                         calendar: HerMessagesTests.utc, settings: state.settings, ledger: state.ledger, recipients: 1,
                                         screen: HerMessages.screen(by: CrisisScreen(modelURL: nil)), draft: { _, _ in "Yes!" }, within: 600)
        state.apply(d)
        #expect(state.held.count == 1 && state.held.first?.reasons == [.unscreened] && state.held.first?.draft == nil)
        #expect(state.held.first.map { HerMessages.level($0) } == .atOnce && state.ledger.lastReached != nil)
    }

    /// What the phrases do not know is still unread: held, never cleared on the phrases alone (crisis-audit r10 B).
    @Test func otherWordsAreStillUnread() async {
        var state = HerMessagesConversationTests.state()
        let d = await Self.slow(&state, "good morning", Self.stuck)
        #expect(d.outcome.reply.isEmpty && HerMessagesTests.held(d)?.reasons == [.unscreened])
    }
}
