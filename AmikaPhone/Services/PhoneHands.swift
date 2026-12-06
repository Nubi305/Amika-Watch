// docs/briefs/phone-hands.md: her hands on the iPhone, with no Mac. Reminders, timers and alarms booked here, his
// calendar read here (EventKit, read-only, the permission asked when he first asks). AmikaCore Hands decides
// everything (the words, the crisis vet, who does it, the lines); this file only books, cancels and asks iOS.
//
// Who does it: this iPhone when it answers the turn or the Mac is away (Hands.onPhone). With the Mac as her mind and
// reachable, the Bridge still does it (bridge/reminders.py), so that path is as before.
//
// Booked here, on the iPhone: a notification booked on the iPhone also shows on the Watch while the iPhone is locked,
// and only what is booked here can be listed and cancelled. Timers and alarms use AlarmKit where this iOS has it
// (PhoneHandsAlarmKit.swift), else a notification. Delete All: every pending notification goes (wipeThisPhone), the
// ledger's file goes (PhonePrivateFiles, out of backups), and `wipe()` cancels the AlarmKit alarms.
//
// Checked: the decisions, in AmikaCore HandsTests (Linux). The UI test PhoneHandsUITests books a reminder with no
// Bridge. Not measured: a notification or alarm ringing on his iPhone or Watch.
import Foundation
import UserNotifications
import AmikaCore

@MainActor
final class PhoneHands {
    static let shared = PhoneHands()
    /// How long a hands turn waits for the Bridge's crisis verdict when the Mac is there (PhoneCare waits as long).
    static let screenWait: TimeInterval = 2

    private let calendar = EventKitCalendarSource()
    private(set) var ledger: HandsLedger
    /// What the hands asked for on the last turn, for two minutes (HandsSlot, D-422): never his words.
    private(set) var slot = HandsSlot()
    /// Her history line for each turn the hands answered (round 26, 6a): titles quoted; read once by the turn's filing.
    private var histories = HandsHistory()

    private init() {
        // What she booked carries his words: a file out of backups (PhonePrivateFiles), moved once from UserDefaults.
        ledger = PhonePrivateFiles.read(PrivateFiles.hands, migrating: HandsLedger.storageKey)
            .flatMap { try? JSONDecoder().decode(HandsLedger.self, from: $0) } ?? HandsLedger()
    }

    /// Her fixed line for this turn, after booking or cancelling what it asks; nil when the hands do not take the
    /// turn (not a hands request, the Mac does it, or the crisis screening flagged it: D-138, nothing is booked and
    /// her brain answers). `bridge`: the Bridge while the Mac is there, for its crisis verdict on his words.
    /// `screened`: the phone's own verdict on his words, made once for the turn before the hands (CrisisScreenChoice,
    /// with the card on whatever his switch says): with the Mac away it is the only one, and a crisis it saw holds the
    /// hands even when the Bridge saw none (HandsVet.care). No default: every caller passes the turn's verdict.
    func line(for text: String, choice: BrainChoice, macAway: Bool, bridge: BridgeClient?, screened: CareNotice?,
              turnId: String? = nil) async -> String? {
        // Every turn passes the slot: what is not the answer it waits for empties it.
        guard let (intent, said, among) = slot.turn(text, now: Date()) else { return nil }
        guard Hands.onPhone(choice, macAway: macAway) else { slot.forget(); return nil }
        var bridgeCare: StreamCare?
        if !macAway, let bridge {
            let screen = await Deadline.value(within: Self.screenWait) { try? await bridge.brainScreen(text) }
            bridgeCare = screen?.screened == true ? screen?.care : nil
        }
        let care = HandsVet.care(bridge: bridgeCare, screened: screened)
        let id = UUID().uuidString
        func decide() -> HandsReply? {
            Hands.reply(to: said, intent: intent, clock: HandsClock(now: Date(), timeZone: .current), ledger: ledger,
                        calendar: calendar, bridge: care, id: id, among: among)
        }
        guard var reply = decide() else { slot.forget(keep: care == nil); return nil }  // flagged: nothing waits; his answer to her mind: the question waits a turn
        if reply.actions.contains(.askCalendar) {
            _ = await calendar.requestAccess()  // in context: he just asked about his calendar
            reply = decide() ?? reply
        }
        for action in reply.actions {
            switch action {
            case .book(let booking):
                guard await book(booking) else { return reply.ifBookingFails ?? HandsLine.notAllowed }
            case .cancel(let bookings):
                await cancel(bookings)
            case .askCalendar:
                break
            }
        }
        // "Which one should I cancel?": his next turn may answer it (round 6).
        if let kind = reply.asksWhich { slot.askedWhich(kind, among: reply.listed, now: Date()) }
        if let turnId { histories.answered(turnId, reply) }
        return reply.text
    }

    /// True once it is booked: never her "Okay" for something that will not ring.
    private func book(_ booking: HandsBooking) async -> Bool {
        let booked: Bool
        if booking.kind != .reminder, let alarms = PhoneHandsAlarms.available {
            booked = await alarms.schedule(booking)
        } else {
            booked = await notify(booking)
        }
        guard booked else { return false }
        ledger.add(booking, now: Date())
        save()
        AmikaLog.app.info("hands booked")
        return true
    }

    private func notify(_ booking: HandsBooking) async -> Bool {
        guard await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound]) else { return false }
        let push = ReminderPush(id: booking.id, fireAt: booking.fireAt, text: booking.text, timestamp: Date().timeIntervalSince1970)
        guard var note = ReminderPlan.notification(for: push, now: Date()) else { return false }
        note.identifier = booking.notificationId
        if booking.kind != .reminder { note.body = booking.lockScreenText }  // an alarm's label is his words: "Alarm"
        ReminderBooking.book(note)
        // ReminderBooking does not wait for iOS: look for it among the pending ones (a second at most).
        let center = UNUserNotificationCenter.current()
        for _ in 0..<20 {
            if await center.pendingNotificationRequests().contains(where: { $0.identifier == note.identifier }) { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return false
    }

    private func cancel(_ bookings: [HandsBooking]) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: bookings.map(\.notificationId))
        if let alarms = PhoneHandsAlarms.available {
            for booking in bookings where booking.kind != .reminder { alarms.cancel(booking) }
        }
        ledger.remove(ids: Set(bookings.map(\.id)))
        save()
    }

    private func save() {
        PhonePrivateFiles.write(PrivateFiles.hands, ledger.items.isEmpty ? nil : try? JSONEncoder().encode(ledger))
    }

    /// Every turn's entry, whichever path answers it (PhoneModel; round 4): the slot waits one turn only, so a turn the
    /// Mac's path takes (it never reaches `line`) still uses up the slot's one turn.
    func turnBegins() { slot.began() }

    /// The line to file in her history for `turnId` (titles quoted), once; nil when the hands did not answer it or
    /// `line` was called without the turn's id. The filing falls back to the spoken line.
    func history(turnId: String) -> String? { histories.take(turnId) }

    /// Delete All: the AlarmKit alarms she set (notifications and the ledger go with the rest of the wipe).
    func wipe() {
        if let alarms = PhoneHandsAlarms.available {
            for booking in ledger.items where booking.kind != .reminder { alarms.cancel(booking) }
        }
        ledger = HandsLedger()
        slot.forget()
        histories = HandsHistory()
        UserDefaults.standard.removeObject(forKey: HandsLedger.storageKey)
        PhonePrivateFiles.file(PrivateFiles.hands).remove()
    }
}
