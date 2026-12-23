// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// docs/briefs/remind-me.md item 3: leave-time nudges on the iPhone (AmikaCore LeaveTime decides; this file reads the
// calendar, asks MapKit and books). Planned each time the app comes to the front, when the calendar changes, and
// (awake-2) at each background wake: the hourly refresh and, when they switched it on, a move (PhoneMoveWakes). A
// background wake plans from the last place the iPhone saw (AmikaCore LeaveAway), and says so when that is old.
//
// On only when everything it needs is on, and never asking iOS for anything: Settings' Calendar switch, AGENT.md's
// calendar.read and places both "run", calendar access already given, location already allowed. Anything off: what it
// booked is withdrawn. Delete All: the ids are under ReminderPlan's prefix (ReminderBooking.wipe), and `wipe()` clears
// what is kept here. What leaves the phone: MapKit's directions request (the reduced-accuracy fix and the event's
// address), as the places errand sends.
//
// Not measured: the live ETA, the notification's timing and any background wake on a real iPhone.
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

    /// Plans the nudges now. `front`: the app is in front (an opening, a calendar change); false at a background wake
    /// (the hourly refresh, a move: PhoneMoveWakes), which may bring its own `fix`. awake-2 step 1 (AmikaCore
    /// LeaveAway): the last place seen is kept with its age and planned from; with no place, or no answer from the
    /// calendar, what is booked stays booked.
    static func refresh(settings: AmikaSettings, front: Bool = true,
                        fix: (latitude: Double, longitude: Double, at: Date)? = nil) async {
        guard !running, !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        running = true
        defer { running = false }
        let now = Date()
        let isOn = on(settings)
        var events: [CalendarEvent]?
        var origin: LeaveAway.Origin?
        if isOn {
            if let fix {
                PhoneWhereabouts.saw(latitude: fix.latitude, longitude: fix.longitude, at: fix.at)
            } else if LeaveAway.asksForFix(front: front, always: CLLocationManager().authorizationStatus == .authorizedAlways) {
                let finder = locator ?? LocationOnce()
                locator = finder
                let got = await finder.fix()
                guard !PhoneIntentDoor.deleting else { return }  // review 52: Delete All races (after every await)
                if let got { PhoneWhereabouts.saw(latitude: got.0, longitude: got.1, at: Date()) }
            }
            origin = LeaveAway.origin(place: PhoneWhereabouts.kept.place, home: PhoneWhereabouts.home, now: now, calendar: .current)
            if origin != nil {
                // no answer in time: nil, and the nudges booked stay as they are (LeaveAway.Held.noCalendar)
                events = await calendar.read(from: now, to: now.addingTimeInterval(LeaveTime.window + 60))
                guard !PhoneIntentDoor.deleting else { return }
            }
        }
        // Review 52, MUST 2 (ruling D-65701): in a care episode (or its hold) the nudges are extras: none is booked,
        // and those booked are withdrawn (careEpisode includes the hold)
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: now)
        let sore = await PhoneTomorrow.sore()
        guard !PhoneIntentDoor.deleting else { return }
        let here = origin.map { CLLocation(latitude: $0.place.latitude, longitude: $0.place.longitude) }
        let plan = await LeaveAway.plan(on: isOn, care: care, events: events, origin: origin, booked: kept, now: now,
                                        eta: MapKitLeaveETA(here: here ?? CLLocation(latitude: 0, longitude: 0))).plan
        guard !PhoneIntentDoor.deleting else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: plan.cancel)
        let hide = HerReminder.hidesWords(setting: UserDefaults.standard.string(forKey: HerReminder.wordsKey),
                                          iosShowsPreviews: await center.notificationSettings().showPreviewsSetting != .never,
                                          keepOffAll: UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey))
        guard !PhoneIntentDoor.deleting else { return }
        var booked: [LeaveNudge] = plan.kept.filter { k in !plan.book.contains { $0.key == k.key } }
        PhoneProactive.forget(plan.cancel)
        // awake-2 step 4: her line written ahead for this event, when its facts still hold (AmikaCore KeptLines);
        // read from the private file, never asked of her model here
        var lines = PhoneKeptLines.kept
        let linesBefore = lines
        for nudge in plan.book {
            var note = LeaveAway.notification(nudge, timeZone: .current, hideWords: hide, care: sore)
            if let ahead = lines.leaveBody(nudge, timeZone: .current, hideWords: hide, sore: sore, care: care, now: now) {
                note.body = ahead.body
            }
            // The one proactive gate: quiet hours, repeats and a snooze hold a nudge (it is not counted in the budget).
            // a wait (the quiet window's end) is booked then, but never once their event has begun (D-66001)
            let verdict = PhoneProactive.admit(ProactiveItem.leave(nudge, text: note.body), settings: settings, careEpisode: care,
                                               latest: nudge.start)
            guard case .pass(let at, let level, _) = verdict.decision else { continue }
            note.interruption = level
            note.fireDate = at
            // Review 52 re-check, MUST 3: committed once iOS took it, released when it refused or did not answer
            // awake-2 step 5: "On my way" and "10 more minutes", on the Lock Screen and the Watch's mirror
            let (content, trigger) = ReminderBooking.request(note, tag: (LeaveNotification.category, [LeaveNotification.keyKey: nudge.key]))
            let took = await PhoneProactive.book(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger))
            if PhoneIntentDoor.deleting {
                // Delete All began while iOS answered: this pass's bookings go, and nothing is kept (wipe() emptied it)
                center.removePendingNotificationRequests(withIdentifiers: plan.book.map(\.identifier))
                return
            }
            if took { booked.append(nudge) }
        }
        // step 5: an answer tapped while this pass ran (`answered`) stands: its event is theirs, and a nudge this
        // pass booked for it after "On my way" is withdrawn
        let answeredNow = kept.filter { $0.answer != nil }
        let undone = booked.filter { b in answeredNow.contains { $0.key == b.key && $0.answer == .onMyWay } && plan.book.contains { $0.key == b.key } }
        center.removePendingNotificationRequests(withIdentifiers: undone.map(\.identifier))
        kept = booked.filter { b in b.answer != nil || !answeredNow.contains { $0.key == b.key } }
            + answeredNow.filter { a in !booked.contains { $0.key == a.key && $0.answer != nil } }
        if lines != linesBefore { PhoneKeptLines.kept = lines }
    }

    /// awake-2 step 4: her leave lines for the next day and a half, written while the app is in front and by the
    /// nightly task (MemoryNightTask), so a background wake has one to post. Nothing in a care episode.
    static func writeAhead(settings: AmikaSettings) async {
        guard on(settings), !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        let now = Date()
        let events = await calendar.read(from: now, to: now.addingTimeInterval(KeptLines.ahead))
        guard let events, !PhoneIntentDoor.deleting else { return }
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: now)
        let sore = await PhoneTomorrow.sore()
        guard !PhoneIntentDoor.deleting else { return }
        var lines = PhoneKeptLines.kept
        if lines.writeLeave(events: events, now: now, timeZone: .current, care: care, sore: sore) > 0 { PhoneKeptLines.kept = lines }
    }

    /// Review 52, MUST 2: a care episode began (a flagged turn, SpeaksFirstBook.onFlagged): the nudges booked and not
    /// yet rung are withdrawn at once. The reminders the person set still ring (PhoneHands).
    static func careBegan(now: Date = Date()) {
        let plan = LeaveTime.inCare(booked: kept, now: now)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: plan.cancel)
        PhoneProactive.forget(plan.cancel)
        kept = plan.kept
    }

    /// awake-2 step 5: "On my way" or "10 more minutes" on a nudge (the Lock Screen or the Watch's mirror), through
    /// AmikaCore LeaveAnswers. "On my way": what is pending for that event goes, and no wake plans it again. "10 more
    /// minutes": the one more nudge ten minutes on, under the same identifier and with the same two answers; not in
    /// a care episode (an extra, D-65701), and never once the event has begun.
    static func answered(_ key: String, _ answer: LeaveAnswer, now: Date = Date()) async {
        guard !PhoneIntentDoor.deleting else { return }
        let outcome = LeaveAnswers.apply(answer, key: key, booked: kept, now: now)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: outcome.cancel)
        PhoneProactive.forget(outcome.cancel)
        kept = outcome.kept
        guard let again = outcome.book, !SpeaksFirstPhone.book.careEpisode(turn: nil, at: now) else { return }
        let sore = await PhoneTomorrow.sore()
        let hide = HerReminder.hidesWords(setting: UserDefaults.standard.string(forKey: HerReminder.wordsKey),
                                          iosShowsPreviews: await center.notificationSettings().showPreviewsSetting != .never,
                                          keepOffAll: UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey))
        guard !PhoneIntentDoor.deleting else { return }
        let note = LeaveAnswers.notification(again, timeZone: .current, hideWords: hide, care: sore)
        let (content, trigger) = ReminderBooking.request(note, tag: (LeaveNotification.category, [LeaveNotification.keyKey: again.key]))
        // they asked for this one a moment ago: it is theirs, not one more thing she says first (no gate, no budget);
        // handed to iOS by the one booking path (nothing is reserved for it, so the ledger does not change)
        _ = await PhoneProactive.book(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger))
        if PhoneIntentDoor.deleting { center.removePendingNotificationRequests(withIdentifiers: [note.identifier]) }
    }

    /// Delete All: what is kept here (the notifications go with ReminderBooking.wipe).
    static func wipe() { kept = [] }
}
