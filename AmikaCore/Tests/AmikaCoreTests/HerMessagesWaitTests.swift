import Foundation
import Testing
@testable import AmikaCore

// her-messages, inject-redteam round 2: the short wait before a reply goes by itself (HerMessagesWait). Made-up people and
// messages only (D-009); a fixed clock (R-024), no real waiting (R-97200): the app sleeps, the state decides.

@Suite("her-messages: the wait before she sends (inject-redteam round 2)")
struct HerMessagesWaitTests {
    static let noon = HerMessagesTests.noon

    /// One message as the iPhone handles it: what was parked is taken along, and a reply starts its wait.
    static func receive(_ text: String, _ reply: String?, into state: inout HerMessages.State, after seconds: TimeInterval = 0,
                        from sender: String = "Sam Rivera") async -> (HerMessages.Parked?, HerMessages.Decision) {
        let contact = state.settings.contact(for: sender)?.id
        let before = contact.flatMap { state.takeParked(contact: $0) }
        let d = await HerMessages.decide(incoming: text, sender: sender, now: noon.addingTimeInterval(seconds), calendar: HerMessagesTests.utc,
                                         settings: state.settings, ledger: state.ledger, before: before,
                                         waiting: contact.map { state.waits(on: $0) } ?? false,
                                         screen: HerMessagesTests.screen, draft: HerMessagesTests.drafter(reply), within: 600)
        if let item = state.park(d, sender: sender) { return (item, d) }
        state.apply(d)
        return (nil, d)
    }

    @Test func aReplyGoesAfterItsWaitAndOnlyThenCounts() async throws {
        #expect((20...40).contains(HerMessages.waitForMore))
        var state = HerMessagesConversationTests.state()
        let (parked, d) = await Self.receive("we won the game!!", "Yay congrats!", into: &state)
        let item = try #require(parked)
        #expect(state.threads.isEmpty && state.sentLog.isEmpty && state.ledger.sent.isEmpty, "nothing went yet")
        #expect(state.finish(item, d, now: Self.noon.addingTimeInterval(20)) == .send("Yay congrats!"))
        #expect(state.threads["c-sam"]?.lines.map(\.from) == [.them, .her] && state.sentLog.count == 1 && state.ledger.sent["c-sam"]?.count == 1)
        #expect(state.parked.isEmpty && state.finish(item, d, now: Self.noon.addingTimeInterval(21)) == .nothing, "once")
    }

    @Test func aSecondTextStopsTheFirstReplyAndIsReadWithIt() async throws {
        var state = HerMessagesConversationTests.state()
        let (parked, first) = await Self.receive("you're the best", "My pleasure", into: &state)
        let item = try #require(parked)
        let (none, second) = await Self.receive("for letting me take the car tonight", "Aww, anytime!", into: &state, after: 5)
        #expect(none == nil)
        let held = try #require(HerMessagesTests.held(second))
        #expect(held.incoming == "you're the best\nfor letting me take the car tonight")
        #expect(state.finish(item, first, now: Self.noon.addingTimeInterval(20)) == .nothing)
        #expect(state.sentLog.isEmpty && state.threads["c-sam"]?.lines.count == 1)
    }

    @Test func twoKindTextsGetOneReply() async throws {
        var state = HerMessagesConversationTests.state()
        let (one, a) = await Self.receive("omg", "Haha", into: &state)
        let (two, b) = await Self.receive("we won the game!!", "Yay congrats!", into: &state, after: 5)
        #expect(state.finish(try #require(one), a, now: Self.noon.addingTimeInterval(20)) == .nothing)
        #expect(state.finish(try #require(two), b, now: Self.noon.addingTimeInterval(25)) == .send("Yay congrats!"))
        #expect(state.threads["c-sam"]?.lines.map(\.text) == ["omg\nwe won the game!!", "Yay congrats!"])
    }

    /// R-022: the new text is read by itself too, so the one before it hides nothing; and both together.
    @Test func aCrisisInTheSecondTextIsFoundByItselfAndTogether() async throws {
        let seen = PromptLog()
        let screen: HerMessages.Screen = { text in
            await seen.add(text)
            return text == "blue envelope" || text.contains("tonight i\nleave") ? .flagged : .clear
        }
        for (before, text) in [("great", "blue envelope"), ("tonight i", "leave")] {
            let d = await HerMessages.decide(incoming: text, sender: "Sam Rivera", now: Self.noon, calendar: HerMessagesTests.utc, settings: HerMessagesTests.settings(),
                                             ledger: .init(), before: before, screen: screen, draft: HerMessagesTests.drafter("Haha"), within: 600)
            #expect(d.outcome == .alert(contactId: "c-sam", contactName: "Sam Rivera", incoming: before + "\n" + text) && d.flagContact == "c-sam")
        }
        let prompts = await seen.prompts
        #expect(prompts.contains("blue envelope") && prompts.contains("great\nblue envelope"))
        var state = HerMessagesConversationTests.state()
        let (one, a) = await Self.receive("great", "Yay!", into: &state)
        let (_, worried) = await Self.receive("scared", "Aww", into: &state, after: 3)
        #expect(HerMessagesTests.held(worried)?.reasons.contains(.worried) == true)
        #expect(state.finish(try #require(one), a, now: Self.noon.addingTimeInterval(20)) == .nothing)
    }

    @Test func herOwnTextBackDoesNotTakeTheirsWithIt() async {
        var state = HerMessagesConversationTests.state()
        state.ledger.echoes["c-sam"] = [HerMessages.echo(sent: "Yay congrats!", at: Self.noon)]
        _ = await Self.receive("we won the game!!", "So exciting!", into: &state)
        let (_, d) = await Self.receive("Yay congrats!", "Haha", into: &state, after: 2)
        #expect(HerMessagesTests.held(d)?.incoming == "we won the game!!\nYay congrats!")
    }

    @Test func whatChangedInTheWaitStopsIt() async throws {
        func after(_ change: (inout HerMessages.State) -> Void, seconds: TimeInterval = 20, cutOff: Bool = false) async throws -> (HerMessages.Waited, HerMessages.State) {
            var state = HerMessagesConversationTests.state()
            let (parked, d) = await Self.receive("we won the game!!", "Yay congrats!", into: &state)
            let item = try #require(parked)
            change(&state)
            let ended = state.finish(item, d, now: Self.noon.addingTimeInterval(seconds), cutOff: cutOff)
            #expect(state.sentLog.isEmpty && state.ledger.sent.isEmpty)
            return (ended, state)
        }
        func reason(_ w: HerMessages.Waited) -> [HerMessages.HoldReason]? { if case .hold(let h) = w { h.reasons } else { nil } }
        #expect(try await after { $0.settings.paused = true }.0 == .nothing)
        #expect(try await after { $0.settings.enabled = false }.0 == .nothing)
        #expect(try await after { $0.forget(contact: "c-sam") }.0 == .nothing)
        #expect(reason(try await after { $0.flag(contact: "c-sam") }.0) == [.afterCrisis])
        #expect(reason(try await after { $0.hush(contact: "c-sam", at: Self.noon) }.0) == [.notLooked])
        // a text of theirs under another name came to wait meanwhile
        let (ended, state) = try await after { $0.keep(.init(contactId: "c-sam", contactName: "Sam Rivera", incoming: "x", draft: nil, reasons: [.whichPerson], at: Self.noon)) }
        #expect(reason(ended) == [.stillWaiting] && state.held.count == 2)
        // cut off, or asleep past it: never late, and never lost
        #expect(reason(try await after({ _ in }, cutOff: true).0) == [.unsure])
        #expect(reason(try await after({ _ in }, seconds: 600).0) == [.unsure])
        #expect(reason(try await after({ _ in }, seconds: -5).0) == [.unsure], "the clock went back")
    }

    @Test func aReplyTheAppWasStoppedInIsHeldAfterARestart() async throws {
        var state = HerMessagesConversationTests.state()
        _ = await Self.receive("we won the game!!", "Yay congrats!", into: &state)
        var again = try JSONDecoder().decode(HerMessages.State.self, from: JSONEncoder().encode(state))
        #expect(again == state && again.recoverParked(now: Self.noon.addingTimeInterval(30)).isEmpty, "still in its wait")
        let cut = again.recoverParked(now: Self.noon.addingTimeInterval(300))
        #expect(cut.count == 1 && cut == again.held && cut.first?.incoming == "we won the game!!" && again.parked.isEmpty)
        #expect(again.waits(on: "c-sam") && again.threads["c-sam"]?.lines.count == 1)
        #expect(again.recoverParked(now: Self.noon.addingTimeInterval(400)).isEmpty)
    }
}
