// A firm reminder's Lock Screen countdown (research idea #3), and the Done and Snooze taps on it. ActivityKit starts a
// Live Activity only while the app is in front, so a firm reminder further off than `ReminderStrength.firmLead` waits
// in `waiting` and its countdown starts when the app is next in front within reach (`catchUp`). Not measured on a
// device: when iOS shows it, and the taps from a locked phone.
import ActivityKit
import Foundation
import UIKit
import AmikaCore

@MainActor
enum PhoneReminderCountdown {
    static let waitingKey = "amika.reminder.countdowns"

    /// Starts the countdown now when it is due within the lead, else keeps it for `catchUp`.
    static func start(_ booking: HandsBooking, now: Date) {
        let fireAt = Date(timeIntervalSince1970: booking.fireAt)
        guard let from = ReminderStrength.countdownStart(fireAt: fireAt, now: now) else { return keep(booking, now: now) }
        guard from <= now else { return keep(booking, now: now) }
        request(booking, fireAt: fireAt)
    }

    /// On each return to the front: the countdowns now within the lead start; those past go.
    static func catchUp(now: Date = Date()) {
        var still: [HandsBooking] = []
        for booking in waiting {
            let fireAt = Date(timeIntervalSince1970: booking.fireAt)
            guard fireAt > now else { continue }
            if let from = ReminderStrength.countdownStart(fireAt: fireAt, now: now), from <= now {
                request(booking, fireAt: fireAt)
            } else {
                still.append(booking)
            }
        }
        waiting = still
    }

    static func end(_ bookingId: String) {
        waiting.removeAll { $0.id == bookingId }
        for activity in Activity<ReminderCountdownAttributes>.activities where activity.attributes.bookingId == bookingId {
            let id = activity.id
            Task { await live(id)?.end(nil, dismissalPolicy: .immediate); await PhoneHerActivity.countdownChanged() }  // hers comes back
        }
    }

    /// The countdowns of the reminders now closed go.
    static func endAll(closed: (String) -> Bool) {
        for activity in Activity<ReminderCountdownAttributes>.activities where closed(activity.attributes.bookingId) {
            end(activity.attributes.bookingId)
        }
    }

    /// The taps saved in the App Group (ReminderTapStore), answered in order through the hands' own paths.
    static func answerTaps(now: Date = Date()) async {
        for tap in ReminderTapStore.drain(now: now) {
            end(tap.bookingId)  // first: a snooze of a firm reminder starts its countdown again, at the new time
            await PhoneHands.shared.tapped(tap, now: now)
        }
    }

    /// Delete All: the countdowns and the taps go.
    static func wipe() {
        UserDefaults.standard.removeObject(forKey: waitingKey)
        ReminderTapStore.wipe()
        for activity in Activity<ReminderCountdownAttributes>.activities {
            let id = activity.id
            Task { await live(id)?.end(nil, dismissalPolicy: .immediate); await PhoneHerActivity.countdownChanged() }  // hers comes back
        }
    }

    // MARK: -

    private static func request(_ booking: HandsBooking, fireAt: Date) {
        guard UIApplication.shared.applicationState == .active,
              ActivityAuthorizationInfo().areActivitiesEnabled else { return keep(booking, now: Date()) }
        waiting.removeAll { $0.id == booking.id }
        let state = ReminderCountdownAttributes.ContentState(fireAt: fireAt)
        do {
            _ = try Activity.request(attributes: ReminderCountdownAttributes(bookingId: booking.id, text: booking.text),
                                     content: ActivityContent(state: state, staleDate: fireAt.addingTimeInterval(10 * 60)))
            PhoneHerActivity.countdownChanged()  // everywhere step 3: one at a time, the countdown wins
        } catch {
            AmikaLog.app.info("reminder countdown not started")  // Live Activities off or over the limit: her notification still rings
        }
    }

    private static func keep(_ booking: HandsBooking, now: Date) {
        guard booking.fireAt > now.timeIntervalSince1970 else { return }
        waiting = waiting.filter { $0.id != booking.id } + [booking]
    }

    nonisolated private static func live(_ id: String) -> Activity<ReminderCountdownAttributes>? {
        Activity<ReminderCountdownAttributes>.activities.first { $0.id == id }
    }

    private static var waiting: [HandsBooking] {
        get {
            UserDefaults.standard.data(forKey: waitingKey).flatMap { try? JSONDecoder().decode([HandsBooking].self, from: $0) } ?? []
        }
        set {
            UserDefaults.standard.set(newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue), forKey: waitingKey)
        }
    }
}
