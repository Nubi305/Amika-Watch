// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// her-morning step 4: schedules her visit to the Lock Screen (AmikaCore LockVisit) with ActivityKit's start date. Apple's
// page asks for the app in front to request one, so the next visit is planned on each return to the front, one at a
// time: a scheduled one counts toward iOS's limit. The nightly pass writes its words again. A flag, a Forget, an import
// and Delete All end it with the pack it was made from (PhoneTomorrow.clear).
// Not measured on a device: iOS starting it with the app closed, the alert, and new words reaching one not started yet.
import ActivityKit
import Foundation
import UIKit
import AmikaCore

@MainActor
enum PhoneLockVisit {
    private static let seenKey = "amika.visit.seen"
    private static var planning = false
    private static var again: AmikaSettings?
    /// Ended here; iOS may still list one for a moment.
    private static var ended: Set<String> = []
    /// Moved by every drop: a visit being planned meanwhile is not scheduled.
    private static var epoch = 0

    static var on: Bool { UserDefaults.standard.bool(forKey: LockVisit.switchKey) }
    static var minutes: Int { UserDefaults.standard.object(forKey: LockVisit.minutesKey) as? Int ?? LockVisit.defaultMinutes }
    /// When iOS last started one (seen running when the app came to the front), for her checkup.
    static var lastSeen: Date? { on ? UserDefaults.standard.object(forKey: seenKey) as? Date : nil }

    private static var calendar: Calendar {
        var c = Calendar.current
        c.timeZone = .current
        return c
    }

    private static func words(at date: Date, settings: AmikaSettings) async -> String {
        let (facts, _) = await PhoneTomorrow.morning(ring: date, settings: settings)
        return LockVisit.words(facts, at: date, calendar: calendar, hide: UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey),
                               fahrenheit: Locale.current.measurementSystem == .us)
    }

    /// On each return to the front, and when the switch, the time or quiet hours change: the one that came goes, the
    /// next is scheduled. Asked again meanwhile (a time picker turning), it runs once more with the last settings.
    static func plan(settings: AmikaSettings) async {
        again = settings
        guard !planning else { return }
        planning = true
        defer { planning = false }
        while let latest = again {
            again = nil
            await planOnce(settings: latest, now: Date())
        }
    }

    private static func planOnce(settings: AmikaSettings, now: Date) async {
        for activity in Activity<LockVisitAttributes>.activities where activity.attributes.start <= now {
            if activity.activityState == .active || activity.activityState == .stale {
                UserDefaults.standard.set(activity.attributes.start, forKey: seenKey)
            }
            end(activity.id)  // they opened Amika: it is read
        }
        if !on { drop(now: now) }
        guard on, !PhoneIntentDoor.deleting, !SpeaksFirstPhone.book.careEpisode(turn: nil, at: now),
              ActivityAuthorizationInfo().areActivitiesEnabled,
              let at = LockVisit.next(minutes: minutes, after: now, calendar: calendar) else { return }
        let id = LockVisit.identifier(at, calendar: calendar)
        if let start = waiting(now)?.attributes.start, LockVisit.stands(start, minutes: minutes, quiet: settings.quietHours, calendar: calendar) {
            return await refresh(settings: settings, now: now)
        }
        guard !LockVisit.held(by: PhoneProactive.focus, start: at, now: now) else { return }
        drop(now: now)  // one waits at a time
        let began = epoch
        let text = await words(at: at, settings: settings)
        guard began == epoch, !PhoneIntentDoor.deleting, !SpeaksFirstPhone.book.careEpisode(turn: nil, at: Date()),
              !LockVisit.held(by: PhoneProactive.focus, start: at, now: Date()), UIApplication.shared.applicationState == .active else { return }
        let verdict = PhoneProactive.admit(LockVisit.item(at: at, text: text, calendar: calendar), settings: settings,
                                           careEpisode: false, latest: LockVisit.latest(at, calendar: calendar))
        guard case .pass(let start, _, _) = verdict.decision else { return }
        do {
            _ = try Activity.request(attributes: LockVisitAttributes(visitId: id, start: start), content: content(text, start),
                                     pushType: nil, style: .standard,
                                     alertConfiguration: AlertConfiguration(title: "Amika", body: "\(LockVisit.alertBody)", sound: .default),
                                     start: start)
            PhoneProactive.commit(id)
            // one greeting a morning: a morning line still to ring that day gives way to it
            let lines = MorningTrigger.wakes(at: start, calendar: calendar)
                ? PhoneProactive.ledger.greetings(.morning, on: start, calendar: calendar, now: now).map(\.id) : []
            PhoneProactive.forget(lines)
            SpeaksFirstPhone.book.cancel(lines, now: now)
        } catch {
            PhoneProactive.release(id)  // Live Activities off or over iOS's limit: it uses none of the day's lines
            AmikaLog.app.info("lock visit not scheduled")
        }
    }

    /// The waiting visit's words, read again (the nightly pass; each return to the front). Ended in a care episode.
    static func refresh(settings: AmikaSettings, now: Date = Date()) async {
        guard let booked = waiting(now) else { return }
        guard !SpeaksFirstPhone.book.careEpisode(turn: nil, at: now), !PhoneIntentDoor.deleting else { return drop(now: now) }
        let began = epoch
        let id = booked.id, start = booked.attributes.start, before = booked.content.state.text
        let text = await words(at: start, settings: settings)
        guard began == epoch, text != before else { return }
        await live(id)?.update(content(text, start))
    }

    /// Every visit, waiting or on the Lock Screen, goes; one that had not come does not count in the day's budget.
    static func drop(now: Date = Date()) {
        epoch += 1
        for activity in Activity<LockVisitAttributes>.activities where !ended.contains(activity.id) {
            if activity.attributes.start > now { PhoneProactive.forget([activity.attributes.visitId]) }
            end(activity.id)
        }
    }

    /// A Focus began: a visit it would hold goes, one further off stands (LockVisit.held).
    static func dropHeld(by focus: FocusVoice, now: Date = Date()) {
        if let start = waiting(now)?.attributes.start, LockVisit.held(by: focus, start: start, now: now) { drop(now: now) }
    }

    private static func content(_ text: String, _ start: Date) -> ActivityContent<LockVisitAttributes.ContentState> {
        ActivityContent(state: LockVisitAttributes.ContentState(text: text), staleDate: start.addingTimeInterval(LockVisit.stays))
    }

    private static func waiting(_ now: Date) -> Activity<LockVisitAttributes>? {
        Activity<LockVisitAttributes>.activities.first { $0.attributes.start > now && !ended.contains($0.id) }
    }

    private static func end(_ id: String) {
        ended.insert(id)
        Task { await live(id)?.end(nil, dismissalPolicy: .immediate) }
    }

    nonisolated private static func live(_ id: String) -> Activity<LockVisitAttributes>? {
        Activity<LockVisitAttributes>.activities.first { $0.id == id }
    }
}
