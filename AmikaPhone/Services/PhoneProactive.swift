import AVFoundation
import AmikaCore
import CallKit
import Foundation
import UIKit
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

    static func gate(_ settings: AmikaSettings) -> ProactiveGate { ProactiveGate(quiet: settings.quietHours, calendar: .current, settings: settings) }

    /// On a call, or her sound going to the car: the card stays, her voice waits.
    static var presence: ProactivePresence {
        let onCall = calls.calls.contains { !$0.hasEnded }
        let car = AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .carAudio }
        return ProactivePresence(onCall: onCall, carPlay: car)
    }

    /// The gate's answer, its waits followed to when it may ring, no later than `latest` (ruling D-66001: a wait is booked
    /// at its time; the pass's `at` is when to book it). A pass is RESERVED (review 52 re-check, MUST 3): it counts at
    /// once, and the booking path commits it once iOS has taken it (`book`) or releases it. The unread lines it replaces
    /// lose their notifications; a hold is counted by its reason.
    static func admit(_ item: ProactiveItem, settings: AmikaSettings, careEpisode: Bool, latest: Date? = nil,
                      now: Date = Date()) -> ProactiveVerdict {
        var book = ledger
        // An episode that ended unanswered: her own questions and remarks wait until they talk to her again.
        let held = careEpisode || (item.kind.heldUntilTheyTalk && SpeaksFirstPhone.book.ledger.endedUnanswered(at: now))
        let verdict = gate(settings).settle(item, ledger: book, now: now, careEpisode: held, presence: presence, latest: latest)
        if case .pass(let at, _, _) = verdict.decision {
            var reserved = item
            reserved.at = at
            book.reserve(reserved, now: now)
            for id in verdict.replaces { book.forget(id) }
            if !verdict.replaces.isEmpty {
                UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: verdict.replaces)
                // awake-2: her own lines still to ring that gave way to one they asked for (ProactiveGate.check)
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: verdict.replaces)
            }
        } else if let reason = verdict.reason {
            book.held(reason)
        }
        ledger = book
        return verdict
    }

    /// The gate's answer with nothing reserved: for what stands as one repeating request (the bedtime wind-down).
    static func judge(_ item: ProactiveItem, settings: AmikaSettings, now: Date = Date()) -> ProactiveVerdict {
        let verdict = gate(settings).check(item, ledger: ledger, now: now, careEpisode: SpeaksFirstPhone.careEpisode(at: now), presence: presence)
        if let reason = verdict.reason {
            var book = ledger
            book.held(reason)
            ledger = book
        }
        return verdict
    }

    /// Books a request for a line `admit` passed, awaiting iOS's answer (`PhoneHands.bookWait` at most): committed when
    /// iOS took it, released when it refused or did not answer in time (and one it takes after that is withdrawn, by
    /// its own id). True when booked.
    static func book(_ request: UNNotificationRequest) async -> Bool {
        let wait = HandsWait()
        let request = forFocus(request)
        let id = request.identifier
        nonisolated(unsafe) let handed = request  // built here, only handed to iOS by the task below
        let answer = await Deadline.value(within: PhoneHands.bookWait) { () async -> Bool? in
            let center = UNUserNotificationCenter.current()
            let took = (try? await center.add(handed)) != nil
            if took, wait.gaveUp { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id]) }
            return took
        }
        if answer == nil { wait.giveUp() }
        if answer == true { commit(id) } else { release(id) }
        return answer == true
    }

    /// her-morning step 5: marked with its kind, so a Focus they set for her holds it back when it rings (FocusVoice).
    private static func forFocus(_ request: UNNotificationRequest) -> UNNotificationRequest {
        guard let kind = ledger.entries.first(where: { $0.id == request.identifier })?.kind,
              let content = request.content.mutableCopy() as? UNMutableNotificationContent else { return request }
        mark(content, kind)
        return UNNotificationRequest(identifier: request.identifier, content: content, trigger: request.trigger)
    }

    static func mark(_ content: UNMutableNotificationContent, _ kind: ProactiveKind) { content.filterCriteria = FocusVoice.criteria(kind) }

    /// The level of the Focus that is on now (HerFocusFilter); everything when none is, or none has a filter. iOS's
    /// filter is for notifications only, so one that holds her visit to the Lock Screen takes back a visit due soon; when
    /// it ends the next is planned at once with the app in front, else when they open it.
    static var focus: FocusVoice {
        get { UserDefaults.standard.string(forKey: FocusVoice.key).flatMap(FocusVoice.init) ?? .all }
        set {
            let held = !focus.allows(.visit)
            UserDefaults.standard.set(newValue.rawValue, forKey: FocusVoice.key)
            if !newValue.allows(.visit) {
                PhoneLockVisit.dropHeld(by: newValue)
            } else if held, UIApplication.shared.applicationState == .active, let settings = PhoneIntentDoor.model?.settings {
                Task { await PhoneLockVisit.plan(settings: settings) }
            }
            BedtimePhone.plan()  // the Watch's wind-down hears of it (WindDownWord); this iPhone's own is held by iOS's filter
        }
    }

    /// iOS took it: it counts for good.
    static func commit(_ id: String) {
        var book = ledger
        book.commit(id)
        ledger = book
    }

    /// iOS refused it or did not answer: it does not use up one of the day's lines.
    static func release(_ id: String) {
        var book = ledger
        book.release(id)
        ledger = book
    }

    /// Ruling D-66001: the one budget's count for the local day of `date` (SpeaksFirstPlan plans against it).
    static func spent(on date: Date, now: Date = Date()) -> Int {
        ledger.spent(on: date, calendar: .current, now: now)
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
