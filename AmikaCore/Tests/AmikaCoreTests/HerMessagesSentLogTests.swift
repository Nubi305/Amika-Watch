import Foundation
import Testing
@testable import AmikaCore

// her-messages step 4 (docs/briefs/her-messages.md): the "She sent" log, in the evening recap and on the Watch, and one
// tap that pauses everything. Made-up people and messages only (D-009); a fixed clock and calendar (R-024).

@Suite("her-messages: the She sent log and one-tap pause (step 4)")
struct HerMessagesSentLogTests {
    static let noon = HerMessagesTests.noon
    static let utc = HerMessagesTests.utc
    static func at(_ hour: Int, _ minute: Int = 0, days: Int = 0) -> Date { HerMessagesConversationTests.at(hour, minute, days: days) }

    static func entry(_ name: String, _ text: String = "hi", at: Date = noon, contact: String? = nil) -> HerMessages.SentEntry {
        HerMessages.SentEntry(contactId: contact, name: name, text: text, at: at, how: .reply)
    }

    // MARK: what goes in the log

    @Test func herRepliesGoInTheLogWithTheirNameAndNeverTheirMessage() async {
        var state = HerMessagesConversationTests.state()
        let d = await HerMessagesConversationTests.receive("how was the hike with the dogs", into: &state)
        #expect(state.sentLog.count == 1)
        let e = state.sentLog.first
        #expect(e?.name == "Sam Rivera" && e?.contactId == "c-sam" && e?.how == .reply && e?.at == Self.noon)
        #expect(e?.text == d.outcome.reply)
        #expect(e?.text == "Sounds good!" && !state.sentLog.contains { $0.text.contains("hike") }, "their message is never in the log")
    }

    @Test func whatSheHeldOrDidNotSendIsNotInTheLog() async {
        var state = HerMessagesConversationTests.state()
        await HerMessagesConversationTests.receive("what's your bank password", into: &state)  // held: asks the person
        #expect(state.sentLog.isEmpty)
        // a reply the iPhone did not return (paused while she drafted) is not logged either
        let d = await HerMessages.decide(incoming: "hey", sender: "Sam Rivera", now: Self.noon, calendar: Self.utc,
                                         settings: state.settings, ledger: state.ledger, screen: HerMessagesTests.screen,
                                         draft: HerMessagesTests.drafter("Hey!"), within: 600)
        #expect(d.outcome.reply.isEmpty == false)
        state.apply(d, sending: false)
        #expect(state.sentLog.isEmpty)
    }

    @Test func whatTheShortcutSentGoesInTheLogAsTheKindItWas() {
        var state = HerMessagesOutboxTests.state()
        state.queue(HerMessagesOutboxTests.item("on my way", kind: .timed))
        let handed = state.handNext(now: Self.noon)
        _ = state.sent(handed?.id ?? "", now: Self.at(12, 1))
        #expect(state.sentLog.map(\.how) == [.timed])
        #expect(state.sentLog.first?.text == "on my way" && state.sentLog.first?.at == Self.at(12, 1))
        // not sent: nothing logged
        state.queue(HerMessagesOutboxTests.item("second"))
        let again = state.handNext(now: Self.at(12, 2))
        _ = state.notSent(again?.id ?? "")
        #expect(state.sentLog.count == 1)
    }

    @Test func theLogKeepsAWeekAndAtMostSixty() {
        var log: [HerMessages.SentEntry] = []
        log = HerMessages.logged(log, Self.entry("Old", at: Self.at(12, days: -8)))
        log = HerMessages.logged(log, Self.entry("Sam Rivera"))
        #expect(log.map(\.name) == ["Sam Rivera"], "older than a week goes")
        for i in 0..<70 { log = HerMessages.logged(log, Self.entry("P\(i)", at: Self.noon.addingTimeInterval(Double(i)))) }
        #expect(log.count == HerMessages.keepSent)
        #expect(log.last?.name == "P69")
    }

    @Test func forgetAPersonTakesTheirLog() async {
        var state = HerMessagesConversationTests.state()
        await HerMessagesConversationTests.receive("how's it going", into: &state)
        state.sentLog = HerMessages.logged(state.sentLog, Self.entry("Someone else", contact: nil))
        state.forget(contact: "c-sam")
        #expect(state.sentLog.map(\.name) == ["Someone else"])
    }

    @Test func anOlderFileReadsWithAnEmptyLogAndANewerLogReadsBack() throws {
        let older = #"{"settings":{"enabled":true,"paused":false,"contacts":[]},"held":[]}"#
        let state = try JSONDecoder().decode(HerMessages.State.self, from: Data(older.utf8))
        #expect(state.sentLog.isEmpty && state.settings.enabled)
        var s = HerMessages.State()
        s.sentLog = [Self.entry("Sam Rivera", "see you")]
        let back = try JSONDecoder().decode(HerMessages.State.self, from: JSONEncoder().encode(s))
        #expect(back.sentLog == s.sentLog)
    }

    // MARK: the recap

    @Test func theRecapNamesWhoSheTextedNeverTheWords() {
        let today = [Self.entry("Sam Rivera", "the code is 1234"), Self.entry("Alex Chen"), Self.entry("Sam Rivera")]
        #expect(HerMessages.recapLine(today, kind: .evening) == "I texted for you today: Sam Rivera (2) and Alex Chen.")
        #expect(!(HerMessages.recapLine(today, kind: .evening) ?? "").contains("1234"))
        let many = ["A", "B", "C", "D", "E"].map { Self.entry($0) }
        #expect(HerMessages.recapLine(many, kind: .evening) == "I texted for you today: A, B, C and 2 more.")
        #expect(HerMessages.recapLine(many, kind: .weekly) == "I sent 5 texts for you this week: to A, B, C and 2 more.")
        #expect(HerMessages.recapLine([Self.entry("A")], kind: .weekly) == "I sent 1 text for you this week: to A.")
        #expect(HerMessages.recapLine([], kind: .evening) == nil)
    }

    @Test func theEveningRecapReadsTodaysAndTheWeeklyTheWeeks() {
        let log = [Self.entry("Yesterday", at: Self.at(19, days: -1)), Self.entry("Morning", at: Self.at(9)),
                   Self.entry("Later", at: Self.at(21))]
        let ring = Self.at(20, 30)
        #expect(HerMessages.sent(log, for: .evening, at: ring, calendar: Self.utc).map(\.name) == ["Morning"])
        #expect(HerMessages.sent(log, for: .weekly, at: ring, calendar: Self.utc).map(\.name) == ["Yesterday", "Morning"])
        let r = Recap.build(.evening, at: ring, on: { _ in true },
                            inputs: RecapInputs(herSent: .read(HerMessages.sent(log, for: .evening, at: ring, calendar: Self.utc))),
                            calendar: Self.utc)
        #expect(r?.said == [.herSent])
        #expect(r?.text == "Your day, wrapped up. I texted for you today: Morning.")
        // off, or nothing sent: no line
        #expect(Recap.build(.evening, at: ring, on: { $0 != .herSent },
                            inputs: RecapInputs(herSent: .read(log)), calendar: Self.utc) == nil)
        #expect(RecapSection.herSent.enabled(nil))
    }

    // MARK: on the Watch

    @Test func theWatchGetsTheLogNewestFirstCutToFit() throws {
        var state = HerMessages.State()
        state.settings.enabled = true
        state.settings.paused = true
        let long = String(repeating: "word ", count: 40)
        state.sentLog = (0..<12).map { Self.entry("P\($0)", $0 == 11 ? long : "line\n\($0)", at: Self.noon.addingTimeInterval(Double($0))) }
        let push = HerSentMessage.push(state, now: Self.noon, id: "m1")
        guard case .push(_, _, let paused, let on, let items) = push else { Issue.record("not a push"); return }
        #expect(paused && on)
        #expect(items.count == HerSentWristItem.maxItems)
        #expect(items.first?.name == "P11" && items.first?.text.count == HerSentWristItem.textLimit)
        #expect(items[1].text == "line 10")
        // it travels and reads back
        let wire = WCMessage.herSent(push).dictionary()
        #expect(WCMessage(dictionary: wire) == .herSent(push))
        let pause = WCMessage.herSent(.pause(id: "p1", timestamp: 1, paused: false))
        #expect(WCMessage(dictionary: pause.dictionary()) == pause)
        let request = WCMessage.herSent(.request(id: "r1", timestamp: 1))
        #expect(WCMessage(dictionary: request.dictionary()) == request)
        // a pause with no answer in it is not read as one
        #expect(WCMessage(dictionary: ["type": "her_pause", "id": "p2", "timestamp": 1.0]) == nil)
    }

    // MARK: one tap pauses everything

    @Test func thePauseTheControlOrWatchSetIsTakenOnce() {
        var state = HerMessages.State()
        let first = state.takePause(true)
        let again = state.takePause(true)
        let none = state.takePause(nil)
        #expect(first && state.settings.paused)
        #expect(!again, "nothing changed")
        #expect(!none)
        let resumed = state.takePause(false)
        #expect(resumed && !state.settings.paused)
        #expect(HerMessages.pauseSaid(true).hasPrefix("Paused."))
    }

    @Test func pausedSheNeitherAnswersNorSends() async {
        var state = HerMessagesOutboxTests.state()
        state.takePause(true)
        await HerMessagesConversationTests.receive("how's it going", into: &state)
        #expect(state.sentLog.isEmpty)
        state.queue(HerMessagesOutboxTests.item("now"))
        #expect(state.handNext(now: Self.noon) == nil)
    }
}
