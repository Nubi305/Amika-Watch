// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// routines (docs/briefs/routines.md, steps 1 and 2; AmikaCore Routine, RoutineBook, RoutineTold and RoutineDoor, tested
// there). They tell her a routine in Chat ("weekdays I'm up at 7:15, shower, then run"): PhoneHands reads it after the
// crisis screen, she reads it back in fixed words and keeps it only on their yes. A flagged turn, a care episode and
// the check-in window after a flagged turn keep nothing and say no routine line (the door is not asked then). A flag
// on the turn that told it or said yes drops it (D-67001: PhoneHands.undo and HeartRelay's flagged screen call
// dropTurn). Step 3: on a routine they confirm she offers its alarm once; on their yes she books one-shot alarms for
// today and tomorrow through her hands (PhoneHands.bookRoutineAlarm: AlarmKit, her list, stamped with the yes turn so a
// late flag cancels them), and every pass books on and withdraws what is no longer planned. "Stop the 7:15 alarms"
// and "I'm off tomorrow" wait for the turn's full verdict first (PhoneHands, LateFlag's rule for a cancel). The book
// Step 4: "what's next?" is answered from the clock (RoutineNext), and one nudge per routine and day ("Run in 20
// minutes.") goes through the one proactive gate as kind .routine (counted in the day's 2; held by quiet hours, a care
// episode and the check-in window); a care episode withdraws the nudges booked, and the next pass after it books them
// again. On the Watch it is the iPhone notification's mirror. The book is one file in her private folder (PrivateFiles.routines): Delete All removes the folder whole;
// "Keep her memory" carries it inside the sealed file (exportFiles, restore). Not measured on a device.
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

    private var calendar: Calendar {
        var c = Calendar.current
        c.timeZone = .current
        return c
    }

    @ObservationIgnored private var running = false
    @ObservationIgnored private var again = false

    /// Books the routine alarms planned for today and tomorrow and withdraws the rest. False when an alarm it
    /// had to book was not taken (alarms off for Amika, or iOS did not answer). One pass at a time; a call during one
    /// runs again after it.
    @discardableResult
    func pass(now: Date = Date()) async -> Bool {
        if running { again = true; return true }
        running = true
        defer { running = false }
        var allBooked = true
        repeat {
            again = false
            var b = book
            let plan = b.planAlarms(now: now, calendar: calendar)
            book = b
            if !plan.withdraw.isEmpty { await PhoneHands.shared.cancelRoutineAlarms(plan.withdraw) }
            for order in plan.book {
                let id = UUID().uuidString
                guard await PhoneHands.shared.bookRoutineAlarm(order.booking(id: id)) else { allBooked = false; continue }
                var after = book
                after.alarmBooked(order, id: id)
                book = after
            }
            await nudges(now: now)
        } while again
        return allBooked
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
            // late is useless: never past the step it is about
            let verdict = PhoneProactive.admit(.routine(nudge), settings: settings, careEpisode: care,
                                               latest: nudge.fireAt.addingTimeInterval(TimeInterval(RoutineNext.lead * 60)), now: now)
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
    /// she asks through the gate (kind .routine, counted). Their answer in Chat keeps it or not (RoutineDoor).
    private func suggest(settings: AmikaSettings, now: Date) async {
        guard book.maySuggestWake, let store = PhoneMemoryAccess.store(),
              let turns = try? store.recentTurns(400),
              let s = RoutineSuggest.wake(turnTimes: turns.map { Date(timeIntervalSince1970: $0.at) }, now: now, calendar: calendar)
        else { return }
        let id = RoutineNext.prefix + "suggest"
        let item = ProactiveItem(id: id, kind: .routine, topic: "routine-suggest", text: RoutineSuggest.line(s),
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
        b.suggested(s)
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

    /// Delete All: the file went with the private folder (the hands' wipe cancelled the alarms); what the screen shows
    /// goes too.
    func wiped() {
        routines = []
        Task {
            let center = UNUserNotificationCenter.current()
            let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(RoutineNext.prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
