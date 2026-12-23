// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Round 3, birthdays and our dates (research idea #9, the dates part; AmikaCore Birthdays and DatesBook, tested
// there). Work is done at write time: a clear turn's words are read for dates against that turn's own time, and the
// app's return to the front books what rings within the week. No nightly pass of its own: memory-time's nightly pass
// is the one, and this hooks into it once it lands. Each line passes the one proactive gate (counted in the day's 2)
// and is booked through PhoneProactive.book. A care episode withdraws what is booked; a late crisis flag on a turn
// drops what that turn told (D-67001: PhoneHands.undo, crisis-late's entry, calls dropTurn). Contacts' birthdays only
// with their switch on and iOS allowing Contacts (the switch is where iOS asks). Delete All removes the list and the
// lines booked. Not measured on a device: the Contacts read, the bookings ringing, the memory screen's list.
import Contacts
import Foundation
import UserNotifications
import AmikaCore

@MainActor
enum PhoneBirthdays {
    /// Their switch, Settings > Moments (on by default): she marks birthdays and our dates.
    static let switchKey = "amika.dates.remind"
    static let switchTitle = "Birthdays and our dates"
    /// Their switch for contacts' birthdays (off by default; turning it on is where iOS asks for Contacts).
    static let contactsKey = "amika.dates.contacts"
    static let contactsTitle = "Birthdays from your contacts"

    static var on: Bool { UserDefaults.standard.object(forKey: switchKey) as? Bool ?? true }

    static var book: DatesBook {
        get { PhonePrivateFiles.read(PrivateFiles.dates, migrating: "amika.dates.book").flatMap { try? JSONDecoder().decode(DatesBook.self, from: $0) } ?? DatesBook() }
        set { PhonePrivateFiles.write(PrivateFiles.dates, try? JSONEncoder().encode(newValue)) }
    }

    private static var running = false

    // MARK: - Write time

    /// A clear turn of theirs (SpeaksFirstPhone.screened): the dates in their words, read against the turn's time;
    /// the first turn ever is our first day.
    static func heard(_ words: String, turnId: String, at: Date) {
        guard !PhoneIntentDoor.deleting else { return }
        var cal = Calendar.current
        cal.timeZone = .current
        var found = Birthdays.heard(words, turnId: turnId, at: at, calendar: cal)
        var b = book
        if !b.dates.contains(where: { $0.key == Birthdays.firstTalkKey }) && !b.forgotten.contains(Birthdays.hashed(Birthdays.firstTalkKey)) {
            found.append(Birthdays.firstTalk(at: at, calendar: cal))
        }
        guard b.told(found) else { return }
        book = b
        Task { await pass() }
    }

    /// A late crisis flag on a turn (D-67001, crisis-late): what it told goes, with its lines.
    /// True when the turn had left one (crisis-late's undo then says what it took back).
    @discardableResult
    static func dropTurn(_ turnId: String) -> Bool {
        let before = book
        var b = before
        let gone = b.dropTurn(turnId)
        guard b != before else { return false }
        book = b
        withdraw(gone)
        return true
    }

    /// A care episode began (SpeaksFirstBook.onFlagged): every line booked and not yet rung is withdrawn.
    static func careBegan(now: Date = Date()) {
        var b = book
        let gone = b.inCare(now: now)
        book = b
        withdraw(gone)
    }

    /// The memory screen's Forget.
    static func forget(_ key: String) {
        var b = book
        let gone = b.forget(key)
        book = b
        withdraw(gone)
    }

    /// The memory screen's list.
    static func shown(now: Date = Date()) async -> [DateToRemember] {
        var cal = Calendar.current
        cal.timeZone = .current
        let found = await contacts() ?? []
        return book.shown(contacts: found, now: now, calendar: cal)
    }

    // MARK: - Booking

    /// Books what rings within the week through the gate; withdraws what is no longer planned. In a care episode
    /// nothing is booked (and what is booked goes).
    static func pass(now: Date = Date()) async {
        guard !running, !PhoneIntentDoor.deleting, let settings = PhoneIntentDoor.model?.settings else { return }
        running = true
        defer { running = false }
        guard on else {
            var b = book
            let gone = b.inCare(now: .distantPast)  // every line booked goes; the list stays
            book = b
            withdraw(gone)
            return
        }
        if SpeaksFirstPhone.book.careEpisode(turn: nil, at: now) { return careBegan(now: now) }  // whatever Contacts does
        // Contacts next: no answer in time leaves what is booked as it is (an empty list would withdraw it)
        guard let found = await contacts(), !PhoneIntentDoor.deleting, on else { return }
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: now)
        if care { return careBegan(now: now) }
        var cal = Calendar.current
        cal.timeZone = .current
        let sore = await PhoneTomorrow.sore()
        guard !PhoneIntentDoor.deleting, !SpeaksFirstPhone.book.careEpisode(turn: nil, at: now) else { return }
        var b = book
        let plan = b.plan(contacts: found, now: now, calendar: cal, care: sore)
        book = b
        withdraw(plan.withdraw)
        let keepOff = UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey)
        for nudge in plan.book {
            guard !PhoneIntentDoor.deleting else { return }
            // the gate: quiet hours wait, repeats, care; counted in the day's 2. A day-before line waits no later than
            // the start of the day itself (review-53: never "Tomorrow is ..." on the day); the next pass then offers
            // the day's own line under the same id, unless the gate skipped it (then it is dropped for the year)
            let latest = nudge.latest(calendar: cal)
            let verdict = PhoneProactive.admit(.birthday(nudge), settings: settings, careEpisode: care, latest: latest, now: now)
            guard case .pass(let at, let level, _) = verdict.decision else {
                if case .skip = verdict.decision { var s = book; s.skipped(nudge); book = s }
                continue  // a hold (the day's 2 spent): the next pass asks again while the day is ahead
            }
            var note = ReminderNotification(identifier: nudge.identifier, fireDate: at, title: "Amika",
                                            body: LockScreenWords.body(nudge.text, keepOff: keepOff))
            note.interruption = level
            let (content, trigger) = ReminderBooking.request(note)
            let took = await PhoneProactive.book(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger))
            if PhoneIntentDoor.deleting {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [nudge.identifier])
                return
            }
            if took { var s = book; s.booked(nudge, at: at); book = s }
        }
    }

    private static func withdraw(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        PhoneProactive.forget(ids)
    }

    /// Delete All: the lines booked go (the list goes with the private files).
    static func wipe() async {
        let center = UNUserNotificationCenter.current()
        let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Birthdays.prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    // MARK: - Contacts

    /// Their switch turned on: iOS asks for Contacts now (once); off, nothing is read.
    static func contactsSwitched(_ isOn: Bool) async {
        if isOn, CNContactStore.authorizationStatus(for: .contacts) == .notDetermined {
            _ = try? await CNContactStore().requestAccess(for: .contacts)
        }
        await pass()
    }

    /// Their contacts' birthdays: only with the switch on and iOS allowing Contacts. Read each time, never kept.
    /// Off the main thread, within AwaitBound.personalRead; nil when Contacts did not answer in time.
    static func contacts() async -> [DateToRemember]? {
        // review-53: only with both switches on; with "Birthdays and our dates" off nothing is read from Contacts, for
        // the bookings or the memory screen
        guard on, UserDefaults.standard.bool(forKey: contactsKey) else { return [] }
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized, .limited: break
        default: return []
        }
        return await OffMain.read(within: AwaitBound.personalRead) { birthdays() }
    }

    private nonisolated static func birthdays() -> [DateToRemember] {
        let keys = [CNContactGivenNameKey, CNContactNicknameKey, CNContactBirthdayKey] as [CNKeyDescriptor]
        var found: [DateToRemember] = []
        try? CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
            guard let b = contact.birthday, let m = b.month, let d = b.day else { return }
            let name = contact.nickname.isEmpty ? contact.givenName : contact.nickname
            guard !name.isEmpty else { return }
            found.append(DateToRemember(key: "contact-" + contact.identifier, who: String(name.prefix(40)), kind: .birthday,
                                        month: m, day: d, source: .contacts))
        }
        return found
    }
}
