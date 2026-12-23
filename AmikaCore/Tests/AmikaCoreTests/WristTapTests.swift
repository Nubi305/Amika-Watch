import Foundation
import Testing
@testable import AmikaCore

// watch-alive step 2 (docs/briefs/watch-alive.md): her line on the Watch, and the one tap that answers it by voice.
// Nothing here books or counts a line: that stays the iPhone's one gate (ProactiveGate, D-27809).

@Suite("WristTap")
struct WristTapTests {
    private let first = SpeaksFirstPlan.categoryIdentifier

    @Test func aTapOrTalkStartsAVoiceTurn() {
        #expect(WristTap.route(category: first, action: SystemNotificationAction.tap) == .talk)
        #expect(WristTap.route(category: first, action: WristTap.talkAction) == .talk)
    }

    @Test func dismissingOrOtherCategoriesDoNothing() {
        #expect(WristTap.route(category: first, action: SystemNotificationAction.dismiss) == .none)
        #expect(WristTap.route(category: first, action: NotificationCatalog.answerHer) == .none)
        #expect(WristTap.route(category: HourlyNotification.categoryIdentifier, action: SystemNotificationAction.tap) == .none)
        #expect(WristTap.route(category: NeedsYouNotification.category, action: WristTap.talkAction) == .none)
    }

    /// The Watch's Talk action is its own: no iPhone action has its id.
    @Test func talkActionIsNotAnIPhoneAction() {
        let ids = NotificationCatalog.all.flatMap { $0.actions.map(\.identifier) }
        #expect(!ids.contains(WristTap.talkAction))
        #expect(NotificationCatalog.category(first) != nil)
    }

    /// The lead's ruling (review-64): the check-in keeps its one ordinary tap, never time-sensitive, whatever asks.
    @Test func theCheckInTapsAtTheOrdinaryLevel() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let gate = ProactiveGate(quiet: AmikaSettings().quietHours, calendar: calendar)
        let ring = Date(timeIntervalSince1970: 1_800_000_000)
        for need in [ProactiveNeed.normal, .timely] {
            let item = ProactiveItem(id: "c", kind: .checkIn, topic: "check_in", text: SpeaksFirstCheckIn.text, at: ring, need: need)
            let verdict = gate.check(item, ledger: ProactiveLedger(), now: ring.addingTimeInterval(-3600), careEpisode: true)
            #expect(verdict.decision == .pass(at: ring, interruption: .active, voice: false))
        }
    }

    @Test func herLineWithHerFaceWaitingForYou() {
        let card = WristTap.card(body: "  How did the interview go?\n", kind: SpeaksFirstKind.followUp.rawValue)
        #expect(card == WristTap.Card(state: .waitingForYou, line: "How did the interview go?"))
        #expect(WristTap.card(body: "Good morning.", kind: nil).state == .waitingForYou)
        // Only the check-in is drawn in care.
        for kind in SpeaksFirstKind.allCases where kind != .checkIn {
            #expect(!WristTap.card(body: "A line", kind: kind.rawValue).care)
        }
    }

    /// Keep her words off the locked screen: the Watch shows the placeholder the iPhone sent, nothing else.
    @Test func keptOffWordsStayOff() {
        let hidden = LockScreenWords.body("Did you call your sister?", keepOff: true)
        #expect(WristTap.card(body: hidden, kind: SpeaksFirstKind.followUp.rawValue).line == LockScreenWords.hiddenBody)
        #expect(WristTap.card(body: "   ", kind: nil).line == LockScreenWords.hiddenBody)
    }

    /// R-2200: the check-in is the fixed line, whatever body arrived, with her face calm.
    @Test func checkInIsTheFixedLineCalm() {
        let kind = SpeaksFirstKind.checkIn.rawValue
        let fixed = WristTap.card(body: SpeaksFirstCheckIn.text, kind: kind)
        #expect(fixed == WristTap.Card(state: .idle, line: SpeaksFirstCheckIn.text, care: true))
        #expect(WristTap.card(body: "Anything her model might have written", kind: kind).line == SpeaksFirstCheckIn.text)
        #expect(WristTap.card(body: LockScreenWords.hiddenBody, kind: kind).line == LockScreenWords.hiddenBody)
    }
}
