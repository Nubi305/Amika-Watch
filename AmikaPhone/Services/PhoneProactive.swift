import AVFoundation
import AmikaCore
import CallKit
import Foundation
import UserNotifications

/// The one proactive gate on the iPhone (AmikaCore ProactiveGate, tested there): its ledger on this phone, what is
/// going on around them (a call, CarPlay), and the hold counts for the lab. Every line she says first passes here
/// before it is booked: her morning line, follow-ups, the "Did you …?" ask and leave-time nudges. The fixed check-in
/// after a flagged turn passes always (R-2200). Delete All clears it.
@MainActor
enum PhoneProactive {
    static let ledgerKey = "amika.proactive.ledger"
    private static let calls = CXCallObserver()

    static var ledger: ProactiveLedger {
        get { UserDefaults.standard.data(forKey: ledgerKey).flatMap { try? JSONDecoder().decode(ProactiveLedger.self, from: $0) } ?? ProactiveLedger() }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: ledgerKey) }
    }

    static func gate(_ settings: AmikaSettings) -> ProactiveGate { ProactiveGate(quiet: settings.quietHours, calendar: .current) }

    /// On a call, or her sound going to the car: the card stays, her voice waits.
    static var presence: ProactivePresence {
        let onCall = calls.calls.contains { !$0.hasEnded }
        let car = AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .carAudio }
        return ProactivePresence(onCall: onCall, carPlay: car)
    }

    /// The gate's answer. A pass is recorded (it counts from its ring time) and the unread lines it replaces lose their
    /// notifications; a hold is counted by its reason.
    static func admit(_ item: ProactiveItem, settings: AmikaSettings, careEpisode: Bool, now: Date = Date()) -> ProactiveVerdict {
        var book = ledger
        let verdict = gate(settings).check(item, ledger: book, now: now, careEpisode: careEpisode, presence: presence)
        if verdict.passes {
            book.record(item, now: now)
            for id in verdict.replaces { book.forget(id) }
            if !verdict.replaces.isEmpty {
                UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: verdict.replaces)
            }
        } else if let reason = verdict.reason {
            book.held(reason)
        }
        ledger = book
        return verdict
    }

    /// A line taken back before it rang no longer counts.
    static func forget(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        var book = ledger
        for id in ids { book.forget(id) }
        ledger = book
    }

    /// The app came to the front: what has rung is read (a new line no longer replaces it).
    static func readRung(now: Date = Date()) {
        var book = ledger
        book.read(book.entries.filter { $0.at <= now && !$0.read }.map(\.id))
        ledger = book
    }

    static func wipe() { UserDefaults.standard.removeObject(forKey: ledgerKey) }
}
