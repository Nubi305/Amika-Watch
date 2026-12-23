// Her knowledge of your day on the iPhone (docs/CONTEXT.md; D-36 calendar, D-37 weather, D-38 home).
//
// Calendar: EventKit (synced calendars, read-only, no OAuth). Permission is asked only after the user turns Calendar on.
// The next 1-3 events go to the Bridge (POST /calendar-context) and their titles and times to the Watch's next-event
// complication (calendar_push). Weather: the location, rounded to about 1 km by AmikaCore's WeatherLocationRequest,
// goes to the Bridge only while Weather is on (POST /weather-location); the Bridge asks Open-Meteo. Home: GET /home for
// the Settings row. Everything is off by default; turning a switch off sends nothing more and clears the Watch's line.
// Refreshed on launch, on each return to the foreground, when the calendar changes and when a switch changes.
import CoreLocation
import EventKit
import Foundation
import Observation
import AmikaCore

/// EKEventStore behind AmikaCore's CalendarEventSource, so the rules are tested with an injected store.
final class EventKitCalendarSource: CalendarEventSource, @unchecked Sendable {
    let store = EKEventStore()

    var access: CalendarAccess {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined: .notDetermined
        case .fullAccess: .granted
        default: .denied  // denied, restricted, write-only: we cannot read
        }
    }

    func events(from start: Date, to end: Date) -> [CalendarEvent] {
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate).compactMap { event in
            if event.status == .canceled { return nil }
            if event.attendees?.first(where: { $0.isCurrentUser })?.participantStatus == .declined { return nil }
            return CalendarEvent(title: event.title ?? "", start: event.startDate, end: event.endDate,
                                 location: event.location, isAllDay: event.isAllDay)
        }
    }

    /// The same read off the main thread, within AwaitBound.personalRead (EventKit's query is synchronous, and years of
    /// entries take a while); nil when it did not answer in time.
    func read(from start: Date, to end: Date) async -> [CalendarEvent]? {
        await OffMain.read(within: AwaitBound.personalRead) { self.events(from: start, to: end) }
    }

    func requestAccess() async -> Bool {
        (try? await store.requestFullAccessToEvents()) ?? false
    }
}

/// One reduced-accuracy location fix, asked for only while Weather is on. Gives up after `timeout`, so a CoreLocation
/// callback that never comes cannot hold up the relay.
@MainActor
final class LocationOnce: NSObject, CLLocationManagerDelegate {
    static let timeout: Duration = .seconds(15)
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<(Double, Double)?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
    }

    var denied: Bool {
        [.denied, .restricted].contains(manager.authorizationStatus)
    }

    /// (latitude, longitude), or nil when not allowed, no fix came, or it took longer than `timeout`.
    func fix() async -> (Double, Double)? {
        guard waiting == nil else { return nil }
        switch manager.authorizationStatus {
        case .denied, .restricted:
            return nil
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        default:
            break
        }
        let timer = Task { @MainActor [weak self] in
            try? await Task.sleep(for: LocationOnce.timeout)
            if !Task.isCancelled { self?.finish(nil) }
        }
        defer { timer.cancel() }
        return await withCheckedContinuation { continuation in
            waiting = continuation
            manager.requestLocation()
        }
    }

    private func finish(_ value: (Double, Double)?) {
        waiting?.resume(returning: value)
        waiting = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let coordinate = locations.last.map { ($0.coordinate.latitude, $0.coordinate.longitude) }
        Task { @MainActor in self.finish(coordinate) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(nil) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            if status == .denied || status == .restricted { self.finish(nil) }
        }
    }
}

@MainActor
@Observable
final class DayContextRelay {
    static let shared = DayContextRelay()
    /// Remembered across launches: the Watch may still show events after iOS restarts the app (access revoked).
    static let watchHasEventsKey = "amika.day.watchHasEvents"

    /// The Settings rows' status lines.
    private(set) var calendarLine: String?
    private(set) var weatherLine: String?
    private(set) var homeLine: String?

    private weak var model: PhoneModel?
    private let calendarSource = EventKitCalendarSource()
    private var location: LocationOnce?
    private var weatherSentAt: Date?
    private var running = false
    private var again = false
    private var observer: NSObjectProtocol?

    private var isUITest: Bool { ProcessInfo.processInfo.arguments.contains("-AmikaUITest") }

    private var watchHasEvents: Bool {
        get { UserDefaults.standard.bool(forKey: Self.watchHasEventsKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.watchHasEventsKey) }
    }

    func attach(_ model: PhoneModel) {
        self.model = model
        guard observer == nil, !isUITest else { return }
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: nil, queue: .main) { @Sendable _ in
            Task { @MainActor in await DayContextRelay.shared.refresh() }
        }
    }

    /// Sends what is on, clears what is off. Never asks for a permission whose switch is off. A refresh asked for while
    /// one runs (a switch flipped during a location fix) runs again right after it, so the last change always wins.
    /// The settings themselves reach the Bridge through PhoneModel's BridgeSettingsSync (one writer of POST /settings).
    func refresh() async {
        guard model != nil, !isUITest else { return }
        guard !running else {
            again = true
            return
        }
        running = true
        defer { running = false }
        repeat {
            again = false
            await refreshCalendar()
            await refreshWeather()
            await refreshHome()
        } while again
    }

    /// The switches as they are now: every step reads them again after each wait, never a copy from the start.
    private var settings: AmikaSettings? { model?.settings }

    /// Counts Delete Alls (AmikaCore DayContextGate), so an answer asked for before one is never kept after it.
    private var gate = DayContextGate()

    /// Asked after every `await`, before anything is kept or sent: the switch is still on and no Delete All happened
    /// since `started`. AmikaCore's DayContextWipeTests reads this file and fails when a line keeps something after an
    /// `await` without this check.
    private func keeps(_ switchOn: KeyPath<AmikaSettings, Bool>, since started: Int) -> Bool {
        gate.keeps(switchOn: settings?[keyPath: switchOn], since: started)
    }

    /// Delete All on this iPhone (PhoneModel.wipeThisPhone, after the settings are reset): the status lines (event
    /// titles, the forecast), the location and what was sent when, and the events kept for a widget. A refresh under
    /// way finds its switch off and the gate moved at its next check and keeps nothing. No calendar_push goes to the
    /// Watch from here: it gets its own Delete All (WatchViewModel.wipeThisWatch).
    func wipe() {
        gate.wipe()
        again = false
        calendarLine = nil
        weatherLine = nil
        homeLine = nil
        weatherSentAt = nil
        location = nil
        watchHasEvents = false
        DayStore.clear()
    }

    private func refreshCalendar(asked: Bool = false) async {
        guard let model, let settings else { return }
        // AGENT.md (the lead's review 2): calendar.read off, or ask first (no turn here to ask in, as on the Bridge),
        // reads nothing and asks iOS for nothing; what was shown goes.
        guard PhoneSoul.policy().gate("calendar.read") == .run else {
            calendarLine = nil
            clearWatch()
            return
        }
        let started = gate.epoch
        // EventKit's query is synchronous and can take a while on a full calendar: off the main thread, so a calendar
        // change does not hitch the screen (swiftui-pro round 3, A15).
        let source = calendarSource
        // No answer in time keeps what was shown and sends nothing: the next refresh reads again.
        guard let plan = await OffMain.read(within: AwaitBound.personalRead, {
            CalendarContext.plan(settings: settings, source: source, now: Date())
        }) else { return }
        // Turned off or wiped while it read: keep nothing from the read (`.off` only clears, which is always right).
        if plan != .off {
            guard keeps(\.calendarContext, since: started) else { return }
        }
        switch plan {
        case .off:
            calendarLine = nil
            clearWatch()
        case .askPermission:
            guard !asked else { return }
            _ = await calendarSource.requestAccess()
            await refreshCalendar(asked: true)
        case .denied:
            calendarLine = DayContextCopy.calendarDenied
            clearWatch()
            // The Bridge may still hold events from before access was removed: send it an empty list.
            _ = try? await model.client().sendCalendarContext(CalendarContextRequest(events: []))
        case .send(let events):
            let request = CalendarContext.request(events, timeZone: .current)
            var problem: String?
            do {
                var answer = try await model.client().sendCalendarContext(request)
                if answer.bridgeHasCalendarOff {  // the Bridge may have missed the switch: resend the current settings
                    await model.resendBridgeSettings()
                    guard keeps(\.calendarContext, since: started) else { return }  // turned off meanwhile
                    answer = try await model.client().sendCalendarContext(request)
                }
                problem = answer.ok ? nil : "Not sent to the Bridge"
            } catch {
                problem = "Bridge offline - events not sent"
            }
            // Turned off, or everything deleted, while sending: nothing is kept or sent to the Watch.
            guard keeps(\.calendarContext, since: started) else { return }
            let now = Date()
            let first = events.first.map { NextEventText.line($0, now: now, calendar: .current, clock: .preferred()) }
            calendarLine = problem ?? first ?? "No events in the next 24 hours"
            PhoneConnectivityManager.shared.sendOrQueue(.calendarPush(CalendarPush(id: UUID().uuidString,
                                                                                   timestamp: now.timeIntervalSince1970,
                                                                                   events: events)))
            watchHasEvents = !events.isEmpty
            PhoneSurfaces.calendarRead(events)  // everywhere step 2: what's next on her widgets
        }
    }

    private func clearWatch() {
        PhoneSurfaces.calendarRead([])  // everywhere step 2: the calendar is off: no events on her widgets
        guard watchHasEvents else { return }
        PhoneConnectivityManager.shared.sendOrQueue(.calendarPush(CalendarPush(id: UUID().uuidString,
                                                                               timestamp: Date().timeIntervalSince1970,
                                                                               events: [])))
        watchHasEvents = false
    }

    private func refreshWeather() async {
        // AGENT.md (the lead's review 3): weather off, or ask first (no turn here to ask in), sends no location
        guard let model, settings?.weatherContext == true, PhoneSoul.policy().gate("weather") == .run else {
            weatherLine = nil
            weatherSentAt = nil
            location = nil
            return
        }
        let started = gate.epoch
        // The Bridge caches for 30 minutes; a new fix more often than that changes nothing.
        if let sent = weatherSentAt, Date().timeIntervalSince(sent) < 30 * 60 { return }
        let locator = location ?? LocationOnce()
        location = locator
        let found = await locator.fix()
        guard keeps(\.weatherContext, since: started) else { return }  // turned off during the fix: send nothing
        guard let fix = found else {
            weatherLine = locator.denied ? DayContextCopy.locationDenied : "No location yet"
            return
        }
        do {
            let request = WeatherLocationRequest(latitude: fix.0, longitude: fix.1)  // rounded to ~1 km here
            var answer = try await model.client().sendWeatherLocation(request)
            if answer.bridgeHasWeatherOff {
                await model.resendBridgeSettings()
                guard keeps(\.weatherContext, since: started) else { return }
                answer = try await model.client().sendWeatherLocation(request)
            }
            guard keeps(\.weatherContext, since: started) else { return }  // off or deleted meanwhile: keep no forecast
            weatherSentAt = answer.ok ? Date() : nil
            let summary = answer.weather?.summary ?? ""
            weatherLine = summary.isEmpty ? "Weather unavailable right now" : summary
        } catch {
            guard keeps(\.weatherContext, since: started) else { return }
            weatherLine = "Bridge offline - weather not updated"
        }
    }

    private func refreshHome() async {
        guard let model, settings?.homeContext == true else {
            homeLine = nil
            return
        }
        let started = gate.epoch
        do {
            let line = try await model.client().homeStatus().line
            guard keeps(\.homeContext, since: started) else { return }
            homeLine = line
        } catch {
            guard keeps(\.homeContext, since: started) else { return }
            homeLine = "Bridge offline"
        }
    }
}
