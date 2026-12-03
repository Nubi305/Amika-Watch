import Foundation
import Testing
@testable import AmikaCore

/// A Gregorian calendar in the named zone (helpers are prefixed: other test files share this module).
func m3Cal(_ zone: String) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: zone)!
    return c
}

func m3Item(_ id: String, _ name: String, _ urgency: Urgency, subject: String = "subject", snippet: String = "snippet",
            receivedAt: String = "", source: MessageSource = .gmail) -> DigestItem {
    DigestItem(id: id, senderName: name, senderEmail: "\(id)@example.com", subject: subject, snippet: snippet,
               urgency: urgency, urgencyReason: "", receivedAt: receivedAt, source: source)
}

func m3Hours(_ dates: [Date], _ cal: Calendar) -> [Int] { dates.map { cal.component(.hour, from: $0) } }

@Suite("Complication timeline (spec 4.3, 17.7)")
struct ComplicationTimelineTests {
    let cal = newYork()
    let now = at(2026, 12, 1, 14, 37)
    var digest: ComplicationDigest {
        ComplicationDigest(digestId: "d1", needsReplyCount: 2, names: ["Sarah Lee", "Mike Chen"], receivedAt: at(2026, 12, 1, 14, 30))
    }

    @Test func nowPlusTwentyFourHourlyEntriesForAllFourFamilies() {
        let timeline = ComplicationTimeline.build(now: now, digest: digest, calendar: cal, clock: .twelve)
        #expect(timeline.entries.count == 26, "now, 24 tops of the hour, and the moment the digest goes stale")
        #expect(timeline.entries[0].date == now && timeline.entries[0].hourLabel == "2pm")
        #expect(timeline.entries.map(\.date) == timeline.entries.map(\.date).sorted())
        let hourly = timeline.entries.dropFirst().filter { cal.component(.minute, from: $0.date) == 0 }
        #expect(timeline.entries.dropFirst().filter { cal.component(.minute, from: $0.date) != 0 }.map(\.date) == [at(2026, 12, 1, 15, 45)])
        #expect(hourly.map(\.date) == HourlySchedule.hoursAhead(after: now, count: 24, calendar: cal))
        #expect(hourly.allSatisfy { cal.component(.minute, from: $0.date) == 0 })
        #expect(timeline.reloadAfter == at(2026, 12, 1, 15), "policy .after(next hour)")
        let three = hourly[0]
        #expect(three.hourLabel == "3pm" && hourly[1].hourLabel == "4pm" && hourly[9].hourLabel == "12am")
        #expect(three.text(.circular) == "2")
        #expect(three.text(.rectangular) == "3pm - Amika: 2 need you - Sarah, Mike")
        #expect(three.text(.corner) == "3pm" && three.showsDot)
        #expect(three.text(.inline) == "Amika • 2 need reply")
        #expect(ComplicationFamily.allCases.count == 4)
    }

    @Test func twentyFourHourClockLabels() {
        let timeline = ComplicationTimeline.build(now: now, digest: digest, calendar: cal, clock: .twentyFour)
        #expect(timeline.entries[0].hourLabel == "14:00" && timeline.entries[1].hourLabel == "15:00")
        #expect(timeline.entries[1].text(.rectangular) == "15:00 - Amika: 2 need you - Sarah, Mike")
    }

    @Test func entriesHoldCountAndFirstNamesOnly() throws {
        let response = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_watch.json"))
        let d = ComplicationDigest(digest: response, receivedAt: now)
        #expect(d.firstNames == ["Sarah", "Mike"] && d.needsReplyCount == 2)
        let timeline = ComplicationTimeline.build(now: now, digest: d, calendar: cal, clock: .twelve)
        // WidgetKit writes entries to disk: nothing but count, first names and the hour (spec 17.7).
        let stored = String(decoding: try JSONEncoder().encode(timeline.entries), as: UTF8.self)
        for secret in ["Lee", "Chen", "dinner", "code review", "sarah@example.com", "Are we still", "Ana", "Weekly News"] {
            #expect(!stored.contains(secret), "\(secret) must not be in a timeline entry")
        }
        for family in ComplicationFamily.allCases {
            #expect(!timeline.entries[1].text(family).contains("dinner"))
        }
    }

    @Test func firstNamesAreDedupedTrimmedAndAtMostTwo() {
        let d = ComplicationDigest(digestId: "x", needsReplyCount: 4, names: ["Sarah Lee", "Sarah Lee", " ", "mike@example.org", "Ana Ruiz"],
                                   receivedAt: now)
        #expect(d.firstNames == ["Sarah", "mike"])
        // Outlook/Exchange "Last, First" and dotted addresses (M3 review): first names, never "Chen," or "sarah.lee".
        let outlook = ComplicationDigest(digestId: "y", needsReplyCount: 2, names: ["Chen, Mike", "sarah.lee@corp.com"], receivedAt: now)
        #expect(outlook.firstNames == ["Mike", "sarah"])
        // A bare address in angle brackets, as some mail headers carry it (pet review): "bob", never "<bob".
        #expect(ComplicationDigest(digestId: "v", needsReplyCount: 1, names: ["<bob@example.com>", "(Ana)"], receivedAt: now).firstNames
                == ["bob", "Ana"])
        #expect(ComplicationDigest(digestId: "w", needsReplyCount: 1, names: ["Chen,", "\"Ana\" Ruiz"], receivedAt: now).firstNames
                == ["Chen", "Ana"])
        #expect(ComplicationDigest(digestId: "x", needsReplyCount: -3, names: [], receivedAt: now).needsReplyCount == 0)
    }

    @Test func entriesAfterAMissedCycleSayHowOld() {
        let entries = ComplicationTimeline.build(now: now, digest: digest, calendar: cal, clock: .twelve).entries
        #expect(entries[0].staleLabel == nil && entries[1].staleLabel == nil)  // 2:37pm, 3pm: 7 and 30 min old
        #expect(entries[2].date == at(2026, 12, 1, 15, 45) && entries[2].staleLabel == "1h ago")  // 75 min old: on time
        #expect(entries[2].text(.rectangular) == "3pm - Amika: 2 need you - Sarah, Mike · 1h ago")
        #expect(entries[3].staleLabel == "1h ago")  // 4pm: 90 min old
        #expect(entries[3].text(.rectangular) == "4pm - Amika: 2 need you - Sarah, Mike · 1h ago")
        #expect(entries[3].text(.inline) == "Amika • 2 need reply · 1h ago")
        #expect(entries[4].staleLabel == "2h ago")
    }

    /// Review probe: digest at 2:01pm, timeline at 2:05pm, then the Bridge goes down. Before the fix the 3pm entry
    /// showed the digest as current until 4pm (118 minutes old). Now the age shows from 3:16pm.
    @Test func theAgeShowsTheMinuteTheDigestGoesStale() {
        let early = ComplicationDigest(digestId: "d2", needsReplyCount: 2, names: ["Sarah Lee"], receivedAt: at(2026, 12, 1, 14, 1))
        let entries = ComplicationTimeline.build(now: at(2026, 12, 1, 14, 5), digest: early, calendar: cal, clock: .twelve).entries
        func shown(at moment: Date) -> ComplicationEntry { entries.last { $0.date <= moment }! }
        #expect(shown(at: at(2026, 12, 1, 15, 15)).staleLabel == nil)  // 74 min old
        #expect(shown(at: at(2026, 12, 1, 15, 16)).staleLabel == "1h ago")
        #expect(shown(at: at(2026, 12, 1, 15, 59)).text(.rectangular) == "3pm - Amika: 2 need you - Sarah · 1h ago")
        // For every minute of the next day, an entry on screen never hides an age over 75 minutes.
        for minute in stride(from: 0, to: 24 * 60, by: 1) {
            let moment = at(2026, 12, 1, 14, 5).addingTimeInterval(TimeInterval(minute * 60))
            let age = moment.timeIntervalSince(early.receivedAt)
            #expect((shown(at: moment).staleLabel != nil) == (age >= ComplicationTimeline.staleAfter), "\(moment)")
        }
        // No extra entry when the digest is already stale, or there is none.
        let old = ComplicationDigest(digestId: "d3", needsReplyCount: 1, names: [], receivedAt: at(2026, 12, 1, 9))
        #expect(ComplicationTimeline.build(now: now, digest: old, calendar: cal, clock: .twelve).entries.count == 25)
        #expect(ComplicationTimeline.build(now: now, digest: nil, calendar: cal, clock: .twelve).entries.count == 25)
    }

    @Test func noDigestYetIsNeverAllCaughtUp() {
        let entry = ComplicationTimeline.build(now: now, digest: nil, calendar: cal, clock: .twelve).entries[1]
        #expect(entry.needsReplyCount == nil && !entry.showsDot)
        #expect(entry.text(.rectangular) == "3pm - Amika: no digest yet")
        #expect(entry.text(.circular) == "–" && entry.text(.inline) == "Amika" && entry.text(.corner) == "3pm")
        for family in ComplicationFamily.allCases { #expect(!entry.text(family).contains("caught up")) }
    }

    @Test func allCaughtUp() {
        let d = ComplicationDigest(digestId: "z", needsReplyCount: 0, names: [], receivedAt: now)
        let entry = ComplicationTimeline.build(now: now, digest: d, calendar: cal, clock: .twelve).entries[1]
        #expect(entry.text(.rectangular) == "3pm - Amika: all caught up" && !entry.showsDot && entry.text(.circular) == "0")
    }

    @Test func placeholderAndSnapshotAreNeverEmpty() {
        let placeholder = ComplicationTimeline.placeholder(now: now, calendar: cal, clock: .twelve)
        #expect(placeholder.isSample && placeholder.text(.rectangular) == "2pm - Amika: 2 need you - Sarah, Mike")
        for family in ComplicationFamily.allCases { #expect(!placeholder.text(family).isEmpty) }
        #expect(ComplicationTimeline.snapshot(now: now, digest: digest, isPreview: true, calendar: cal, clock: .twelve).isSample)
        #expect(ComplicationTimeline.snapshot(now: now, digest: nil, isPreview: false, calendar: cal, clock: .twelve).isSample)
        let live = ComplicationTimeline.snapshot(now: now, digest: digest, isPreview: false, calendar: cal, clock: .twelve)
        #expect(!live.isSample && live.digestId == "d1" && live.date == now)
    }

    @Test func springForwardHasNoTwoAM() {
        let entries = ComplicationTimeline.build(now: at(2026, 3, 8, 0, 30), digest: digest, calendar: cal, clock: .twelve).entries
        #expect(entries.prefix(5).map(\.hourLabel) == ["12am", "1am", "3am", "4am", "5am"])
    }

    @Test func fallBackShowsEachClockHourOnce() {
        let entries = ComplicationTimeline.build(now: at(2026, 11, 1, 0, 30), digest: digest, calendar: cal, clock: .twelve).entries
        let labels = entries.dropFirst().prefix(4).map(\.hourLabel)
        #expect(labels == ["1am", "2am", "3am", "4am"])
        #expect(zip(entries, entries.dropFirst()).allSatisfy { $1.date > $0.date })
    }

    @Test func aPlanMadeDuringTheFirstOneAMDoesNotGiveTheSecond() {
        let utc = m3Cal("UTC")
        let firstOne = utc.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 5, minute: 30))!  // 1:30am EDT
        let secondOne = utc.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 6, minute: 30))!  // 1:30am EST
        let twoEST = utc.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 7))!
        #expect(HourlySchedule.hoursAhead(after: firstOne, count: 2, calendar: cal).first == twoEST)
        #expect(HourlySchedule.hoursAhead(after: secondOne, count: 2, calendar: cal).first == twoEST)
        #expect(m3Hours(HourlySchedule.hoursAhead(after: at(2026, 11, 1, 0, 30), count: 3, calendar: cal), cal) == [1, 2, 3])
        #expect(HourlySchedule.hoursAhead(after: now, count: 24, calendar: cal) == HourlySchedule.nextHours(after: now, count: 24, calendar: cal))
        let entries = ComplicationTimeline.build(now: firstOne, digest: digest, calendar: cal, clock: .twelve).entries
        #expect(entries.prefix(3).map(\.hourLabel) == ["1am", "2am", "3am"])
    }

    @Test func travelRelabelsTheHoursInTheNewZone() {
        let tokyo = ComplicationTimeline.build(now: now, digest: digest, calendar: m3Cal("Asia/Tokyo"), clock: .twelve).entries
        #expect(tokyo[0].hourLabel == "4am" && tokyo[1].hourLabel == "5am")  // 2:37pm New York = 4:37am Tokyo
        let kolkata = m3Cal("Asia/Kolkata")  // UTC+5:30: local :00 is UTC :30
        let entries = ComplicationTimeline.build(now: now, digest: digest, calendar: kolkata, clock: .twentyFour).entries
        #expect(entries[0].hourLabel == "01:00" && entries[1].hourLabel == "02:00")
        #expect(kolkata.component(.minute, from: entries[1].date) == 0 && m3Cal("UTC").component(.minute, from: entries[1].date) == 30)
    }
}

@Suite("Complication reload guard (spec 17.7)")
struct ComplicationReloadGuardTests {
    let ny = TimeZone(identifier: "America/New_York")!
    let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    let start = at(2026, 12, 1, 15)

    /// Feeds (digest id, zone, clock, seconds after start) and returns each answer.
    func answers(_ guardian: inout ComplicationReloadGuard, _ calls: [(String, TimeZone, HourClock, TimeInterval)]) -> [Bool] {
        calls.map { guardian.shouldReload(digestId: $0.0, timeZone: $0.1, clock: $0.2, now: start.addingTimeInterval($0.3)) }
    }

    @Test func onlyWhenTheDigestChanged() {
        var guardian = ComplicationReloadGuard()
        let result = answers(&guardian, [("a", ny, .twelve, 0), ("a", ny, .twelve, 60), ("b", ny, .twelve, 120)])
        #expect(result == [true, false, true])
    }

    @Test func atMostFourAnHourAndARefusedOneComesLater() {
        var guardian = ComplicationReloadGuard()
        let burst = answers(&guardian, ["a", "b", "c", "d", "e"].enumerated().map { ($1, ny, .twelve, Double($0) * 120) })
        #expect(burst == [true, true, true, true, false])
        let later = answers(&guardian, [("e", ny, .twelve, 3599), ("e", ny, .twelve, 3600), ("e", ny, .twelve, 3700)])
        #expect(later == [false, true, false])
    }

    @Test func travelOrAClockChangeReloads() {
        var guardian = ComplicationReloadGuard()
        let result = answers(&guardian, [("a", ny, .twelve, 0), ("a", tokyo, .twelve, 60), ("a", tokyo, .twentyFour, 120),
                                         ("a", tokyo, .twentyFour, 180)])
        #expect(result == [true, true, true, false])
    }

    @Test func survivesARelaunch() throws {
        var guardian = ComplicationReloadGuard()
        _ = answers(&guardian, [("a", ny, .twelve, 0)])
        var restored = try JSONDecoder().decode(ComplicationReloadGuard.self, from: try JSONEncoder().encode(guardian))
        #expect(restored == guardian)
        #expect(answers(&restored, [("a", ny, .twelve, 60)]) == [false])
    }
}

@Suite("Hourly notifications (spec 4.4, 16.3)")
struct HourlyNotificationPlanTests {
    let cal = newYork()
    let now = at(2026, 12, 1, 14, 37)
    let summary = "You have 2 that need you: Sarah about dinner, Mike about code."
    var digest: HourlyDigestInfo { HourlyDigestInfo(summary: summary, needsReplyCount: 2, receivedAt: at(2026, 12, 1, 14, 30)) }
    var noQuiet: AmikaSettings {
        var s = AmikaSettings()
        s.quietHours.enabled = false
        return s
    }

    func plan(_ settings: AmikaSettings = AmikaSettings(), after: Date? = nil, hours: Int = 24, mute: HourlyMute? = nil,
              calendar: Calendar? = nil) -> [HourlySlot] {
        HourlyNotificationPlan.plan(after: after ?? now, hours: hours, calendar: calendar ?? cal, clock: .twelve,
                                    settings: settings, mute: mute, digest: digest)
    }

    @Test func aDayOfHoursWithQuietHoursSilent() {
        let slots = plan()
        #expect(slots.count == 24)
        let notified = slots.filter { $0.notification != nil }
        let silent = slots.filter { $0.notification == nil }
        #expect(m3Hours(notified.map(\.date), cal) == [15, 16, 17, 18, 19, 20, 21, 22, 7, 8, 9, 10, 11, 12, 13, 14])
        #expect(m3Hours(silent.map(\.date), cal) == [23, 0, 1, 2, 3, 4, 5, 6])
        #expect(silent.allSatisfy { $0.silentReason == "quiet hours" } && notified.allSatisfy { $0.silentReason.isEmpty })
    }

    @Test func theNextHourQuotesTheDigestLaterOnesDoNot() throws {
        let notes = plan().compactMap(\.notification)
        let first = try #require(notes.first)
        #expect(first.title == "Amika" && first.body == "It's 3pm. \(summary)")
        #expect(first.threadIdentifier == "amika-hourly" && first.categoryIdentifier == "amika.hourly")
        #expect(first.haptic == .alert && first.playsSound)
        #expect(first.actions.map(\.title) == ["Open Digest", "Snooze 1h", "Mute Hourly Today"])
        #expect(HourlyNotificationAction.allCases.filter(\.opensApp) == [.openDigest])
        #expect(notes[1].body == "It's 4pm. Tap for your digest.", "a 90-minute-old digest is not quoted as new")
        #expect(notes[1].haptic == .click, "an old digest's count does not buzz as a new NEEDS REPLY (spec 19.2)")
        #expect(notes[1].nothingNew && !first.nothingNew, "wrist part 1: an hour with nothing new is the light tap")
    }

    @Test func atMostOnePerHourWithUniqueIds() {
        let notes = plan(noQuiet, hours: 64).compactMap(\.notification)
        #expect(notes.count == 64)
        #expect(Set(notes.map(\.identifier)).count == notes.count)
        let hours = notes.map { HourlyMute.dayKey($0.fireDate, calendar: cal) + "-\(cal.component(.hour, from: $0.fireDate))" }
        #expect(Set(hours).count == hours.count)
        #expect(notes.first?.identifier == "amika-hourly-2026-12-01T20:00:00Z")
        #expect(plan(noQuiet, hours: 500).count == HourlyNotificationPlan.maxPending)
    }

    @Test func togglesShapeTheText() throws {
        var timeOff = AmikaSettings()
        timeOff.hourlyTimeVoice = false
        let notes = plan(timeOff).compactMap(\.notification)
        #expect(notes[0].body == summary && notes[1].body == "Your 4pm digest - tap to open.")
        var digestOff = AmikaSettings()
        digestOff.hourlyDigest = false
        #expect(plan(digestOff).compactMap(\.notification)[0].body == "It's 3pm.")
        var bothOff = AmikaSettings()
        bothOff.hourlyTimeVoice = false
        bothOff.hourlyDigest = false
        #expect(plan(bothOff).allSatisfy { $0.notification == nil && $0.silentReason == "hourly off" })
        var hapticsOff = AmikaSettings()
        hapticsOff.haptics = false
        let quiet = try #require(plan(hapticsOff).compactMap(\.notification).first)
        #expect(!quiet.playsSound && quiet.haptic == nil)
    }

    @Test func snoozeReallySkipsTheNextHourly() throws {
        let mute = HourlyNotificationPlan.apply(.snooze1h, now: at(2026, 12, 1, 15, 5), calendar: cal, mute: nil)
        let slots = plan(noQuiet, after: at(2026, 12, 1, 15, 5), mute: mute)
        #expect(slots[0].notification == nil && slots[0].silentReason == "snoozed or muted today")
        #expect(cal.component(.hour, from: slots[0].date) == 16 && slots[1].notification != nil)
        let policy = HourlyPolicy.decide(at: at(2026, 12, 1, 16), calendar: cal, settings: noQuiet, mute: mute,
                                         conditions: DeviceConditions(), needsReply: 2)
        #expect(!policy.speak && policy.haptics.isEmpty)
    }

    @Test func snoozeTappedRightOnTheHourStillCoversTheNextOne() {
        let mute = HourlyNotificationPlan.apply(.snooze1h, now: at(2026, 12, 1, 15), calendar: cal, mute: nil)
        #expect(mute?.isSilenced(at: at(2026, 12, 1, 16), calendar: cal) == true)
        #expect(mute?.isSilenced(at: at(2026, 12, 1, 17), calendar: cal) == false)
    }

    @Test func snoozeOnAFallBackNightCoversTheNextHourlyNinetyMinutesAway() {
        let utc = m3Cal("UTC")
        let half = utc.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 5, minute: 30))!  // 1:30am EDT
        let twoEST = utc.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 7))!  // 2am EST, 90 min later
        let mute = HourlyNotificationPlan.apply(.snooze1h, now: half, calendar: cal, mute: nil)
        #expect(mute?.isSilenced(at: twoEST, calendar: cal) == true)
        let slots = plan(noQuiet, after: half, mute: mute)
        #expect(slots[0].date == twoEST && slots[0].notification == nil && slots[1].notification != nil)
    }

    @Test func muteTodaySilencesTheRestOfTheDayOnly() throws {
        let mute = HourlyNotificationPlan.apply(.muteToday, now: at(2026, 12, 1, 15, 5), calendar: cal, mute: nil)
        let slots = plan(after: at(2026, 12, 1, 15, 5), mute: mute)
        let first = try #require(slots.first { $0.notification != nil })
        #expect(first.date == at(2026, 12, 2, 7), "tomorrow after quiet hours")
        #expect(slots.filter { cal.component(.day, from: $0.date) == 1 }.allSatisfy { $0.silentReason == "snoozed or muted today" })
    }

    @Test func actionsKeepTheOtherFieldAndOpenDigestChangesNothing() {
        let t = at(2026, 12, 1, 15, 5)
        let muted = HourlyNotificationPlan.apply(.muteToday, now: t, calendar: cal, mute: nil)
        let both = HourlyNotificationPlan.apply(.snooze1h, now: t + 10, calendar: cal, mute: muted)
        #expect(both?.mutedDay == "2026-12-01" && both?.snoozedUntil != nil && both?.updatedAt == t + 10)
        #expect(HourlyNotificationPlan.apply(.openDigest, now: t + 20, calendar: cal, mute: both) == both)
        #expect(HourlyNotificationPlan.apply(.openDigest, now: t, calendar: cal, mute: nil) == nil)
    }

    @Test func dstDaysNeitherSkipNorDoubleAnHour() {
        let spring = plan(noQuiet, after: at(2026, 3, 8, 0, 30), hours: 4).compactMap(\.notification)
        #expect(spring.map { TimeText.spoken($0.fireDate, calendar: cal, clock: .twelve) } == ["1am", "3am", "4am", "5am"])
        let fall = plan(noQuiet, after: at(2026, 11, 1, 0, 30), hours: 4).compactMap(\.notification)
        let labels = fall.map { TimeText.spoken($0.fireDate, calendar: cal, clock: .twelve) }
        #expect(labels == ["1am", "2am", "3am", "4am"])
    }

    @Test func travelFollowsTheNewZoneAndItsQuietHours() throws {
        let tokyo = m3Cal("Asia/Tokyo")  // now = 4:37am in Tokyo: 5am and 6am are quiet
        let slots = plan(after: now, calendar: tokyo)
        let first = try #require(slots.first { $0.notification != nil })
        #expect(tokyo.component(.hour, from: first.date) == 7 && tokyo.component(.minute, from: first.date) == 0)
        #expect(first.notification?.body.hasPrefix("Good morning. It's 7am.") == true)  // first hour after quiet hours
        let kolkata = m3Cal("Asia/Kolkata")
        #expect(plan(noQuiet, calendar: kolkata).allSatisfy { kolkata.component(.minute, from: $0.date) == 0 })
    }
}

@Suite("Background refresh planner (spec 2.4, 4.4, 16.3, 18.6, 21.4)")
struct BackgroundRefreshPlannerTests {
    let cal = newYork()

    @Test func budgets() {
        #expect(BackgroundRefreshPlanner.perHour(device: .watch, lowPower: false) == 4)
        #expect(BackgroundRefreshPlanner.perHour(device: .watch, lowPower: true) == 1)
        #expect(BackgroundRefreshPlanner.perHour(device: .phone, lowPower: false) == 2)
        #expect(BackgroundRefreshPlanner.perHour(device: .phone, lowPower: false, cellular: true) == 1)
        #expect(BackgroundRefreshPlanner.perHour(device: .phone, lowPower: true) == 1)
        #expect(BackgroundRefreshPlanner.slotMinutes(perHour: 4) == [0, 15, 30, 45])
        #expect(BackgroundRefreshPlanner.slotMinutes(perHour: 2) == [0, 30] && BackgroundRefreshPlanner.slotMinutes(perHour: 1) == [0])
    }

    @Test func nextSlotIsStrictlyAhead() {
        func next(_ date: Date, lowPower: Bool = false, device: RefreshDevice = .watch) -> Date {
            BackgroundRefreshPlanner.nextRefresh(after: date, device: device, lowPower: lowPower, calendar: cal)
        }
        #expect(next(at(2026, 12, 1, 14, 37)) == at(2026, 12, 1, 14, 45))
        #expect(next(at(2026, 12, 1, 14, 45)) == at(2026, 12, 1, 15), "a refresh running on its slot asks for the next one")
        #expect(next(at(2026, 12, 1, 14, 37), lowPower: true) == at(2026, 12, 1, 15))
        #expect(next(at(2026, 12, 1, 14, 37), device: .phone) == at(2026, 12, 1, 15))
        #expect(next(at(2026, 12, 1, 14, 7), device: .phone) == at(2026, 12, 1, 14, 30))
    }

    @Test func refreshesThatRanBunchedUpPushTheNextOneOut() {
        let even = [10, 20, 30, 40].map { at(2026, 12, 1, 14, $0) }
        #expect(BackgroundRefreshPlanner.nextRefresh(after: at(2026, 12, 1, 14, 41), device: .watch, lowPower: false,
                                                     recentRuns: even, calendar: cal) == at(2026, 12, 1, 15, 15))
        let bunched = [29, 30, 31, 32].map { at(2026, 12, 1, 14, $0) }
        #expect(BackgroundRefreshPlanner.nextRefresh(after: at(2026, 12, 1, 14, 33), device: .watch, lowPower: false,
                                                     recentRuns: bunched, calendar: cal) == at(2026, 12, 1, 15, 30))
        let old = [at(2026, 12, 1, 12)]
        #expect(BackgroundRefreshPlanner.nextRefresh(after: at(2026, 12, 1, 14, 33), device: .watch, lowPower: true,
                                                     recentRuns: old, calendar: cal) == at(2026, 12, 1, 15))
    }

    func checkRollingHours(_ dates: [Date], max: Int) -> Bool {
        dates.allSatisfy { start in dates.filter { $0 >= start && $0.timeIntervalSince(start) < 3600 }.count <= max }
    }

    @Test(arguments: [(2026, 12, 1), (2026, 3, 8), (2026, 11, 1)])
    func alwaysOneAheadAndNeverOverBudget(day: (Int, Int, Int)) {
        let start = at(day.0, day.1, day.2, 0, 7)
        let normal = BackgroundRefreshPlanner.upcoming(after: start, count: 100, device: .watch, lowPower: false, calendar: cal)
        #expect(normal.first! > start && zip(normal, normal.dropFirst()).allSatisfy { $1.timeIntervalSince($0) == 900 })
        #expect(checkRollingHours(normal, max: 4))
        let low = BackgroundRefreshPlanner.upcoming(after: start, count: 30, device: .watch, lowPower: true, calendar: cal)
        #expect(zip(low, low.dropFirst()).allSatisfy { $1.timeIntervalSince($0) == 3600 })
        #expect(low.allSatisfy { cal.component(.minute, from: $0) == 0 } && checkRollingHours(low, max: 1))
    }

    @Test func springForwardSkipsTheMissingHourFallBackWalksTheRepeatedOne() {
        let spring = BackgroundRefreshPlanner.upcoming(after: at(2026, 3, 8, 0, 50), count: 3, device: .watch, lowPower: true, calendar: cal)
        #expect(m3Hours(spring, cal) == [1, 3, 4])
        let fall = BackgroundRefreshPlanner.upcoming(after: at(2026, 11, 1, 0, 50), count: 3, device: .watch, lowPower: true, calendar: cal)
        #expect(m3Hours(fall, cal) == [1, 1, 2], "1am EDT, 1am EST, 2am EST: an hour apart each")
    }

    @Test func halfHourZonesUseTheLocalQuarterHours() {
        let kolkata = m3Cal("Asia/Kolkata")
        let dates = BackgroundRefreshPlanner.upcoming(after: at(2026, 12, 1, 14, 37), count: 8, device: .watch, lowPower: false,
                                                      calendar: kolkata)
        #expect(dates.allSatisfy { [0, 15, 30, 45].contains(kolkata.component(.minute, from: $0)) })
    }
}
