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

    /// What the phrases do not know is still unread: held, never cleared on the phrases alone (crisis-audit r10 B).
    @Test func otherWordsAreStillUnread() async {
        var state = HerMessagesConversationTests.state()
        let d = await Self.slow(&state, "good morning", Self.stuck)
        #expect(d.outcome.reply.isEmpty && HerMessagesTests.held(d)?.reasons == [.unscreened])
    }
}
