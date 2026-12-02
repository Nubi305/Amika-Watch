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

    func requestAccess() async -> Bool {
        (try? await store.requestFullAccessToEvents()) ?? false
    }
}

/// One reduced-accuracy location fix, asked for only while Weather is on.
@MainActor
final class LocationOnce: NSObject, CLLocationManagerDelegate {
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

    /// (latitude, longitude), or nil when not allowed or no fix came.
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

    /// The Settings rows' status lines.
    private(set) var calendarLine: String?
    private(set) var weatherLine: String?
    private(set) var homeLine: String?

    private weak var model: PhoneModel?
    private let calendarSource = EventKitCalendarSource()
    private var location: LocationOnce?
    private var sentSwitches: [Bool]?
    private var watchHasEvents = false
    private var weatherSentAt: Date?
    private var running = false
    private var observer: NSObjectProtocol?

    private var isUITest: Bool { ProcessInfo.processInfo.arguments.contains("-AmikaUITest") }

    func attach(_ model: PhoneModel) {
        self.model = model
        guard observer == nil, !isUITest else { return }
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: nil, queue: .main) { _ in
            Task { @MainActor in await DayContextRelay.shared.refresh() }
        }
    }

    /// Sends what is on, clears what is off. Never asks for a permission whose switch is off.
    func refresh() async {
        guard let model, !running, !isUITest else { return }
        running = true
        defer { running = false }
        let settings = model.settings
        await syncSwitches(settings, model: model)
        await refreshCalendar(settings, model: model)
        await refreshWeather(settings, model: model)
        await refreshHome(settings, model: model)
    }

    /// The Bridge acts on these switches itself (it refuses data while a switch is off), so it gets the whole settings
    /// dictionary whenever one of them changed (the iPhone is the source of truth, spec 16.8).
    private func syncSwitches(_ settings: AmikaSettings, model: PhoneModel) async {
        let switches = [settings.calendarContext, settings.weatherContext, settings.homeContext]
        guard switches != sentSwitches else { return }
        if (try? await model.client().updateSettings(settings.bridgeSettings)) != nil { sentSwitches = switches }
    }

    private func refreshCalendar(_ settings: AmikaSettings, model: PhoneModel, asked: Bool = false) async {
        switch CalendarContext.plan(settings: settings, source: calendarSource, now: Date()) {
        case .off:
            calendarLine = nil
            clearWatch()
        case .askPermission:
            guard !asked else { return }
            _ = await calendarSource.requestAccess()
            await refreshCalendar(settings, model: model, asked: true)
        case .denied:
            calendarLine = DayContextCopy.calendarDenied
            clearWatch()
        case .send(let events):
            let request = CalendarContext.request(events, timeZone: .current)
            do {
                var answer = try await model.client().sendCalendarContext(request)
                if answer.bridgeHasCalendarOff {  // the Bridge missed the switch: send the settings, try once more
                    _ = try await model.client().updateSettings(settings.bridgeSettings)
                    answer = try await model.client().sendCalendarContext(request)
                }
                calendarLine = answer.ok ? nil : "Not sent to the Bridge"
            } catch {
                calendarLine = "Bridge offline - events not sent"
            }
            let now = Date()
            let first = events.first.map { NextEventText.line($0, now: now, calendar: .current, clock: .preferred()) }
            calendarLine = calendarLine ?? first ?? "No events in the next 24 hours"
            PhoneConnectivityManager.shared.sendOrQueue(.calendarPush(CalendarPush(id: UUID().uuidString,
                                                                                   timestamp: now.timeIntervalSince1970,
                                                                                   events: events)))
            watchHasEvents = !events.isEmpty
        }
    }

    private func clearWatch() {
        guard watchHasEvents else { return }
        PhoneConnectivityManager.shared.sendOrQueue(.calendarPush(CalendarPush(id: UUID().uuidString,
                                                                               timestamp: Date().timeIntervalSince1970,
                                                                               events: [])))
        watchHasEvents = false
    }

    private func refreshWeather(_ settings: AmikaSettings, model: PhoneModel) async {
        guard settings.weatherContext else {
            weatherLine = nil
            weatherSentAt = nil
            location = nil
            return
        }
        // The Bridge caches for 30 minutes; a new fix more often than that changes nothing.
        if let sent = weatherSentAt, Date().timeIntervalSince(sent) < 30 * 60 { return }
        let locator = location ?? LocationOnce()
        location = locator
        guard let fix = await locator.fix() else {
            weatherLine = locator.denied ? DayContextCopy.locationDenied : "No location yet"
            return
        }
        do {
            let request = WeatherLocationRequest(latitude: fix.0, longitude: fix.1)  // rounded to ~1 km here
            var answer = try await model.client().sendWeatherLocation(request)
            if answer.bridgeHasWeatherOff {
                _ = try await model.client().updateSettings(settings.bridgeSettings)
                answer = try await model.client().sendWeatherLocation(request)
            }
            weatherSentAt = answer.ok ? Date() : nil
            let summary = answer.weather?.summary ?? ""
            weatherLine = summary.isEmpty ? "Weather unavailable right now" : summary
        } catch {
            weatherLine = "Bridge offline - weather not updated"
        }
    }

    private func refreshHome(_ settings: AmikaSettings, model: PhoneModel) async {
        guard settings.homeContext else {
            homeLine = nil
            return
        }
        do {
            homeLine = try await model.client().homeStatus().line
        } catch {
            homeLine = "Bridge offline"
        }
    }
}
