// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Round 3, habits (research idea #8; AmikaCore Habits and HabitsBook, tested there). They name one in Chat ("new habit:
// drink water at 9am": PhoneHands reads it first, her line is fixed) or on Home. She checks in at its time every day in
// fixed words, no model call, through the one proactive gate (kind .habit: asked for, not counted in the day's 2, and
// at the time they set even in quiet hours; held in a care episode and the check-in window, R-2200). Done in one tap: on the notification (and the
// Watch's mirror of it), in the Watch's list, or on Home. Streaks and the week show on the Watch and Home; a missed day
// is never named. A care episode withdraws the check-ins booked (the next pass after it books them again); a flag on
// the turn that named one drops it (D-67001: PhoneHands.undo, crisis-late's late-flag entry, calls dropTurn). Delete All
// removes them (the file goes with the private files; the bookings here). Not measured on a device.
import Foundation
import Observation
import UserNotifications
import AmikaCore

@MainActor
@Observable
final class PhoneHabits {
    static let shared = PhoneHabits()

    /// What Home and the Watch show, refreshed on every change.
    private(set) var progress: [HabitProgress] = []
    @ObservationIgnored private var running = false
    @ObservationIgnored private var again = false

    private init() { refresh() }

    private var calendar: Calendar {
        var c = Calendar.current
        c.timeZone = .current
        return c
    }

    var book: HabitsBook {
        get { PhonePrivateFiles.read(PrivateFiles.habits, migrating: "amika.habits.book").flatMap { try? JSONDecoder().decode(HabitsBook.self, from: $0) } ?? HabitsBook() }
        set { PhonePrivateFiles.write(PrivateFiles.habits, try? JSONEncoder().encode(newValue)) }
    }

    // MARK: - Naming, Done, changes

    /// Chat: their words name a habit (PhoneHands.line reads it before anything else). Her fixed line, or nil.
    func line(for text: String, turnId: String?, now: Date = Date()) -> String? {
        guard let order = Habits.order(text), !PhoneIntentDoor.deleting else { return nil }
        return said(add(order, turnId: turnId, now: now), timed: order.timed)
    }

    /// Home's Add.
    @discardableResult
    func add(_ order: Habits.Order, turnId: String? = nil, now: Date = Date()) -> HabitsBook.Added {
        var b = book
        let added = b.add(order, id: UUID().uuidString, now: now, turnId: turnId)
        book = b
        changed()
        return added
    }

    func said(_ added: HabitsBook.Added, timed: Bool) -> String {
        switch added {
        case .added(let h): Habits.addedLine(h, timed: timed)
        case .already(let h): Habits.alreadyLine(h.name)
        case .full: Habits.tooManyLine
        }
    }

    /// Done for today, from the notification, the Watch or Home.
    func done(_ id: String, at: Date = Date()) {
        var b = book
        let gone = b.done(id, at: at, calendar: calendar)
        book = b
        withdraw(gone)
        changed()
    }

    /// Home: a Done tapped by mistake.
    func undo(_ id: String, at: Date = Date()) {
        var b = book
        b.undo(id, at: at, calendar: calendar)
        book = b
        changed()
    }

    func remove(_ id: String) {
        var b = book
        withdraw(b.remove(id))
        book = b
        changed()
    }

    func retime(_ id: String, hour: Int, minute: Int) {
        var b = book
        b.retime(id, hour: hour, minute: minute)
        book = b
        changed()
    }

    /// A flag on the turn that named one (D-67001).
    /// True when the turn had named one (crisis-late's undo then says what it took back).
    @discardableResult
    func dropTurn(_ turnId: String) -> Bool {
        var b = book
        let gone = b.dropTurn(turnId)
        guard !gone.isEmpty || b != book else { return false }
        book = b
        withdraw(gone)
        changed()
        return true
    }

    /// A care episode began: the check-ins not yet rung are withdrawn.
    func careBegan(now: Date = Date()) {
        var b = book
        withdraw(b.inCare(now: now))
        book = b
    }

    // MARK: - Booking

    private func changed() {
        refresh()
        pushToWatch()
        Task { await pass() }
    }

    func refresh(now: Date = Date()) { progress = book.progress(now: now, calendar: calendar) }

    /// Books today's and tomorrow's check-ins through the gate; withdraws the ones no longer planned. In a care
    /// episode nothing is booked (and what is booked goes).
    func pass(now: Date = Date()) async {
        guard !running else { again = true; return }
        guard !PhoneIntentDoor.deleting, let settings = PhoneIntentDoor.model?.settings else { return }
        running = true
        defer {
            running = false
            if again { again = false; Task { await self.pass() } }
        }
        refresh(now: now)
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: now)
        if care { return careBegan(now: now) }
        let cal = calendar
        var b = book
        let plan = b.plan(now: now, calendar: cal)
        book = b
        withdraw(plan.withdraw)
        let keepOff = UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey)
        for nudge in plan.book {
            guard !PhoneIntentDoor.deleting else { return }
            // never past its own day: a check-in that cannot ring that day is not rung the next
            let latest = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: nudge.fireAt)) ?? nudge.fireAt
            let verdict = PhoneProactive.admit(.habit(nudge), settings: settings, careEpisode: care, latest: latest, now: now)
            guard case .pass(let at, let level, _) = verdict.decision else { continue }
            var note = ReminderNotification(identifier: nudge.identifier, fireDate: at, title: "Amika",
                                            body: LockScreenWords.body(nudge.text, keepOff: keepOff))
            note.interruption = level
            let (content, trigger) = ReminderBooking.request(note, tag: (HabitNotification.category,
                                                                         [HabitNotification.habitKey: nudge.habitId]))
            let took = await PhoneProactive.book(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger))
            if PhoneIntentDoor.deleting {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [nudge.identifier])
                return
            }
            if took { var s = book; s.booked(nudge, at: at); book = s }
        }
    }

    private func withdraw(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
        PhoneProactive.forget(ids)
    }

    // MARK: - The Watch

    func handle(_ message: HabitsMessage) {
        switch message {
        case .request: pushToWatch()
        case .done(_, _, let habit): done(habit)  // the day is this iPhone's, now
        case .push: break
        }
    }

    func pushToWatch(now: Date = Date()) {
        let items = book.progress(now: now, calendar: calendar).map(HabitWristItem.init)
        PhoneConnectivityManager.shared.send(.habits(.push(id: UUID().uuidString, timestamp: now.timeIntervalSince1970, items: items)))
    }

    /// Delete All: the check-ins booked and delivered go (the file goes with the private files).
    func wipe() async {
        progress = []
        let center = UNUserNotificationCenter.current()
        let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Habits.prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        let shown = await center.deliveredNotifications().map(\.request.identifier).filter { $0.hasPrefix(Habits.prefix) }
        center.removeDeliveredNotifications(withIdentifiers: shown)
    }
}
