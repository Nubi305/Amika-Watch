// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// routines (docs/briefs/routines.md; AmikaCore Routine, RoutineBook, RoutineTold, RoutineDoor, RoutineAlarms,
// RoutineNext, RoutineSuggest and RoutineAdapt, tested there). They tell her a routine in Chat ("weekdays I'm up at
// 7:15, shower, then run"): PhoneHands reads it after the crisis screen, she reads it back in fixed words and keeps it
// only on their yes. A flagged turn, a care episode and the check-in window after a flagged turn keep nothing and say
// no routine line. A flag on any turn that told, confirmed or changed it drops it (D-67001: PhoneHands.undo and
// HeartRelay's flagged screen call dropTurn, and the pass withdraws its alarms).
// Alarms (review-66 MUST 2 and 3): on their yes to her offer, each day the routine runs gets a weekly AlarmKit alarm, so
// it rings with the app closed; "I'm off tomorrow" swaps that weekday's alarm for a once-only one a week on, and the
// first pass after the quiet day books the weekly one again. When AlarmKit's cap is reached a time-sensitive
// notification stands in at the same time, and she says so. A booking refused on a later pass is shown on the routine's
// row ("Alarm not set") until one books. "Stop the 7:15 alarms" and "I'm off tomorrow" wait for the turn's full verdict
// first (PhoneHands, LateFlag's rule for a cancel).
// What's next: "what's next?" is answered from the clock (RoutineNext), and one nudge per routine and day ("Run in 20
// minutes.") goes through the one proactive gate as kind .routine (theirs, so not counted; held by quiet hours, a
// care episode and the check-in window, and never moved to a later time); a care episode withdraws the nudges booked. On the Watch it is the iPhone notification's mirror.
// The book is one file in her private folder (PrivateFiles.routines): Delete All cancels its alarms and removes the
// folder whole; "Keep her memory" carries it inside the sealed file (exportFiles, restore). Not measured on a device.
import Foundation
import Observation
import UserNotifications
import AmikaCore

@MainActor
@Observable
final class PhoneRoutines {
    static let shared = PhoneRoutines()

    /// What the memory screen shows, refreshed on every change.
    private(set) var routines: [Routine] = []

    private init() { routines = book.routines }

    var book: RoutineBook {
        get { PhonePrivateFiles.read(PrivateFiles.routines, migrating: "amika.routines.book").flatMap { try? JSONDecoder().decode(RoutineBook.self, from: $0) } ?? RoutineBook() }
        set {
            PhonePrivateFiles.write(PrivateFiles.routines, try? JSONEncoder().encode(newValue))
            routines = newValue.routines
        }
    }

    /// Chat, after the turn's screen: her fixed line, or nil when the turn is not a routine nor an answer to her
    /// read-back. `flagged`: the turn's verdict showed care; `held`: a care episode or the check-in window holds it.
    func line(for text: String, turnId: String?, flagged: Bool, held: Bool, now: Date = Date()) -> String? {
        guard !PhoneIntentDoor.deleting else { return nil }
        var b = book
        let said = RoutineDoor.turn(text, flagged: flagged, held: held, book: &b, id: UUID().uuidString, now: now, turnId: turnId)
        if b != book { book = b }
        return said
    }

    /// The memory screen's Edit (cleaned in Core: RoutineEdit): kept as edited; its alarms and nudges follow.
    func update(_ routine: Routine) {
        var b = book
        b.put(RoutineEdit.cleaned(routine))
        book = b
        Task { await pass() }
    }

    /// The memory screen's Forget: the routine goes, and its alarms with it.
    func forget(_ id: String) {
        var b = book
        guard b.remove(id) else { return }
        book = b
        Task { await pass() }
    }

    /// The memory screen's Pause and Resume: a paused routine's alarms are withdrawn, and booked again on resume.
    func pause(_ id: String, _ paused: Bool) {
        var b = book
        b.pause(id, paused)
        book = b
        Task { await pass() }
    }

    /// An alarm she could not book on their yes: the approval goes and what was booked is withdrawn, so nothing rings
    /// that she said she couldn't set.
    func withdrawAlarm(_ routineId: String) async {
        var b = book
        _ = b.stopAlarms([routineId])
        book = b
        await pass()
    }

    /// For the routine's row: its alarm stands in as a notification, or a booking was refused.
    func alarmNote(_ id: String) -> String? {
        let b = book
        if b.alarmTrouble.contains(id) { return "Alarm not set: alarms are off for Amika or the phone refused it" }
        if b.alarmIsNotification(id) { return "A notification, not an alarm: this phone has no room for more alarms" }
        return nil
    }

    private var calendar: Calendar {
        var c = Calendar.current
        c.timeZone = .current
        return c
    }

    @ObservationIgnored private var running = false
    @ObservationIgnored private var again = false

    /// How a routine's alarms came out on a pass.
    enum AlarmOutcome: Equatable { case booked, notification, refused }

    /// Books the routine alarms the book wants and withdraws the rest, then the nudges. Per routine: how its alarms
    /// came out on this pass (absent: nothing to book). One pass at a time; a call during one runs again after it.
    @discardableResult
    func pass(now: Date = Date()) async -> [String: AlarmOutcome] {
        guard !PhoneIntentDoor.deleting else { return [:] }  // review-66 SHOULD 1: never during Delete All
        if running { again = true; return [:] }
        running = true
        defer { running = false }
        var outcomes: [String: AlarmOutcome] = [:]
        repeat {
            again = false
            var b = book
            let plan = b.planAlarms(now: now, calendar: calendar)
            book = b
            for gone in plan.withdraw { withdraw(gone) }
            for spec in plan.book {
                guard !PhoneIntentDoor.deleting else { return outcomes }
                let id = UUID().uuidString
                var way: RoutineAlarmWay?
                switch await PhoneHandsAlarms.available?.scheduleRoutine(spec, id: id, calendar: calendar) {
                case .alarm?: way = .alarm
                case .capped?, nil:  // AlarmKit's cap, or no AlarmKit: a time-sensitive notification stands in
                    if await standIn(spec, id: id) { way = .notification }
                case .notAllowed?, .noAnswer?: way = nil
                }
                if PhoneIntentDoor.deleting {
                    if let way { withdraw(RoutineAlarmBooked(id: id, spec: spec, way: way)) }
                    return outcomes
                }
                var after = book
                if let way {
                    after.alarmBooked(spec, id: id, way: way)
                    if outcomes[spec.routineId] == nil || way == .notification {
                        outcomes[spec.routineId] = way == .alarm ? .booked : .notification
                    }
                } else {
                    after.alarmFailed(spec.routineId)
                    outcomes[spec.routineId] = .refused
                }
                book = after
            }
            await nudges(now: now)
        } while again
        return outcomes
    }

    /// A routine alarm that is no longer wanted: cancelled as it was booked.
    private func withdraw(_ booked: RoutineAlarmBooked) {
        switch booked.way {
        case .alarm: _ = PhoneHandsAlarms.available?.cancelRoutine(id: booked.id)
        case .notification:
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [RoutineAlarms.notificationPrefix + booked.id])
        }
    }

    /// review-66 MUST 2: a time-sensitive notification at the alarm's time, weekly on its weekday (or once on its day).
    private func standIn(_ spec: RoutineAlarmSpec, id: String) async -> Bool {
        guard await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound]) else { return false }
        let content = UNMutableNotificationContent()
        content.title = "Amika"
        content.body = "Your alarm"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let trigger: UNCalendarNotificationTrigger
        if let at = spec.onceAt(calendar: calendar) {
            trigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: at),
                                                    repeats: false)
        } else {
            trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: spec.hour, minute: spec.minute, weekday: spec.weekday),
                                                    repeats: true)
        }
        let request = UNNotificationRequest(identifier: RoutineAlarms.notificationPrefix + id, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }

    /// Step 4: the nudges through the one gate; none in a care episode (they are withdrawn then).
    private func nudges(now: Date) async {
        guard !PhoneIntentDoor.deleting, let settings = PhoneIntentDoor.model?.settings else { return }
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: now)
        if care { return careBegan(now: now) }
        var b = book
        let plan = b.planNudges(now: now, calendar: calendar)
        book = b
        withdrawNudges(plan.withdraw)
        let keepOff = UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey)
        for nudge in plan.book {
            guard !PhoneIntentDoor.deleting else { return }
            // at its time or not at all: never moved past it, nor to the next day
            let verdict = PhoneProactive.admit(.routine(nudge), settings: settings, careEpisode: care,
                                               latest: nudge.fireAt, now: now)
            guard case .pass(let at, let level, _) = verdict.decision else { continue }  // held: the next pass asks again
            var line = ReminderNotification(identifier: nudge.identifier, fireDate: at, title: "Amika",
                                            body: LockScreenWords.body(nudge.text, keepOff: keepOff))
            line.interruption = level
            let (content, trigger) = ReminderBooking.request(line)
            let took = await PhoneProactive.book(UNNotificationRequest(identifier: line.identifier, content: content, trigger: trigger))
            if PhoneIntentDoor.deleting {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [line.identifier])
                return
            }
            if took { var s = book; s.nudgeBooked(nudge, at: at); book = s }
        }
        await suggest(settings: settings, now: now)
    }

    /// Step 5: once, when most weekdays' first words came in the same morning hour and they keep no morning routine,
    /// she asks through the gate (kind .routineAsk, counted). Their answer in Chat keeps it or not (RoutineDoor).
    private func suggest(settings: AmikaSettings, now: Date) async {
        guard book.maySuggestWake, let store = PhoneMemoryAccess.store(),
              let turns = try? store.recentTurns(400),
              let s = RoutineSuggest.wake(turnTimes: turns.map { Date(timeIntervalSince1970: $0.at) }, now: now, calendar: calendar)
        else { return }
        let id = RoutineNext.prefix + "suggest"
        let item = ProactiveItem(id: id, kind: .routineAsk, topic: "routine-suggest", text: RoutineSuggest.line(s),
                                 at: now.addingTimeInterval(60))
        let verdict = PhoneProactive.admit(item, settings: settings, careEpisode: false, now: now)
        guard case .pass(let at, let level, _) = verdict.decision else { return }  // held: the next pass asks again
        let keepOff = UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey)
        var line = ReminderNotification(identifier: id, fireDate: at, title: "Amika", body: LockScreenWords.body(item.text, keepOff: keepOff))
        line.interruption = level
        let (content, trigger) = ReminderBooking.request(line)
        guard await PhoneProactive.book(UNNotificationRequest(identifier: id, content: content, trigger: trigger)),
              !PhoneIntentDoor.deleting else { return }
        var b = book
        b.suggested(s, at: at)
        book = b
    }

    /// A care episode began: the nudges not yet rung are withdrawn (the alarms they approved still ring).
    func careBegan(now: Date = Date()) {
        var b = book
        let gone = b.nudgesInCare(now: now)
        book = b
        withdrawNudges(gone)
    }

    private func withdrawNudges(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        PhoneProactive.forget(ids)
    }

    /// A crisis flag on turn `turnId` (D-67001): what it told or confirmed goes, and an alarm its yes approved (the
    /// hands' undo cancels the bookings stamped with the turn; the pass withdraws any left). True when something went.
    @discardableResult
    func dropTurn(_ turnId: String) -> Bool {
        var b = book
        let gone = b.dropTurn(turnId)
        guard b != book else { return false }
        book = b
        Task { await pass() }
        return true
    }

    /// "Keep her memory": the files that travel inside the sealed export.
    func exportFiles() -> [String: Data] {
        guard let data = PhonePrivateFiles.read(PrivateFiles.routines, migrating: "amika.routines.book") else { return [:] }
        return [PrivateFiles.routines: data]
    }

    /// After an import: the book that came inside the file replaces the one here (her memory was replaced whole). A
    /// file without one leaves the book here as it is.
    func restore(_ files: [String: Data]) {
        guard let data = files[PrivateFiles.routines], let b = try? JSONDecoder().decode(RoutineBook.self, from: data) else { return }
        book = b
    }

    /// Delete All, before the private folder goes: every routine alarm is cancelled (AlarmKit's, and the notifications
    /// that stand in), then what the screen shows goes too.
    func wiped() {
        for booked in book.alarmsBooked { withdraw(booked) }
        routines = []
        Task {
            let center = UNUserNotificationCenter.current()
            let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(RoutineNext.prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
