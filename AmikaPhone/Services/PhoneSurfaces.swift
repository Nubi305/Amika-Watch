// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import AmikaCore
import Foundation
import UIKit

/// everywhere step 2: what the iPhone leaves for her Lock Screen and StandBy widgets (AmikaCore SurfaceSnapshot,
/// tested there): her mood, the next day's events (the calendar she let her read) and her reminders, whether a care
/// episode is on (then nothing), and "Show previews". Written when the app comes to the front or goes, and when the
/// calendar is read; the Done a widget queued is finished here, as the notification's Done does. Without the App
/// Group nothing is written (SurfaceStore), and the widgets show her glow. Step 4: the same snapshot goes to the
/// Watch (surface_push), App Group or not.
@MainActor
enum PhoneSurfaces {
    /// The next day's events, as the calendar relay last read them (nil: not read this launch, or the switch is off).
    static var events: [CalendarEvent] = []
    private static var observers: [NSObjectProtocol] = []
    private static weak var model: PhoneModel?

    static func start(_ model: PhoneModel) {
        self.model = model
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        for name in [UIApplication.didBecomeActiveNotification, UIApplication.willResignActiveNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { @Sendable _ in
                Task { @MainActor in await PhoneSurfaces.refresh() }
            })
        }
    }

    /// The calendar relay read the next events (an empty list when Calendar is off).
    static func calendarRead(_ read: [CalendarEvent]) {
        events = read
        Task { await refresh() }
    }

    static func refresh(now: Date = Date()) async {
        guard !PhoneIntentDoor.deleting else { return }
        if SurfaceStore.shared { await finishDone(now: now) }
        let hands = PhoneHands.shared
        let reminders = hands.ledger.pending(.reminder, now: now) + hands.firedReminders(now: now)
        let done = Set(reminders.map(\.id).filter(ReminderTapStore.isDone))
        let previews = UserDefaults.standard.bool(forKey: SurfaceSnapshot.previewsKey)
            && !UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey)  // "Keep her words off" wins
        let snapshot = SurfaceSnapshot.make(mood: PetStore.read()?.snapshot.state ?? .idle, events: events,
                                            reminders: reminders, done: done,
                                            // D-27830: only a flag that starts an episode empties them; any flag's
                                            // hold makes her face the calm one, as on Home (AliveCareSource)
                                            careEpisode: SpeaksFirstPhone.book.startedEpisode(at: now),
                                            calm: SpeaksFirstPhone.careEpisode(at: now),
                                            showPreviews: previews, replyWaiting: false, now: now)
        SurfaceStore.write(snapshot)  // without the App Group: nothing (the widgets show her glow)
        sendToWatch(snapshot, now: now)
    }

    /// What the Watch was last sent, its time left out (a send only when something it shows changed).
    private static var sent: (SurfaceSnapshot, Bool)?

    /// everywhere step 4: the Watch's face, greeting and Always On follow the same snapshot (surface_push).
    private static func sendToWatch(_ snapshot: SurfaceSnapshot, now: Date) {
        var unstamped = snapshot
        unstamped.updatedAt = .distantPast
        let alwaysOn = UserDefaults.standard.object(forKey: SurfaceAlwaysOn.key) as? Bool ?? SurfaceAlwaysOn.defaultOn
        if let sent, sent.0 == unstamped, sent.1 == alwaysOn { return }
        sent = (unstamped, alwaysOn)
        PhoneConnectivityManager.shared.sendOrQueue(.surfacePush(SurfacePush(id: UUID().uuidString, timestamp: now.timeIntervalSince1970,
                                                                             snapshot: snapshot, alwaysOn: alwaysOn)))
    }

    /// Done on a widget: each queued reminder is closed through needs-you, as its notification's Done is.
    private static func finishDone(now: Date) async {
        let ids = SurfaceStore.takeDone()
        guard !ids.isEmpty, let model else { return }
        PhoneNeedsYou.shared.attach(model)
        for booking in PhoneHands.shared.firedReminders(now: now) where ids.contains(booking.id) {
            await PhoneNeedsYou.shared.answer(NeedsYouList.reminderId(booking), .done)
        }
    }

    /// Delete All: the widgets forget her and their day.
    static func wipe() {
        events = []
        sent = nil  // the Watch's Delete All clears its copy; the next refresh sends anew
        SurfaceStore.clear()
    }
}
