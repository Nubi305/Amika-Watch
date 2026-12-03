import Foundation
import Testing
@testable import AmikaCore

// docs/reviews/v15-hourly.md: one test per blocking finding (B1-B4) and per non-blocking one fixed in AmikaCore.

private func clip(_ hour: Date, voice: String, at stamp: TimeInterval = 1) -> HourlyClipMeta {
    HourlyClipMeta(id: "c\(stamp)", timestamp: stamp, hourStart: hour.timeIntervalSince1970,
                   fileName: HourlyRuntime.clipFileName(for: hour), text: "It's 4pm.", durationMs: 600, voice: voice, digestId: "d1")
}

@Suite("Review of v15-hourly: blocking findings")
struct HourlyReviewTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00

    func report(at date: Date, charging: Bool, mute: HourlyMute? = nil) -> WatchStateReport {
        WatchStateReport(id: "r", timestamp: date.timeIntervalSince1970, charging: charging, batteryLevel: 0.5, mute: mute)
    }

    func phone(now: Date, paired: Bool = true, report: WatchStateReport?, mute: HourlyMute? = nil,
               digest: HourlyDigestInfo? = nil) -> [HourlyNotification] {
        HourlyRuntime.phoneNotifications(now: now, hours: 12, calendar: cal, clock: .twelve, settings: settings, phoneMute: mute,
                                         digest: digest, watchPaired: paired, watchAppInstalled: paired, lastReport: report)
    }

    func hours(_ notes: [HourlyNotification]) -> [Int] { notes.map { cal.component(.hour, from: $0.fireDate) } }

    // B1: a chime ("tone") clip is not her voice: never played as her line, never the iPhone's sound.
    @Test func aToneClipIsTreatedAsNoClip() {
        let now = at(2026, 12, 1, 15, 45)
        let note = HourlyNotificationPlan.notifications(after: now, hours: 1, calendar: cal, clock: .twelve, settings: settings,
                                                        mute: nil, digest: nil)[0]
        let tone = clip(note.fireDate, voice: "tone")
        #expect(HourlyRuntime.clip(for: note.fireDate, in: [tone]) == nil)
        // No digest: nothing new, so no chime either (wrist part 1); never the tone as her line.
        #expect(HourlyRuntime.sound(for: note, speaks: true, clips: [tone], customSounds: true) == .silent)
        #expect(HourlyRuntime.body(for: note, clips: [tone]) == note.body)
        let voiced = clip(note.fireDate, voice: "amika", at: 0)
        #expect(HourlyRuntime.clip(for: note.fireDate, in: [tone, voiced]) == voiced)  // an older voiced clip still wins
        #expect(HourlyRuntime.isSpoken(voiced) && !HourlyRuntime.isSpoken(tone))
    }

    // B2: the iPhone books its own hours ahead (12, not 1), from 2 h after the Watch's last on-wrist report, so a
    // Watch that dies or is left at home still leaves an hourly on the iPhone.
    @Test func theIPhonePreBooksHoursTheWatchMayNotCover() {
        let onWrist = report(at: at(2026, 12, 1, 13, 45), charging: false)
        #expect(hours(phone(now: at(2026, 12, 1, 14, 0), report: onWrist)) == [16, 17, 18, 19, 20, 21, 22])  // 12 h to 2am; 23-06 quiet
        // The Watch died at 2pm: nothing new arrives, the iPhone's hours from 4pm are still booked.
        #expect(hours(phone(now: at(2026, 12, 1, 16, 5), report: onWrist)).first == 17)
        // A fresh on-wrist report moves the start out (the nearer ones are removed by the caller as stale ids).
        #expect(hours(phone(now: at(2026, 12, 1, 15, 45), report: report(at: at(2026, 12, 1, 15, 45), charging: false))).first == 18)
        // Charging (off the wrist) or no Watch at all: every hour, starting with the next.
        #expect(hours(phone(now: at(2026, 12, 1, 15, 45), report: report(at: at(2026, 12, 1, 15, 45), charging: true))).first == 16)
        #expect(hours(phone(now: at(2026, 12, 1, 15, 45), paired: false, report: nil)).first == 16)
        #expect(phone(now: at(2026, 12, 1, 15, 45), paired: false, report: nil).count == 7)
        // Never heard from the Watch: from 2 h on, like a report made now.
        #expect(hours(phone(now: at(2026, 12, 1, 15, 45), report: nil)).first == 18)
        #expect(phone(now: at(2026, 12, 1, 15, 45), report: nil).allSatisfy {
            HourlyRuntime.phoneIdentifier(for: $0.fireDate).hasPrefix(HourlyRuntime.phonePrefix)
        })
    }

    // B3: Snooze and Mute Today made on the Watch reach the iPhone's plan (in watch_state) and silence it there too.
    @Test func theWatchsMuteSilencesTheIPhone() {
        let now = at(2026, 12, 1, 17, 45)
        let muted = HourlyNotificationPlan.apply(.muteToday, now: at(2026, 12, 1, 15, 0), calendar: cal, mute: nil)
        #expect(hours(phone(now: now, report: report(at: now, charging: true))).first == 18)
        #expect(phone(now: now, report: report(at: now, charging: true, mute: muted)).filter {
            cal.isDate($0.fireDate, inSameDayAs: now)
        }.isEmpty)
        // The iPhone's own Snooze (its notification's action) counts too; the newer of the two wins.
        let snoozed = HourlyNotificationPlan.apply(.snooze1h, now: now, calendar: cal, mute: nil)
        #expect(hours(phone(now: now, report: report(at: now, charging: true), mute: snoozed)).first == 19)
        // And the render step does not make a clip for a muted hour.
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: muted, existing: []) == nil)
        // The report carries the mute both ways.
        let r = report(at: now, charging: true, mute: muted)
        #expect(WatchStateReport(dictionary: r.dictionary()) == r)
    }

    // B4: the digest's age is when the Bridge last answered, not "now": a failed refresh keeps the old time.
    @Test func aDigestKeptAfterAFailedRefreshIsNotReadAsFresh() {
        let nine = at(2026, 12, 1, 9, 0)
        let evening = at(2026, 12, 1, 17, 45)
        #expect(HourlyRuntime.digestConfirmedAt(previous: nine, refreshSucceeded: false, now: evening) == nine)
        #expect(HourlyRuntime.digestConfirmedAt(previous: nine, refreshSucceeded: true, now: evening) == evening)
        #expect(HourlyRuntime.digestConfirmedAt(previous: nil, refreshSucceeded: false, now: evening) == nil)
        let summary = "You have 2 that need you: Sarah about dinner, Mike about code."
        let old = HourlyDigestInfo(summary: summary, needsReplyCount: 2,
                                   receivedAt: HourlyRuntime.digestConfirmedAt(previous: nine, refreshSucceeded: false, now: evening)!)
        let body = phone(now: evening, report: report(at: evening, charging: true), digest: old).first?.body ?? ""
        #expect(body.hasPrefix("It's 6pm"))
        #expect(!body.contains("Sarah"))
    }
}

@Suite("Review of v15-hourly: non-blocking fixes in AmikaCore")
struct HourlyReviewNonBlockingTests {
    // 6: the Bridge counts code points (max 300); the request is cut by Unicode scalars, not graphemes.
    @Test func theLineIsCutToThreeHundredScalars() {
        let flags = String(repeating: "\u{1F1FA}\u{1F1F8}", count: 300)  // 300 graphemes, 600 scalars
        let request = HourlyClipRequest(text: flags, hour: Date(timeIntervalSince1970: 0), timeZone: .gmt)
        #expect(request.text.unicodeScalars.count <= 300)
        #expect(request.text.unicodeScalars.count >= 298)
        #expect(HourlyClipRequest(text: "It's 4pm.", hour: Date(timeIntervalSince1970: 0), timeZone: .gmt).text == "It's 4pm.")
    }

    // 1: when the hour arrives with the app open, she speaks only if the hour's policy says so (VoiceOver, haptics only).
    @Test func speakingOnArrivalFollowsThePolicy() {
        let cal = newYork()
        let hour = at(2026, 12, 1, 16, 0)
        var settings = AmikaSettings()
        #expect(HourlyRuntime.speaksAt(hour, calendar: cal, settings: settings, mute: nil, conditions: DeviceConditions()))
        #expect(!HourlyRuntime.speaksAt(hour, calendar: cal, settings: settings, mute: nil,
                                        conditions: DeviceConditions(voiceOverRunning: true)))
        settings.hapticsOnly = true
        #expect(!HourlyRuntime.speaksAt(hour, calendar: cal, settings: settings, mute: nil, conditions: DeviceConditions()))
    }
}
