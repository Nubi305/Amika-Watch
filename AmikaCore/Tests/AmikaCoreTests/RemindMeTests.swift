import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/remind-me.md item 1: her reminders, in her words. Every date is fixed (R-024); all text is made up (D-009).

private let ny = TimeZone(identifier: "America/New_York")!
private let london = TimeZone(identifier: "Europe/London")!

private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

private func booking(_ id: String = "b1", _ text: String, _ iso: String) -> HandsBooking {
    HandsBooking(id: id, kind: .reminder, fireAt: at(iso).timeIntervalSince1970, text: text)
}

struct HerReminderLineTests {
    @Test func thePlainLineIsTheBriefsExample() {
        let line = HerReminder.line(id: "x", text: "call the made-up dentist", fireAt: at("2026-12-01T17:00:00-05:00"),
                                    timeZone: ny, style: .init(plain: true))
        #expect(line == "It's 5. You wanted to call the made-up dentist.")
    }

    @Test func herWordsSwapTheirsAndKeepTheTime() {
        let line = HerReminder.line(id: "x", text: "call my sister Pim", fireAt: at("2026-12-01T17:30:00-05:00"), timeZone: ny)
        #expect(line.contains("5:30") && line.contains("call your sister Pim"))
        #expect(!line.contains("call my"))
    }

    @Test func aThingIsAboutAndADeedIsTo() {
        let thing = HerReminder.line(id: "x", text: "the made-up meeting", fireAt: at("2026-12-01T12:00:00-05:00"), timeZone: ny,
                                     style: .init(plain: true))
        #expect(thing == "It's noon. Your reminder about the made-up meeting.")
        let midnight = HerReminder.line(id: "x", text: "take out the bins", fireAt: at("2026-12-02T00:00:00-05:00"), timeZone: ny,
                                        style: .init(plain: true))
        #expect(midnight == "It's midnight. You wanted to take out the bins.")
    }

    @Test func noWordsGiveHerPlainReminder() {
        #expect(HerReminder.line(id: "x", text: "your reminder", fireAt: at("2026-12-01T16:00:00-05:00"), timeZone: ny)
                == "It's 4. Here's the reminder you asked me for.")
        #expect(HerReminder.line(id: "x", text: " ", fireAt: at("2026-12-01T16:00:00-05:00"), timeZone: ny, style: .init(plain: true))
                == "It's 4. Here's your reminder.")
    }

    @Test func theSameReminderAlwaysGetsTheSameLineAndEveryLineIsWarmAndShort() {
        let fire = at("2026-12-01T09:15:00-05:00")
        var seen = Set<String>()
        for i in 0..<40 {
            let a = HerReminder.line(id: "id-\(i)", text: "water the made-up fern", fireAt: fire, timeZone: ny)
            #expect(a == HerReminder.line(id: "id-\(i)", text: "water the made-up fern", fireAt: fire, timeZone: ny))
            #expect(a.contains("9:15") && a.contains("water the made-up fern"))
            #expect(a.split(separator: " ").count <= 16)
            seen.insert(a)
        }
        #expect(seen.count > 1)  // more than one of her lines is used
    }

    @Test func aCareEpisodeGivesThePlainLineOnly() {
        let fire = at("2026-12-01T09:00:00-05:00")
        for i in 0..<20 {
            let line = HerReminder.line(id: "id-\(i)", text: "take my made-up pills", fireAt: fire, timeZone: ny, style: .init(plain: true))
            #expect(line == "It's 9. You wanted to take your made-up pills.")
        }
    }

    @Test func hiddenWordsSayNothingOfTheirs() {
        for plain in [false, true] {
            let line = HerReminder.line(id: "x", text: "pick up the made-up parcel", fireAt: at("2026-12-01T17:00:00-05:00"),
                                        timeZone: ny, style: .init(plain: plain, hideWords: true))
            #expect(line == "It's 5. You asked me to remind you of something.")
        }
    }

    @Test func theSwitchFollowsIOSUntilSetAndTheGlobalSwitchWins() {
        #expect(!HerReminder.hidesWords(setting: nil, iosShowsPreviews: true, keepOffAll: false))
        #expect(!HerReminder.hidesWords(setting: nil, iosShowsPreviews: nil, keepOffAll: false))
        // D-27852: unset, the words are shown whatever iOS's Show Previews says (iOS hides the body itself then)
        #expect(!HerReminder.hidesWords(setting: nil, iosShowsPreviews: false, keepOffAll: false))
        #expect(HerReminder.hidesWords(setting: nil, iosShowsPreviews: false, keepOffAll: true))
        #expect(!HerReminder.hidesWords(setting: HerReminder.showWords, iosShowsPreviews: false, keepOffAll: false))
        #expect(HerReminder.hidesWords(setting: HerReminder.hideWords, iosShowsPreviews: true, keepOffAll: false))
        #expect(HerReminder.hidesWords(setting: HerReminder.showWords, iosShowsPreviews: true, keepOffAll: true))
    }
}

struct HerReminderNotificationTests {
    @Test func theNotificationIsHersAndTimeSensitive() throws {
        let b = booking("r7", "call the made-up dentist", "2026-12-01T17:00:00-05:00")
        let note = try #require(ReminderPlan.hers(b, now: at("2026-12-01T12:00:00-05:00"), timeZone: ny, style: .init(plain: true)))
        #expect(note.title == "Amika")
        #expect(note.body == "It's 5. You wanted to call the made-up dentist.")
        #expect(note.identifier == b.notificationId && note.identifier.hasPrefix(ReminderPlan.prefix))
        #expect(note.interruption == .timeSensitive)
        #expect(note.fireDate == Date(timeIntervalSince1970: b.fireAt))
    }

    @Test func pastOrNotAReminderGivesNone() {
        let b = booking("r7", "stretch", "2026-12-01T17:00:00-05:00")
        #expect(ReminderPlan.hers(b, now: at("2026-12-01T17:00:01-05:00"), timeZone: ny) == nil)
        let alarm = HandsBooking(id: "a", kind: .alarm, fireAt: b.fireAt, text: "Alarm")
        #expect(ReminderPlan.hers(alarm, now: at("2026-12-01T12:00:00-05:00"), timeZone: ny) == nil)
    }

    @Test func theCategoryOffersDoneTenMinutesTonightAndTomorrowMorning() throws {
        let c = try #require(NotificationCatalog.category(NeedsYouNotification.category))
        #expect(c.actions.map(\.title) == ["Done", "In 10 minutes", "Tonight", "Tomorrow morning"])
        #expect(c.actions.allSatisfy { !$0.opensApp && !$0.destructive && !$0.authenticationRequired && $0.textInputButton == nil })
        #expect(c.hiddenPreviewsPlaceholder == HerReminder.hiddenPreviewsPlaceholder)
        #expect(!HerReminder.hiddenPreviewsPlaceholder.contains("dentist"))
    }

    @Test func everyButtonRoutesToItsAnswerAndATapOpensHerInContext() {
        let b = booking("b1", "water the made-up fern", "2027-01-15T08:00:00Z")
        let item = NeedsYouList.reminderId(b)
        let info = [NeedsYouNotification.itemKey: item]
        let cat = NeedsYouNotification.category
        let want: [(String, NeedsYouAnswer)] = [
            (NeedsYouNotification.doneAction, .done),
            (NeedsYouNotification.tenMinutesAction, .later(.inTenMinutes)),
            (NeedsYouNotification.tonightAction, .later(.thisEvening)),
            (NeedsYouNotification.morningAction, .later(.tomorrowMorning)),
            (NeedsYouNotification.laterAction, .later(.inAnHour)),  // an older build's notification
        ]
        for (action, answer) in want {
            #expect(NotificationRouter.route(category: cat, action: action, userInfo: info) == .needsYou(item: item, answer))
        }
        #expect(NotificationRouter.route(category: cat, action: SystemNotificationAction.tap, userInfo: info) == .reminderOpened(item: item))
        #expect(NotificationRouter.route(category: cat, action: SystemNotificationAction.dismiss, userInfo: info) == .ignore)
        #expect(NotificationRouter.route(category: cat, action: "something-else", userInfo: info) == .ignore)
    }

    @Test func everySnoozeIsAnAnswerAFiredReminderTakes() {
        let b = booking("b1", "water the made-up fern", "2027-01-15T08:00:00Z")
        for (_, _, answer) in NeedsYouNotification.buttons {
            var list = NeedsYouList()
            let now = at("2027-01-15T08:01:00Z")
            list.sync(fired: [b], approvals: nil, now: now)
            let effect = list.answer(NeedsYouList.reminderId(b), answer, now: now, timeZone: london)
            if answer == .done { #expect(effect == NeedsYouEffect.none) } else {
                guard case .rebook(let source, _) = effect else { Issue.record("no rebook for \(answer)"); continue }
                #expect(source == "b1")
            }
            #expect(list.closedReminder("b1"))  // she never asks about it again
            #expect(!list.closedReminder("b2"))
        }
    }
}

struct HerReminderSnoozeTests {
    // Europe/London springs forward at 01:00 UTC on 2027-03-28 (01:00 -> 02:00 local) and falls back at 01:00 UTC on
    // 2027-10-31 (02:00 -> 01:00 local).

    @Test func tenMinutesIsTenMinutesAcrossTheClockChange() {
        let now = at("2027-03-28T00:55:00Z")  // 00:55 GMT, five minutes before the clocks go forward
        let snoozed = NeedsYou.laterTime(.inTenMinutes, now: now, timeZone: london)
        #expect(snoozed == at("2027-03-28T01:05:00Z"))
        // her line for it says the new wall time: 02:05 BST
        #expect(HerReminder.line(id: "x", text: "stretch", fireAt: snoozed, timeZone: london, style: .init(plain: true))
                == "It's 2:05. You wanted to stretch.")
    }

    @Test func tomorrowMorningIsNineOnTheWallAfterTheClocksGoForward() {
        let now = at("2027-03-27T21:00:00Z")  // Saturday evening, GMT
        #expect(NeedsYou.laterTime(.tomorrowMorning, now: now, timeZone: london) == at("2027-03-28T08:00:00Z"))  // 09:00 BST
    }

    @Test func tomorrowMorningIsNineOnTheWallAfterTheClocksGoBack() {
        let now = at("2027-10-30T20:00:00Z")  // Saturday 21:00 BST
        #expect(NeedsYou.laterTime(.tomorrowMorning, now: now, timeZone: london) == at("2027-10-31T09:00:00Z"))  // 09:00 GMT
    }

    @Test func tonightIsSevenOnTheWallOnTheDayTheClocksChange() {
        let now = at("2027-03-28T10:00:00Z")  // 11:00 BST
        #expect(NeedsYou.laterTime(.thisEvening, now: now, timeZone: london) == at("2027-03-28T18:00:00Z"))  // 19:00 BST
    }

    @Test func aSnoozeBooksTheSameReminderAtItsNewTime() throws {
        let b = booking("b1", "call the made-up plumber", "2027-03-28T00:50:00Z")
        let now = at("2027-03-28T00:55:00Z")
        var list = NeedsYouList()
        list.sync(fired: [b], approvals: nil, now: now)
        guard case .rebook(let source, let when) = list.answer(NeedsYouList.reminderId(b), .later(.inTenMinutes), now: now, timeZone: london)
        else { Issue.record("no rebook"); return }
        let again = try #require(NeedsYouList.rebooked(source: source, at: when, fired: [b], now: now))
        #expect(again.id == b.id && again.notificationId == b.notificationId && again.fireAt == now.timeIntervalSince1970 + 600)
        let note = try #require(ReminderPlan.hers(again, now: now, timeZone: london, style: .init(plain: true)))
        #expect(note.body == "It's 2:05. You wanted to call the made-up plumber.")
    }
}

struct RemindMeContextTests {
    let fired = [booking("b1", "call my made-up aunt", "2026-12-01T17:00:00-05:00")]
    let tapped = at("2026-12-01T17:02:00-05:00")
    var clock: HandsClock { HandsClock(now: tapped, timeZone: ny) }

    func opened() -> RemindMeContext {
        var c = RemindMeContext()
        c.opened(item: NeedsYouList.reminderId(fired[0]), now: tapped)
        return c
    }

    @Test func pushItToEightMovesItToTonightAtEight() throws {
        let c = opened()
        #expect(c.bookingId == "b1")
        guard case .move(let again, let line)? = c.reply(to: "push it to 8", clock: clock, fired: fired) else {
            Issue.record("not moved"); return
        }
        #expect(again.id == "b1" && again.text == "call my made-up aunt")
        #expect(Date(timeIntervalSince1970: again.fireAt) == at("2026-12-01T20:00:00-05:00"))
        #expect(line == "Okay. I'll remind you at 8pm to call your made-up aunt.")
    }

    @Test func otherWaysToMoveIt() {
        let c = opened()
        let cases: [(String, String)] = [
            ("Can you move it to 7:30?", "2026-12-01T19:30:00-05:00"),
            ("make it eight thirty", "2026-12-01T20:30:00-05:00"),
            ("in 20 minutes", "2026-12-01T17:22:00-05:00"),
            ("remind me again in an hour", "2026-12-01T18:02:00-05:00"),
            ("at 9 instead", "2026-12-01T21:00:00-05:00"),
            ("push it to tomorrow", "2026-12-02T09:00:00-05:00"),
            ("snooze it till tonight", "2026-12-01T19:00:00-05:00"),
            ("move it to 8am tomorrow", "2026-12-02T08:00:00-05:00"),
        ]
        for (said, want) in cases {
            guard case .move(let again, _)? = c.reply(to: said, clock: clock, fired: fired) else {
                Issue.record("not moved: \(said)"); continue
            }
            #expect(Date(timeIntervalSince1970: again.fireAt) == at(want), "\(said)")
        }
    }

    @Test func doneClosesIt() {
        #expect(opened().reply(to: "Done!", clock: clock, fired: fired) == .done(line: RemindMeContext.doneLine))
        #expect(opened().reply(to: "ok I did it", clock: clock, fired: fired) == .done(line: RemindMeContext.doneLine))
    }

    @Test func otherWordsAndPastTimesLeaveIt() {
        let c = opened()
        for said in ["how are you?", "push it", "move it to the kitchen", "push it to 2 weeks from now", "push it to 13:99"] {
            #expect(c.reply(to: said, clock: clock, fired: fired) == nil, "\(said)")
        }
    }

    @Test func itLastsOneTurnAndFifteenMinutes() {
        var c = opened()
        let late = HandsClock(now: tapped.addingTimeInterval(RemindMeContext.lasts + 1), timeZone: ny)
        #expect(c.reply(to: "push it to 8", clock: late, fired: fired) == nil)
        c.began()  // the turn after the tap
        #expect(c.reply(to: "push it to 8", clock: clock, fired: fired) != nil)
        c.began()  // a second turn: gone
        #expect(c.reply(to: "push it to 8", clock: clock, fired: fired) == nil)
        #expect(c.item == nil)
    }

    @Test func onlyAFiredReminderOfTheirsCanBeMoved() {
        var c = RemindMeContext()
        c.opened(item: "approval:a1", now: tapped)
        #expect(c.item == nil)
        c.opened(item: "reminder:gone:1", now: tapped)
        #expect(c.reply(to: "push it to 8", clock: clock, fired: fired) == nil)
    }

    @Test func aMoveClosesTheItemAndItIsRemembered() {
        var list = NeedsYouList()
        list.sync(fired: fired, approvals: nil, now: tapped)
        let id = NeedsYouList.reminderId(fired[0])
        let first = list.moved(id, now: tapped)
        #expect(first)
        #expect(list.closedReminder("b1"))
        let again = list.moved(id, now: tapped)
        #expect(!again)
    }
}
