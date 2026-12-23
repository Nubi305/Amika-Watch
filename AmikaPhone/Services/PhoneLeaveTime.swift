// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// docs/briefs/remind-me.md item 3: leave-time nudges on the iPhone (AmikaCore LeaveTime decides; this file reads the
// calendar, asks MapKit and books). Planned each time the app comes to the front, and when the calendar changes:
// nothing runs in the background, so the one re-check (30 minutes before) happens only if the app is opened then.
//
// On only when everything it needs is on, and never asking iOS for anything: Settings' Calendar switch, AGENT.md's
// calendar.read and places both "run", calendar access already given, location already allowed. Anything off: what it
// booked is withdrawn. Delete All: the ids are under ReminderPlan's prefix (ReminderBooking.wipe), and `wipe()` clears
// what is kept here. What leaves the phone: MapKit's directions request (the reduced-accuracy fix and the event's
// address), as the places errand sends.
//
// Not measured: the live ETA and the notification's timing on a real iPhone.
import CoreLocation
import Foundation
import MapKit
import UserNotifications
import AmikaCore

/// MapKit's driving ETA from here (one reduced fix) to the event's address, arriving by its start.
struct MapKitLeaveETA: LeaveTimeETA {
    let here: CLLocation

    func seconds(to address: String, arrivingBy arrival: Date) async -> TimeInterval? {
        let search = MKLocalSearch.Request()
        search.naturalLanguageQuery = address
        search.region = MKCoordinateRegion(center: here.coordinate, latitudinalMeters: 200_000, longitudinalMeters: 200_000)
        guard let target = try? await MKLocalSearch(request: search).start().mapItems.first else { return nil }
        let request = MKDirections.Request()
        request.source = MKMapItem(location: here, address: nil)
        request.destination = target
        request.transportType = .automobile
        request.arrivalDate = arrival
        return try? await MKDirections(request: request).calculateETA().expectedTravelTime
    }
}

@MainActor
enum PhoneLeaveTime {
    private static let keptKey = "amika.remindMe.leaveNudges"
    private static let calendar = EventKitCalendarSource()
    private static var locator: LocationOnce?
    private static var running = false

    private static var kept: [LeaveNudge] {
        get { UserDefaults.standard.data(forKey: keptKey).flatMap { try? JSONDecoder().decode([LeaveNudge].self, from: $0) } ?? [] }
        set { UserDefaults.standard.set(newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue), forKey: keptKey) }
    }

    /// Whether every switch it needs is on and iOS already allows calendar and location (asked nothing here).
    private static func on(_ settings: AmikaSettings) -> Bool {
        let policy = PhoneSoul.policy()
        let located = [.authorizedWhenInUse, .authorizedAlways].contains(CLLocationManager().authorizationStatus)
        return settings.calendarContext && policy.gate("calendar.read") == .run && policy.gate("places") == .run
            && calendar.access == .granted && located
    }

    /// Plans the nudges now (the app is in front).
    static func refresh(settings: AmikaSettings) async {
        guard !running, !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        running = true
        defer { running = false }
        let now = Date()
        var events: [CalendarEvent] = []
        var here: CLLocation?
        if on(settings) {
            let finder = locator ?? LocationOnce()
            locator = finder
            if let fix = await finder.fix() { here = CLLocation(latitude: fix.0, longitude: fix.1) }
            guard !PhoneIntentDoor.deleting else { return }  // review 52: Delete All races (after every await)
            if here != nil {
                let read = await calendar.read(from: now, to: now.addingTimeInterval(LeaveTime.window + 60))
                guard !PhoneIntentDoor.deleting else { return }
                // no answer in time: the nudges booked stay as they are, never withdrawn for a slow calendar (only for care)
                guard read != nil || SpeaksFirstPhone.book.careEpisode(turn: nil, at: now) else { return }
                events = read ?? []
            }
        }
        // Review 52, MUST 2 (ruling D-65701): in a care episode (or its hold) the nudges are extras: none is booked,
        // and those booked are withdrawn (careEpisode includes the hold)
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: now)
        let sore = await PhoneTomorrow.sore()
        guard !PhoneIntentDoor.deleting else { return }
        let plan = await LeaveTime.plan(events: care ? [] : events, booked: kept, now: now,
                                        eta: MapKitLeaveETA(here: here ?? CLLocation(latitude: 0, longitude: 0)), care: care)
        guard !PhoneIntentDoor.deleting else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: plan.cancel)
        let hide = HerReminder.hidesWords(setting: UserDefaults.standard.string(forKey: HerReminder.wordsKey),
                                          iosShowsPreviews: await center.notificationSettings().showPreviewsSetting != .never,
                                          keepOffAll: UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey))
        guard !PhoneIntentDoor.deleting else { return }
        var booked: [LeaveNudge] = plan.kept.filter { k in !plan.book.contains { $0.key == k.key } }
        PhoneProactive.forget(plan.cancel)
        for nudge in plan.book {
            var note = LeaveTime.notification(nudge, timeZone: .current, hideWords: hide, care: sore)
            // The one proactive gate: quiet hours, repeats and a snooze hold a nudge (it is not counted in the budget).
            // a wait (the quiet window's end) is booked then, but never once their event has begun (D-66001)
            let verdict = PhoneProactive.admit(ProactiveItem.leave(nudge, text: note.body), settings: settings, careEpisode: care,
                                               latest: nudge.start)
            guard case .pass(let at, let level, _) = verdict.decision else { continue }
            note.interruption = level
            note.fireDate = at
            // Review 52 re-check, MUST 3: committed once iOS took it, released when it refused or did not answer
            let (content, trigger) = ReminderBooking.request(note)
            let took = await PhoneProactive.book(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger))
            if PhoneIntentDoor.deleting {
                // Delete All began while iOS answered: this pass's bookings go, and nothing is kept (wipe() emptied it)
                center.removePendingNotificationRequests(withIdentifiers: plan.book.map(\.identifier))
                return
            }
            if took { booked.append(nudge) }
        }
        kept = booked
    }

    /// Review 52, MUST 2: a care episode began (a flagged turn, SpeaksFirstBook.onFlagged): the nudges booked and not
    /// yet rung are withdrawn at once. The reminders the person set still ring (PhoneHands).
    static func careBegan(now: Date = Date()) {
        let plan = LeaveTime.inCare(booked: kept, now: now)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: plan.cancel)
        PhoneProactive.forget(plan.cancel)
        kept = plan.kept
    }

    /// Delete All: what is kept here (the notifications go with ReminderBooking.wipe).
    static func wipe() { kept = [] }
}
