import Foundation
import Testing
@testable import AmikaCore

func newYork() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "America/New_York")!
    return c
}

func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0, _ calendar: Calendar = newYork()) -> Date {
    calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
}

@Suite("Spoken and shown time (spec 16.7)")
struct TimeTextTests {
    let cal = newYork()

    @Test func twelveAndTwentyFourHour() {
        #expect(TimeText.spoken(at(2026, 12, 1, 15), calendar: cal, clock: .twelve) == "3pm")
        #expect(TimeText.spoken(at(2026, 12, 1, 15), calendar: cal, clock: .twentyFour) == "15:00")
        #expect(TimeText.spoken(at(2026, 12, 1, 0), calendar: cal, clock: .twelve) == "12am")
        #expect(TimeText.spoken(at(2026, 12, 1, 12), calendar: cal, clock: .twelve) == "12pm")
        #expect(TimeText.spoken(at(2026, 12, 1, 9, 5), calendar: cal, clock: .twelve) == "9:05am")
        #expect(TimeText.spoken(at(2026, 12, 1, 9, 5), calendar: cal, clock: .twentyFour) == "09:05")
    }

    @Test func localePicksTheClock() {
        #expect(HourClock.preferred(locale: Locale(identifier: "en_US")) == .twelve)
        #expect(HourClock.preferred(locale: Locale(identifier: "en_GB")) == .twentyFour)
        #expect(HourClock.preferred(locale: Locale(identifier: "de_DE")) == .twentyFour)
    }

    @Test func hourlyAnnouncementFollowsTheToggles() {
        let date = at(2026, 12, 1, 15)
        let summary = "You have 2 that need you: Sarah about dinner, Mike about code."
        #expect(TimeText.hourlyAnnouncement(at: date, calendar: cal, clock: .twelve, includeTime: true, digestSummary: summary)
                == "It's 3pm. You have 2 that need you: Sarah about dinner, Mike about code.")
        #expect(TimeText.hourlyAnnouncement(at: date, calendar: cal, clock: .twelve, includeTime: true, digestSummary: nil) == "It's 3pm.")
        #expect(TimeText.hourlyAnnouncement(at: date, calendar: cal, clock: .twentyFour, includeTime: false, digestSummary: summary) == summary)
    }

    @Test func digestHeaderAndDateLine() {
        #expect(TimeText.digestHeader(at: at(2026, 12, 1, 14, 37), needsReply: 2, calendar: cal, clock: .twelve) == "2pm Digest - 2 need you")
        #expect(TimeText.digestHeader(at: at(2026, 12, 1, 14), needsReply: 1, calendar: cal, clock: .twelve) == "2pm Digest - 1 needs you")
        #expect(TimeText.digestHeader(at: at(2026, 12, 1, 14), needsReply: 0, calendar: cal, clock: .twentyFour) == "14:00 Digest - All caught up")
        #expect(TimeText.shortDate(at(2026, 12, 1, 14), calendar: cal, locale: Locale(identifier: "en_US")) == "Tue, Dec 1")
    }

    @Test func timeAgo() {
        let now = at(2026, 12, 1, 15)
        #expect(TimeText.ago(now.addingTimeInterval(-30), now: now) == "now")
        #expect(TimeText.ago(now.addingTimeInterval(-5 * 60), now: now) == "5m")
        #expect(TimeText.ago(now.addingTimeInterval(-2 * 3600), now: now) == "2h")
        #expect(TimeText.ago(now.addingTimeInterval(-3 * 86_400), now: now) == "3d")
        #expect(TimeText.ago(now.addingTimeInterval(60), now: now) == "now")
    }
}

@Suite("Hourly schedule (spec 4.3, 16.7)")
struct HourlyScheduleTests {
    @Test func twentyFourEntriesOnTheHour() {
        let cal = newYork()
        let hours = HourlySchedule.nextHours(after: at(2026, 12, 1, 14, 37), calendar: cal)
        #expect(hours.count == 24 && hours.first == at(2026, 12, 1, 15))
        #expect(hours.allSatisfy { cal.component(.minute, from: $0) == 0 && cal.component(.second, from: $0) == 0 })
        #expect(zip(hours, hours.dropFirst()).allSatisfy { $1.timeIntervalSince($0) == 3600 })
    }

    @Test func exactlyOnTheHourMeansTheNextOne() {
        #expect(HourlySchedule.nextHours(after: at(2026, 12, 1, 15), count: 1, calendar: newYork()) == [at(2026, 12, 1, 16)])
    }

    @Test func springForwardSkipsTheHourThatDoesNotExist() {
        let cal = newYork()  // 2026-03-08 02:00 EST -> 03:00 EDT
        let hours = HourlySchedule.nextHours(after: at(2026, 3, 8, 0, 30), count: 4, calendar: cal)
        #expect(hours.map { cal.component(.hour, from: $0) } == [1, 3, 4, 5])
        #expect(hours.allSatisfy { cal.component(.minute, from: $0) == 0 })
    }

    @Test func fallBackNeitherSkipsNorRepeatsAClockHour() {
        let cal = newYork()  // 2026-11-01 02:00 EDT -> 01:00 EST
        let hours = HourlySchedule.nextHours(after: at(2026, 11, 1, 0, 30), count: 4, calendar: cal)
        let labels = hours.map { cal.component(.hour, from: $0) }
        #expect(Set(labels).count == labels.count, "a clock hour said twice: \(labels)")
        #expect(labels.first == 1 && labels.contains(2) && labels.contains(3))
        #expect(zip(hours, hours.dropFirst()).allSatisfy { $1 > $0 })
    }

    @Test func travelUsesTheNewTimeZone() {
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        var kolkata = Calendar(identifier: .gregorian)
        kolkata.timeZone = TimeZone(identifier: "Asia/Kolkata")!  // UTC+5:30: local :00 is not UTC :00
        let now = at(2026, 12, 1, 14, 37)
        #expect(tokyo.component(.minute, from: HourlySchedule.nextHours(after: now, count: 1, calendar: tokyo)[0]) == 0)
        #expect(kolkata.component(.minute, from: HourlySchedule.nextHours(after: now, count: 1, calendar: kolkata)[0]) == 0)
    }
}

@Suite("Quiet hours, settings, mute")
struct SettingsTests {
    let cal = newYork()

    @Test func defaultQuietHoursWrapMidnight() {
        let q = QuietHours()
        #expect(q.contains(at(2026, 12, 1, 23), calendar: cal) && q.contains(at(2026, 12, 2, 0), calendar: cal))
        #expect(q.contains(at(2026, 12, 2, 6, 59), calendar: cal))
        #expect(!q.contains(at(2026, 12, 2, 7), calendar: cal) && !q.contains(at(2026, 12, 1, 22, 59), calendar: cal))
    }

    @Test func daytimeWindowEqualEndsAndDisabled() {
        let lunch = QuietHours(start: ClockTime(hour: 12, minute: 0), end: ClockTime(hour: 13, minute: 0))
        #expect(lunch.contains(at(2026, 12, 1, 12, 30), calendar: cal) && !lunch.contains(at(2026, 12, 1, 13), calendar: cal))
        #expect(!QuietHours(start: ClockTime(hour: 9, minute: 0), end: ClockTime(hour: 9, minute: 0)).contains(at(2026, 12, 1, 9), calendar: cal))
        #expect(!QuietHours(enabled: false).contains(at(2026, 12, 2, 1), calendar: cal))
    }

    @Test func clockTimeParsing() {
        #expect(ClockTime("07:30") == ClockTime(hour: 7, minute: 30) && ClockTime("7:5")?.text == "07:05")
        #expect(ClockTime("24:00") == nil && ClockTime("noon") == nil)
    }

    @Test func specDefaults() {
        let s = AmikaSettings()
        #expect(s.hourlyTimeVoice && s.hourlyDigest && s.voice && s.manualLook && !s.autoLook && !s.healthContext)
        #expect(s.quietHours.start.text == "23:00" && s.quietHours.end.text == "07:00" && s.voiceSpeed == .normal && !s.iMessage)
    }

    @Test func settingsDictionaryRoundTrips() {
        var s = AmikaSettings()
        s.quietHours = QuietHours(enabled: false, start: ClockTime(hour: 22, minute: 15), end: ClockTime(hour: 6, minute: 45))
        s.hapticsOnly = true
        s.outlook = false
        s.voiceSpeed = .slow
        #expect(AmikaSettings(wc: s.wcDictionary()) == s)
        #expect(s.wcDictionary()["quiet_start"] as? String == "22:15")
    }

    @Test func snoozeAndMuteToday() {
        let now = at(2026, 12, 1, 15)
        let snooze = HourlyMute(snoozedUntil: at(2026, 12, 1, 16, 1), updatedAt: now)
        #expect(snooze.isSilenced(at: at(2026, 12, 1, 16), calendar: cal) && !snooze.isSilenced(at: at(2026, 12, 1, 17), calendar: cal))
        let mute = HourlyMute(mutedDay: HourlyMute.dayKey(now, calendar: cal), updatedAt: now)
        #expect(mute.isSilenced(at: at(2026, 12, 1, 23), calendar: cal) && !mute.isSilenced(at: at(2026, 12, 2, 8), calendar: cal))
        let later = HourlyMute(updatedAt: now.addingTimeInterval(10))
        #expect(HourlyMute.latest(mute, later) == later && HourlyMute.latest(later, mute) == later)
    }
}

@Suite("Hourly policy (spec 4.4, 16.3, 18.9)")
struct HourlyPolicyTests {
    let cal = newYork()
    let afternoon = at(2026, 12, 1, 15)

    func decide(_ settings: AmikaSettings = AmikaSettings(), conditions: DeviceConditions = DeviceConditions(),
                at date: Date? = nil, mute: HourlyMute? = nil, needsReply: Int = 2) -> HourlyAction {
        HourlyPolicy.decide(at: date ?? afternoon, calendar: cal, settings: settings, mute: mute, conditions: conditions, needsReply: needsReply)
    }

    @Test func normalHourSpeaksAndTaps() {
        #expect(decide() == HourlyAction(speak: true, haptics: [.alert], showText: true, reason: ""))
        #expect(decide(needsReply: 0).haptics == [.notification])
    }

    @Test func quietHoursFocusTheaterAreSilent() {
        #expect(decide(at: at(2026, 12, 2, 0)) == HourlyAction(speak: false, haptics: [], showText: true, reason: "quiet hours"))
        #expect(decide(conditions: DeviceConditions(focusActive: true)).haptics.isEmpty && !decide(conditions: DeviceConditions(focusActive: true)).speak)
        #expect(decide(conditions: DeviceConditions(theaterMode: true)).reason == "theater mode")
        #expect(decide(mute: HourlyMute(snoozedUntil: afternoon.addingTimeInterval(60), updatedAt: afternoon)).reason == "snoozed or muted today")
    }

    @Test func workoutAndWaterLockTapButDoNotSpeak() {
        let workout = decide(conditions: DeviceConditions(workoutActive: true))
        #expect(!workout.speak && workout.haptics == [.alert] && workout.reason == "workout")
        var override = AmikaSettings()
        override.voiceDuringWorkout = true
        #expect(decide(override, conditions: DeviceConditions(workoutActive: true)).speak)
        #expect(!decide(conditions: DeviceConditions(waterLock: true)).speak && decide(conditions: DeviceConditions(waterLock: true)).reason == "water lock")
    }

    @Test func hapticsOnlyPatterns() {
        var s = AmikaSettings()
        s.hapticsOnly = true
        #expect(decide(s).haptics == [.alert, .alert, .alert] && !decide(s).speak)
        #expect(decide(s, needsReply: 0).haptics == [.notification])
    }

    @Test func voiceOffHapticsOffVoiceOver() {
        var s = AmikaSettings()
        s.voice = false
        #expect(!decide(s).speak && decide(s).showText)
        s.voice = true
        s.haptics = false
        #expect(decide(s).haptics.isEmpty && decide(s).speak)
        #expect(!decide(conditions: DeviceConditions(voiceOverRunning: true)).speak)
        var both = AmikaSettings()
        both.voiceWithVoiceOver = true
        #expect(decide(both, conditions: DeviceConditions(voiceOverRunning: true)).speak)
    }

    @Test func bothHourlyTogglesOffMeansNothing() {
        var s = AmikaSettings()
        s.hourlyTimeVoice = false
        s.hourlyDigest = false
        #expect(decide(s).reason == "hourly off" && !decide(s).speak)
    }

    @Test func refreshBudgetAndDigestCache() {
        #expect(HourlyPolicy.refreshesPerHour(conditions: DeviceConditions()) == 4)
        #expect(HourlyPolicy.refreshesPerHour(conditions: DeviceConditions(lowPower: true)) == 1)
        #expect(HourlyPolicy.shouldFetchDigest(lastFetch: nil, now: afternoon, force: false))
        #expect(!HourlyPolicy.shouldFetchDigest(lastFetch: afternoon.addingTimeInterval(-14 * 60), now: afternoon, force: false))
        #expect(HourlyPolicy.shouldFetchDigest(lastFetch: afternoon.addingTimeInterval(-15 * 60), now: afternoon, force: false))
        #expect(HourlyPolicy.shouldFetchDigest(lastFetch: afternoon, now: afternoon, force: true))
    }
}
