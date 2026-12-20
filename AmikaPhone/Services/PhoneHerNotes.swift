// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Round 3, her own notes (research idea #8; AmikaCore HerNotes and NotesBook, tested there): something she raises
// later, apart from their reminders. They ask her ("ask me tomorrow how the interview went": PhoneHands reads it, her
// line is fixed), or she said she would in her reply ("I'll ask you tomorrow how it went"). Raised once at its time in
// fixed words, through the one proactive gate (counted in the day's 2; held in quiet hours, care and the check-in
// window, R-2200). A flagged turn leaves no note, and a flag on its turn drops it (D-67001: crisis-late's late-flag
// entry calls dropTurn once it lands). On the memory screen with Forget; Delete All removes them. Not measured on a
// device.
import Foundation
import UserNotifications
import AmikaCore

@MainActor
enum PhoneHerNotes {
    static var book: NotesBook {
        get { PhonePrivateFiles.read(PrivateFiles.herNotes, migrating: "amika.notes.book").flatMap { try? JSONDecoder().decode(NotesBook.self, from: $0) } ?? NotesBook() }
        set { PhonePrivateFiles.write(PrivateFiles.herNotes, try? JSONEncoder().encode(newValue)) }
    }

    private static var running = false
    private static var again = false

    private static var calendar: Calendar {
        var c = Calendar.current
        c.timeZone = .current
        return c
    }

    // MARK: - Write time

    /// Their words ask her to bring something up (PhoneHands.line, before anything else): her fixed line, or nil.
    static func line(for text: String, turnId: String?, now: Date = Date()) -> String? {
        guard !PhoneIntentDoor.deleting, let ask = HerNotes.asked(text, at: now, calendar: calendar) else { return nil }
        var b = book
        let note = b.add(HerNote(id: UUID().uuidString, about: ask.about, raiseAt: ask.at, source: .asked, madeAt: now, turnId: turnId))
        book = b
        guard let note else { return HerNotes.fullLine }
        Task { await pass() }
        return HerNotes.askedLine(note, calendar: calendar, now: now)
    }

    /// Her reply to a turn: what she said she would raise later is noted. Never on a flagged turn, a turn with a care
    /// card, or in a care episode (her words then are care, not plans).
    static func herReply(_ text: String, turnId: String?, care: Bool, now: Date = Date()) {
        guard !care, !PhoneIntentDoor.deleting, !SpeaksFirstPhone.book.careEpisode(turn: turnId, at: now) else { return }
        let found = HerNotes.promised(text, at: now, calendar: calendar)
        guard !found.isEmpty else { return }
        var b = book
        for f in found {
            _ = b.add(HerNote(id: UUID().uuidString, about: f.about, raiseAt: f.at, source: .promised, madeAt: now, turnId: turnId))
        }
        book = b
        Task { await pass() }
    }

    static func dropTurn(_ turnId: String) {
        var b = book
        let gone = b.dropTurn(turnId)
        book = b
        withdraw(gone)
    }

    static func careBegan(now: Date = Date()) {
        var b = book
        let gone = b.inCare(now: now)
        book = b
        withdraw(gone)
    }

    /// The memory screen's Forget.
    static func forget(_ id: String) {
        var b = book
        let gone = b.forget(id)
        book = b
        withdraw(gone)
    }

    static func shown() -> [HerNote] { book.notes.sorted { $0.raiseAt < $1.raiseAt } }

    // MARK: - Booking

    static func pass(now: Date = Date()) async {
        guard !running else { again = true; return }
        guard !PhoneIntentDoor.deleting, let settings = PhoneIntentDoor.model?.settings else { return }
        running = true
        defer {
            running = false
            if again { again = false; Task { await pass() } }
        }
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: now)
        if care { return careBegan(now: now) }
        var b = book
        let plan = b.plan(now: now)
        book = b
        withdraw(plan.withdraw)
        let keepOff = UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey)
        for note in plan.book {
            guard !PhoneIntentDoor.deleting else { return }
            // a note whose time passed while the app was closed is raised now (a minute on)
            let when = max(note.raiseAt, now.addingTimeInterval(60))
            let latest = note.raiseAt.addingTimeInterval(Double(HerNotes.keepDays) * 86400)
            let verdict = PhoneProactive.admit(.herNote(note, at: when), settings: settings, careEpisode: care, latest: latest, now: now)
            guard case .pass(let at, let level, _) = verdict.decision else { continue }  // held: the next pass asks again
            var line = ReminderNotification(identifier: NotesBook.identifier(note), fireDate: at, title: "Amika",
                                            body: LockScreenWords.body(HerNotes.line(note), keepOff: keepOff))
            line.interruption = level
            let (content, trigger) = ReminderBooking.request(line)
            let took = await PhoneProactive.book(UNNotificationRequest(identifier: line.identifier, content: content, trigger: trigger))
            if PhoneIntentDoor.deleting {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [line.identifier])
                return
            }
            if took { var s = book; s.booked(note, at: at); book = s }
        }
    }

    private static func withdraw(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        PhoneProactive.forget(ids)
    }

    /// Delete All: her notes' lines booked go (the notes go with the private files).
    static func wipe() async {
        let center = UNUserNotificationCenter.current()
        let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(HerNotes.prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }
}
