// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// awake-2 step 6 (D-27853, AmikaCore ReminderSaid): a reminder they asked for comes due with the app open: she says
// it in Chat as a line of hers, aloud when her voice is on, and it stays in Chat. A tap on its banner (the app was
// closed) opens her on that line. Nothing here asks her model; the words are the reminder's own.
//
// Not measured: on a real iPhone.
import AmikaCore
import Foundation

@MainActor
enum PhoneReminderSaid {
    /// Notifications' willPresent: something rang with the app open. Only a reminder's own first ring is said.
    static func rang(identifier: String, model: PhoneModel?, speak: (String) -> Void) {
        let now = Date()
        guard let booking = ReminderSaid.booking(notification: identifier, in: PhoneHands.shared.ledger, now: now) else { return }
        say(booking, model: model, now: now, speak: speak)
    }

    /// A tap on a reminder's banner: the same line, in Chat where the tap lands (not spoken: they are reading it).
    static func opened(item: String, model: PhoneModel?) {
        let now = Date()
        guard let booking = ReminderSaid.booking(item: item, in: PhoneHands.shared.ledger, now: now) else { return }
        say(booking, model: model, now: now, speak: nil)
    }

    private static func say(_ booking: HandsBooking, model: PhoneModel?, now: Date, speak: ((String) -> Void)?) {
        guard let model, !PhoneIntentDoor.deleting, ReminderSaid.says(booking, now: now) else { return }
        let at = Date(timeIntervalSince1970: booking.fireAt)
        said(id: ReminderSaid.chatId(booking), text: booking.text, at: at, model: model, speak: speak)
    }

    /// Once for each ring: the line goes into Chat at its time; aloud only the first time, with her voice on, and not
    /// in a care episode.
    static func said(id: String, text: String, at: Date, model: PhoneModel, speak: ((String) -> Void)?) {
        guard !model.chat.contains(where: { $0.turnId == id }) else { return }
        let line = ReminderSaid.line(text: text, fireAt: at, timeZone: .current)
        model.addHerRungLines([(id: id, text: line, at: at)])
        if let speak, model.settings.phoneVoice, !SpeaksFirstPhone.careEpisode(at: Date()) { speak(line) }
    }

    #if DEBUG
    /// `-AmikaUITestReminderDue` (ReminderSaidUITests): 3 s after Home shows, a made-up reminder as if it came due
    /// now (no notification in a UI test).
    static func uiTestDue(model: PhoneModel) async {
        guard ProcessInfo.processInfo.arguments.contains("-AmikaUITestReminderDue") else { return }
        try? await Task.sleep(for: .seconds(3))
        said(id: ReminderSaid.prefix + "uitest", text: "this is a test", at: Date(), model: model, speak: nil)
    }
    #endif
}
