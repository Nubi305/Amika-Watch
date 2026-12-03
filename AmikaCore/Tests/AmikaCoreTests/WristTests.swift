import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/wrist.md: one hourly per hour worth having, the morning greeting once, reminders, the 21:00 summary,
// and Companion Mode started by itself.

@Suite("Wrist part 1: one hourly per hour, worth having")
struct WristHourlyTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00

    func watchPlan(at now: Date, settings: AmikaSettings? = nil, digest: HourlyDigestInfo? = nil) -> [HourlyNotification] {
        HourlyNotificationPlan.notifications(after: now, hours: 12, calendar: cal, clock: .twelve, settings: settings ?? self.settings,
                                             mute: nil, digest: digest)
    }

    func phone(now: Date, report: WatchStateReport?, settings: AmikaSettings? = nil) -> [HourlyNotification] {
        HourlyRuntime.phoneNotifications(now: now, hours: 12, calendar: cal, clock: .twelve, settings: settings ?? self.settings,
                                         phoneMute: nil, digest: nil, watchPaired: true, watchAppInstalled: true, lastReport: report)
    }

    @Test func oneSenderPerHourWithAWatchReportThreeHoursOld() {
        var noQuiet = settings
        noQuiet.quietHours.enabled = false
        // 09:10: the Watch ran (app open), booked its 12 hours and reported; then no background time (not on the face).
        let reportAt = at(2026, 12, 1, 9, 10)
        let booked = HourlyRuntime.watchNotifications(watchPlan(at: reportAt, settings: noQuiet), charging: false, now: reportAt)
        let report = WatchStateReport(id: "w", timestamp: reportAt.timeIntervalSince1970, charging: false, batteryLevel: 0.8,
                                      bookedThrough: HourlyRuntime.bookedThrough(booked))
        #expect(booked.map(\.fireDate) == [at(2026, 12, 1, 10), at(2026, 12, 1, 11)])  // its next 2 h only
        #expect(report.bookedThrough == at(2026, 12, 1, 11).timeIntervalSince1970)
        // 10:05, the report under 1 h old: the Watch has 11:00, the iPhone every hour after; each hour rings once.
        let soon = at(2026, 12, 1, 10, 5)
        let phoneSoon = phone(now: soon, report: report, settings: noQuiet)
        let watchSoon = Set(booked.map(\.fireDate).filter { $0 > soon })
        #expect(watchSoon.isDisjoint(with: Set(phoneSoon.map(\.fireDate))), "exactly one device per hour")
        #expect(watchSoon.union(phoneSoon.map(\.fireDate)) == Set(HourlySchedule.hoursAhead(after: soon, count: 12, calendar: cal)))
        #expect(phoneSoon.first?.fireDate == at(2026, 12, 1, 12))
        // 12:10, the report 3 h old even with booked_through 12 h ahead (an older Watch build, or a clock jump): the
        // report holds the iPhone off 2 h at most, so it books from the next hour on, never 12 silent hours.
        var far = report
        far.bookedThrough = at(2026, 12, 1, 21).timeIntervalSince1970
        let now = at(2026, 12, 1, 12, 10)
        let phoneNotes = phone(now: now, report: far, settings: noQuiet)
        #expect(phoneNotes.first?.fireDate == at(2026, 12, 1, 13))
        #expect(Set(phoneNotes.map(\.fireDate)) == Set(HourlySchedule.hoursAhead(after: now, count: 12, calendar: cal)))
        // The report survives the WatchConnectivity dictionary.
        #expect(WatchStateReport(dictionary: report.dictionary())?.bookedThrough == report.bookedThrough)
    }

    @Test func onTheChargerTheWatchWithdrawsAndTheIPhoneHasEveryHour() {
        let now = at(2026, 12, 1, 15, 45)
        let booked = HourlyRuntime.watchNotifications(watchPlan(at: now), charging: true, now: now)
        #expect(booked.isEmpty && HourlyRuntime.bookedThrough(booked) == nil)
        let report = WatchStateReport(id: "w", timestamp: now.timeIntervalSince1970 - 3 * 3600, charging: true, batteryLevel: 0.5)
        #expect(phone(now: now, report: report).map(\.fireDate) == watchPlan(at: now).map(\.fireDate))
        // An older Watch app (no booked_through) keeps the 2-hour rule.
        let old = WatchStateReport(id: "w", timestamp: now.timeIntervalSince1970 - 600, charging: false, batteryLevel: 0.5)
        #expect(phone(now: now, report: old).allSatisfy { $0.fireDate >= now.addingTimeInterval(2 * 3600 - 600) })
    }

    @Test func anHourWithNothingNewIsALightTapOrSkipped() throws {
        let now = at(2026, 12, 1, 15, 45)
        // News at 15:40 (a new NEEDS REPLY): 4pm carries it; 5pm and later bring nothing new.
        let digest = HourlyDigestInfo(summary: "You have 1 that needs you: Sarah about dinner.", needsReplyCount: 1,
                                      receivedAt: now, newsAt: at(2026, 12, 1, 15, 40))
        let notes = watchPlan(at: now, digest: digest)
        #expect(!notes[0].nothingNew && notes[0].playsSound && notes[0].haptic == .alert)
        #expect(notes[1].nothingNew && notes[1].haptic == .click && notes[1].body.hasPrefix("It's 5pm."))
        #expect(HourlyRuntime.sound(for: notes[1], speaks: true, clips: [], customSounds: false) == .silent, "no chime")
        #expect(HourlyRuntime.sound(for: notes[0], speaks: true, clips: [], customSounds: false) == .systemDefault)
        var skip = settings
        skip.nothingNewHour = .skip
        let slots = HourlyNotificationPlan.plan(after: now, hours: 3, calendar: cal, clock: .twelve, settings: skip, mute: nil,
                                                digest: digest)
        #expect(slots[0].notification != nil)
        #expect(slots[1].notification == nil && slots[1].silentReason == "nothing new")
        // A digest that only drops a thread is not news; a changed line with a NEEDS REPLY is.
        #expect(HourlyDigestInfo.newsAt(previousSummary: "a", summary: "b", needsReplyCount: 0, previousNewsAt: nil, now: now) == nil)
        #expect(HourlyDigestInfo.newsAt(previousSummary: "a", summary: "a", needsReplyCount: 2, previousNewsAt: nil, now: now) == nil)
        #expect(HourlyDigestInfo.newsAt(previousSummary: "a", summary: "b", needsReplyCount: 2, previousNewsAt: nil, now: now) == now)
        // The setting syncs and an old saved settings blob decodes as the light tap.
        #expect(AmikaSettings(wc: skip.wcDictionary()).nothingNewHour == .skip)
        #expect(AmikaSettings.watchOnlyKeys.isSuperset(of: AmikaSettings.wristKeys))
        var saved = skip
        saved.companionAutoStart = true
        var blob = try JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any] ?? [:]
        #expect(blob["nothingNewHour"] != nil)
        blob["nothingNewHour"] = nil
        blob["companionAutoStart"] = nil
        let old = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: blob))
        #expect(old.nothingNewHour == .lightTap && !old.companionAutoStart)
    }

    @Test func theGreetingHourCarriesTheGreetingAndNoSecondSheet() throws {
        let night = at(2026, 12, 1, 22, 30)
        let slots = HourlyNotificationPlan.plan(after: night, hours: 12, calendar: cal, clock: .twelve, settings: settings,
                                                mute: nil, digest: nil)
        let greetings = slots.compactMap(\.notification).filter { $0.greeting }
        let first = try #require(greetings.first)
        #expect(greetings.count == 1 && cal.component(.hour, from: first.fireDate) == 7)
        #expect(first.body.hasPrefix("Good morning. It's 7am.") && !first.nothingNew && first.playsSound)
        #expect(slots.compactMap(\.notification).filter { !$0.greeting }.allSatisfy { !$0.body.contains("Good morning") })
        // Opened at 07:01: the morning moment's sheet stays away that day, and comes back the next.
        let opened = at(2026, 12, 2, 7, 1)
        #expect(HourlyGreeting.suppressesMorningSheet(openedAt: opened, now: at(2026, 12, 2, 7, 2), calendar: cal))
        #expect(!HourlyGreeting.suppressesMorningSheet(openedAt: opened, now: at(2026, 12, 3, 7, 2), calendar: cal))
        #expect(!HourlyGreeting.suppressesMorningSheet(openedAt: nil, now: opened, calendar: cal))
        // No quiet hours: no greeting hour.
        var noQuiet = settings
        noQuiet.quietHours.enabled = false
        #expect(!HourlyNotificationPlan.isGreetingHour(at(2026, 12, 2, 7), settings: noQuiet, calendar: cal))
    }
}

@Suite("Wrist part 2: the watch-face step")
struct WristWatchFaceTests {
    @Test func theStepAsksOnlyWhenAmikaIsNotOnTheFace() {
        #expect(WatchFaceSetup.asks(watchPaired: true, watchAppInstalled: true, complicationEnabled: false))
        #expect(!WatchFaceSetup.asks(watchPaired: true, watchAppInstalled: true, complicationEnabled: true))
        #expect(!WatchFaceSetup.asks(watchPaired: false, watchAppInstalled: false, complicationEnabled: false))
        #expect(!WatchFaceSetup.asks(watchPaired: true, watchAppInstalled: false, complicationEnabled: false))
        // The why names both things she gets from the face: her hourly and her face on the wrist.
        #expect(WatchFaceSetup.why.contains("hourly") && WatchFaceSetup.why.contains("face"))
        #expect(WatchFaceSetup.steps.count == 3 && WatchFaceSetup.status(complicationEnabled: true) == WatchFaceSetup.done)
        #expect(WatchFaceSetup.status(complicationEnabled: false) == nil)
    }

    @Test func theIPhoneShowsItOnAPairedWatchOrInTheUITest() {
        #expect(WatchFaceSetup.shows(watchPaired: true, watchAppInstalled: true, complicationEnabled: false, arguments: []))
        #expect(!WatchFaceSetup.shows(watchPaired: true, watchAppInstalled: true, complicationEnabled: true, arguments: []))
        #expect(!WatchFaceSetup.shows(watchPaired: false, watchAppInstalled: false, complicationEnabled: false, arguments: ["-AmikaUITest"]))
        #expect(WatchFaceSetup.shows(watchPaired: false, watchAppInstalled: false, complicationEnabled: false,
                                     arguments: ["-AmikaUITest", WatchFaceSetup.uiTestArgument]))
    }
}

@Suite("Wrist part 3: Companion Mode starts by itself in the morning (opt-in)")
struct WristCompanionTests {
    let cal = newYork()

    func settings(autoStart: Bool = true) -> AmikaSettings {
        var s = AmikaSettings()  // quiet hours 23:00-07:00
        s.companionMode = true
        s.companionAutoStart = autoStart
        return s
    }

    @Test func theFirstOpenAfterQuietHoursStartsItOnce() {
        let open = at(2026, 12, 2, 7, 20)
        // Last started yesterday morning: due.
        #expect(CompanionAutoStart.shouldStart(now: open, calendar: cal, settings: settings(), canStart: true,
                                               lastAutoStart: at(2026, 12, 1, 7, 5)))
        #expect(CompanionAutoStart.shouldStart(now: open, calendar: cal, settings: settings(), canStart: true, lastAutoStart: nil))
        // Already started this morning (and stopped since): the next open does not start it again.
        #expect(!CompanionAutoStart.shouldStart(now: at(2026, 12, 2, 13), calendar: cal, settings: settings(), canStart: true,
                                                lastAutoStart: at(2026, 12, 2, 7, 21)))
        // Opt-in: off by default, and nothing while it is quiet hours or a guard stops it.
        #expect(!CompanionAutoStart.shouldStart(now: open, calendar: cal, settings: settings(autoStart: false), canStart: true,
                                                lastAutoStart: nil))
        #expect(!AmikaSettings().companionAutoStart)
        #expect(!CompanionAutoStart.shouldStart(now: at(2026, 12, 2, 6, 30), calendar: cal, settings: settings(), canStart: true,
                                                lastAutoStart: nil))
        #expect(!CompanionAutoStart.shouldStart(now: open, calendar: cal, settings: settings(), canStart: false, lastAutoStart: nil))
        // The morning began at 07:00 today; just after midnight it is still yesterday's.
        #expect(CompanionAutoStart.morningStart(before: open, calendar: cal, quietHours: QuietHours()) == at(2026, 12, 2, 7))
        #expect(CompanionAutoStart.morningStart(before: at(2026, 12, 2, 0, 30), calendar: cal, quietHours: QuietHours())
                == at(2026, 12, 1, 7))
        // It syncs to the Watch.
        #expect(AmikaSettings(wc: settings().wcDictionary()).companionAutoStart)
    }
}

@Suite("Wrist part 4: reminders")
struct WristReminderTests {
    // What the Bridge sends for "Remind me at 4pm to stretch" at 13:05 in New York (bridge/reminders.py).
    let json = #"{"text":"Okay. I'll remind you at 4pm to stretch.","reminder":{"id":"r1","at":"16:00","day":"2026-12-01","fire_at":"2026-12-01T16:00:00-05:00","text":"stretch"}}"#
    let now = Date(timeIntervalSince1970: 1_796_148_300)  // 2026-12-01 13:05 New York

    @Test func theStreamDoneCarriesTheReminderAndTheWatchBooksOneNotificationAt1600() throws {
        let done = try JSONDecoder().decode(StreamDone.self, from: Data(json.utf8))
        let reminder = try #require(done.reminder)
        #expect(reminder.at == "16:00" && reminder.text == "stretch")
        // iPhone -> Watch over WatchConnectivity and back.
        let push = try #require(reminder.push(now: now))
        guard case .reminderSet(let got)? = WCMessage(dictionary: WCMessage.reminderSet(push).dictionary()) else {
            Issue.record("reminder_set did not round-trip"); return
        }
        #expect(got == push)
        let note = try #require(ReminderPlan.notification(for: got, now: now))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: note.fireDate)
        #expect(parts == DateComponents(year: 2026, month: 12, day: 1, hour: 16, minute: 0))
        #expect(note.identifier == "amika-reminder-r1" && note.body == "Reminder: stretch")
        // A second copy (sendMessage and the queued transferUserInfo) has the same id: it replaces, one alert.
        #expect(ReminderPlan.notification(for: got, now: now)?.identifier == note.identifier)
        // A copy that arrives after 16:00 books nothing.
        #expect(ReminderPlan.notification(for: got, now: note.fireDate.addingTimeInterval(1)) == nil)
    }

    @Test func exactlyOneDeviceRingsAndOldBridgesStillDecode() throws {
        #expect(ReminderPlan.device(watchPaired: true, watchAppInstalled: true) == .watch)
        #expect(ReminderPlan.device(watchPaired: true, watchAppInstalled: false) == .phone)
        #expect(ReminderPlan.device(watchPaired: false, watchAppInstalled: false) == .phone)
        // No field, a null and a malformed one: her reply still decodes, no reminder.
        for body in [#"{"text":"Hi"}"#, #"{"text":"Hi","reminder":null}"#, #"{"text":"Hi","reminder":{"at":4}}"#] {
            #expect(try JSONDecoder().decode(StreamDone.self, from: Data(body.utf8)).reminder == nil)
            #expect(try JSONDecoder().decode(TalkResponse.self, from: Data(body.utf8)).reminder == nil)
        }
        #expect(try JSONDecoder().decode(TalkResponse.self, from: Data(json.utf8)).reminder?.id == "r1")
        #expect(ReminderPlan.ours(["amika-reminder-r1", "amika-hourly-x"]) == ["amika-reminder-r1"])
    }
}

@Suite("Wrist part 5: the 21:00 summary, booked ahead")
struct WristEveningTests {
    let now = Date(timeIntervalSince1970: 1_796_148_300)  // 2026-12-01 13:05 New York
    let json = #"{"digest_id":"d1","timestamp":"2026-12-01T13:00:00-05:00","needs_reply_count":2,"waiting_count":1,"items":[],"summary":"2 need you","evening":{"at":"21:00","fire_at":"2026-12-01T21:00:00-05:00","text":"Good evening. 2 messages still need you; the rest can wait until tomorrow."}}"#

    var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }

    @Test func eachDigestPushCarriesTheSummaryAndTheWatchBooksItAt2100() throws {
        let digest = try JSONDecoder().decode(DigestResponse.self, from: Data(json.utf8))
        let push = DigestPush(id: "p", digest: digest, timestamp: now.timeIntervalSince1970)
        guard case .digestPush(let got)? = WCMessage(dictionary: WCMessage.digestPush(push).dictionary()) else {
            Issue.record("digest_push did not round-trip"); return
        }
        #expect(got.eveningText == digest.evening?.text && got.eveningAt == push.eveningAt)
        guard case .book(let note) = EveningSummaryPlan.action(eveningAt: got.eveningAt, text: got.eveningText, now: now,
                                                               settings: AmikaSettings(), calendar: cal) else {
            Issue.record("not booked"); return
        }
        #expect(cal.dateComponents([.day, .hour, .minute], from: note.fireDate) == DateComponents(day: 1, hour: 21, minute: 0))
        #expect(note.identifier == EveningSummaryPlan.identifier && note.body.hasPrefix("Good evening. 2 messages"))
        // A digest unchanged since yesterday still books tonight's (one day on), with the same id: one ring.
        let late = now.addingTimeInterval(86_400)
        guard case .book(let next) = EveningSummaryPlan.action(eveningAt: got.eveningAt, text: got.eveningText, now: late,
                                                               settings: AmikaSettings(), calendar: cal) else {
            Issue.record("not re-booked"); return
        }
        #expect(cal.dateComponents([.day, .hour], from: next.fireDate) == DateComponents(day: 2, hour: 21))
    }

    @Test func offOrInQuietHoursItIsRemovedAndAnOldBridgeDecodes() throws {
        #expect(EveningSummaryPlan.action(eveningAt: nil, text: nil, now: now, settings: AmikaSettings(), calendar: cal) == .remove)
        var settings = AmikaSettings()
        settings.quietHours = QuietHours(enabled: true, start: ClockTime(hour: 20, minute: 0), end: ClockTime(hour: 7, minute: 0))
        let at = try #require(EveningSummary(at: "21:00", fireAt: "2026-12-01T21:00:00-05:00", text: "Good evening.").fireDate)
        #expect(EveningSummaryPlan.action(eveningAt: at.timeIntervalSince1970, text: "Good evening.", now: now, settings: settings,
                                          calendar: cal) == .remove)
        let old = #"{"digest_id":"d1","timestamp":"t","needs_reply_count":0,"waiting_count":0,"items":[],"summary":""}"#
        #expect(try JSONDecoder().decode(DigestResponse.self, from: Data(old.utf8)).evening == nil)
        #expect(DigestPush(id: "p", digest: try JSONDecoder().decode(DigestResponse.self, from: Data(old.utf8)), timestamp: 0).eveningAt == nil)
    }
}
