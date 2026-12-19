// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// docs/briefs/place-remind.md: reminders that ring when the person arrives at or leaves a place. AmikaCore decides
// everything (the words, the read-back, what rings, the limit, the problems: HandsPlaceRemind, PlaceReminders); this
// file asks iOS: CLMonitor watches the circles, CLLocationManager asks for "Always" (only when the first place
// reminder is set), MapKit finds a named place, UNUserNotificationCenter rings her line.
//
// Privacy (D-009): no location history. Only the places she was asked to watch, home and work, in a private file out
// of backups (PrivateFiles.placeReminders). Nothing leaves the iPhone but a named place's Maps search (its words and
// the area, as Apple Maps sends). AGENT.md's places.remind off: nothing is looked up, set or asked of iOS (AgentHands
// gates the hands before `lookup` or `set`), and a watch that still rings is not rung. Delete All stops every watch.
//
// NOT MEASURED: a real geofence ringing on an iPhone, how long iOS takes to wake the app for it, battery, and iOS's
// "Always" prompt flow. Developer Mode device tests come later (the brief).
import AmikaCore
import CoreLocation
import Foundation
import MapKit
import UIKit
import UserNotifications

/// CLMonitor behind AmikaCore's PlaceMonitoring. One monitor, by name: iOS keeps its conditions across launches and
/// wakes the app for their events.
actor PhonePlaceMonitor: PlaceMonitoring {
    static let name = "AmikaPlaceReminders"
    private var monitor: CLMonitor?

    private func get() async -> CLMonitor {
        if let monitor { return monitor }
        let made = await CLMonitor(Self.name)
        monitor = made
        return made
    }

    func available() async -> Bool {
        CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self)
    }

    func watch(id: String, latitude: Double, longitude: Double, radius: Double) async throws {
        let condition = CLMonitor.CircularGeographicCondition(
            center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude), radius: radius)
        // Assumed outside: an event comes at once when they are inside already (PlaceReminders.startGrace reads it).
        await get().add(condition, identifier: id, assuming: .unsatisfied)
    }

    func stop(id: String) async {
        await get().remove(id)
    }

    /// iOS's reasons it cannot watch, as AmikaCore names them (PlaceDiagnostic.problem says them).
    static func diagnostics(_ event: CLMonitor.Event) -> Set<PlaceDiagnostic> {
        let flags: [(Bool, PlaceDiagnostic)] = [
            (event.authorizationDenied, .authorizationDenied), (event.authorizationDeniedGlobally, .authorizationDeniedGlobally),
            (event.authorizationRestricted, .authorizationRestricted), (event.insufficientlyInUse, .insufficientlyInUse),
            (event.accuracyLimited, .accuracyLimited), (event.conditionLimitExceeded, .conditionLimitExceeded),
            (event.conditionUnsupported, .conditionUnsupported), (event.persistenceUnavailable, .persistenceUnavailable),
            (event.serviceSessionRequired, .serviceSessionRequired)]
        return Set(flags.filter(\.0).map(\.1))
    }

    /// What iOS still watches for her (a book lost while its watches stayed: `PhonePlaceReminders.start` stops them).
    func identifiers() async -> [String] {
        await get().identifiers
    }

    /// Each event as (id, entered, exited or nil for an unknown state, and iOS's diagnostics on it).
    func events(_ handle: @escaping @Sendable (String, PlaceEvent?, Set<PlaceDiagnostic>) async -> Void) async {
        let monitor = await get()
        do {
            for try await event in await monitor.events {
                let state: PlaceEvent? = switch event.state {
                case .satisfied: .entered
                case .unsatisfied: .exited
                default: nil
                }
                await handle(event.identifier, state, Self.diagnostics(event))
            }
        } catch {
            // The stream ended (iOS stopped it): the next launch starts it again.
        }
    }
}

/// Location permission for place reminders: "Always", asked once, when the first one is set.
@MainActor
final class PhonePlaceAccess: NSObject, PlaceAccessing, CLLocationManagerDelegate {
    static let timeout: Duration = .seconds(120)
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<Void, Never>?

    override init() {
        super.init()
        manager.delegate = self
    }

    func access() async -> PlaceAccess {
        PhonePlaceAccess.map(manager.authorizationStatus, reduced: manager.accuracyAuthorization == .reducedAccuracy)
    }

    nonisolated static func map(_ status: CLAuthorizationStatus, reduced: Bool) -> PlaceAccess {
        switch status {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        case .restricted: return .restricted
        case .authorizedAlways: return reduced ? .reducedAccuracy : .always
        case .authorizedWhenInUse: return reduced ? .reducedAccuracy : .whenInUse
        @unknown default: return .denied
        }
    }

    func requestAlways() async -> PlaceAccess {
        // Only while never asked (PlaceReminders.set asks then): iOS shows no prompt otherwise, and nothing would answer.
        if manager.authorizationStatus == .notDetermined {
            let timer = Task { @MainActor [weak self] in
                try? await Task.sleep(for: PhonePlaceAccess.timeout)
                if !Task.isCancelled { self?.finish() }
            }
            defer { timer.cancel() }
            await withCheckedContinuation { continuation in
                waiting = continuation
                manager.requestAlwaysAuthorization()
            }
        }
        return await access()
    }

    private func finish() {
        waiting?.resume()
        waiting = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            if status != .notDetermined { self.finish() }
        }
    }
}

@MainActor
final class PhonePlaceReminders {
    static let shared = PhonePlaceReminders()

    private let monitor: PhonePlaceMonitor
    private let permission: PhonePlaceAccess
    private var locator: LocationOnce?
    private var listening: Task<Void, Never>?
    let core: PlaceReminders

    private init() {
        let monitor = PhonePlaceMonitor(), permission = PhonePlaceAccess()
        self.monitor = monitor
        self.permission = permission
        core = PlaceReminders(monitor: monitor, access: permission,
                              stored: PhonePrivateFiles.file(PrivateFiles.placeReminders).read()) { data in
            PhonePrivateFiles.write(PrivateFiles.placeReminders, data)
        }
    }

    var anchors: PlaceAnchors { core.anchors }

    /// At launch (iOS relaunches the app in the background for a watched place's event): listens, watches again what
    /// iOS lost and stops what she no longer keeps (PlaceReminders.reconcile), and rings a leave held when the app
    /// last stopped. Nothing is asked of iOS when nothing is watched.
    func start() {
        guard !core.watches.isEmpty else { return }
        listen()
        Task {
            if let line = await core.reconcile(watching: await monitor.identifiers()) { await say(line) }
            await ringDue()
        }
    }

    private func listen() {
        guard listening == nil else { return }
        listening = Task { [monitor] in
            await monitor.events { id, event, flags in
                await PhonePlaceReminders.shared.handle(id, event, flags)
            }
        }
    }

    private func handle(_ id: String, _ event: PlaceEvent?, _ flags: Set<PlaceDiagnostic>) async {
        // AGENT.md off: what was watched before does not ring (and is stopped when they next set or remove one).
        guard PhoneSoul.policy().gate("places.remind") != .refuse else { return }
        // Never silent: a problem iOS reports is said once, in her words, and shown in Settings.
        if let line = core.diagnosed(flags) { await say(line) }
        guard let event else { return }
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: Date())
        if let fire = await core.event(id, event, now: Date(), careEpisode: care) { await post(fire) }
        if core.holding { await holdThenRing() }
    }

    /// A leave is held `PlaceReminders.exitHold` (a re-entry inside it was jitter), then rings. iOS is asked for the
    /// few seconds in the background; if it suspends the app anyway, the next launch rings it (`start`).
    private func holdThenRing() async {
        let task = UIApplication.shared.beginBackgroundTask(withName: "amika.place-hold", expirationHandler: nil)
        try? await Task.sleep(for: .seconds(PlaceReminders.exitHold + 0.5))
        await ringDue()
        if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
    }

    private func ringDue() async {
        guard PhoneSoul.policy().gate("places.remind") != .refuse else { return }
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: Date())
        for fire in await core.due(now: Date(), careEpisode: care) { await post(fire) }
    }

    /// Her line on why a place reminder cannot ring, as a notification (said once per problem).
    private func say(_ line: String) async {
        await post(PlaceFire(id: "problem", title: PlaceReminders.title, body: line))
    }

    /// The hands' yes: watch it. nil when it is watched, else her line for why not (said, and shown in Settings).
    func set(_ order: PlaceRemindOrder) async -> String? {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        if settings.authorizationStatus == .denied { return HandsLine.notAllowed }
        if settings.authorizationStatus == .notDetermined {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        }
        let failed = await core.set(order, now: Date())
        if failed == nil { listen() }
        return failed
    }

    /// A named place, or the address they gave for home or work, found with MapKit near them (when iOS allows a
    /// fix), read back for their yes. The order is what their yes sets.
    func lookup(_ lookup: PlaceLookup) async -> (HandsErrandResult, PlaceRemindOrder?) {
        let here = await fix()
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = lookup.query
        request.resultTypes = lookup.saveAs == nil ? [.pointOfInterest, .address] : [.address, .pointOfInterest]
        if let here {
            let span = HandsPlaces.routeMeters * 2
            request.region = MKCoordinateRegion(center: here.coordinate, latitudinalMeters: span, longitudinalMeters: span)
        }
        let items = (try? await MKLocalSearch(request: request).start().mapItems) ?? []
        let nearest = here.map { h in items.min { h.distance(from: $0.location) < h.distance(from: $1.location) } } ?? items.first
        let found = nearest.map { item in
            PlaceSpot(name: item.name ?? lookup.query, latitude: item.location.coordinate.latitude,
                      longitude: item.location.coordinate.longitude)
        }
        let metric = Locale.current.measurementSystem != .us
        var distance: String?
        if let here, let nearest { distance = HandsPlaces.distance(here.distance(from: nearest.location), metric: metric) }
        let said = HandsPlaceRemind.lookedUp(lookup, found: found, distance: distance)
        return (said.order == nil ? .failed(said.line) : .answered(said.line, from: "Apple Maps"), said.order)
    }

    /// Settings' "Find" for home or work: the address as Maps found it, or nil.
    func find(address: String) async -> PlaceSpot? {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = address
        request.resultTypes = [.address, .pointOfInterest]
        guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else { return nil }
        let name = HandsPlaceRemind.screenedName(item.name ?? address) ?? address
        return PlaceSpot(name: name, latitude: item.location.coordinate.latitude, longitude: item.location.coordinate.longitude)
    }

    private func fix() async -> CLLocation? {
        let finder = locator ?? LocationOnce()
        locator = finder
        guard !finder.denied, let at = await finder.fix() else { return nil }
        return CLLocation(latitude: at.0, longitude: at.1)
    }

    /// The fallback: an "I'm here" from a Shortcuts automation. Her line for the automation's result.
    func imHere(_ place: String, leaving: Bool) async -> String {
        guard PhoneSoul.policy().gate("places.remind") != .refuse else { return AgentPolicy.offReply }
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: Date())
        let fired = await core.imHere(place, leaving: leaving, careEpisode: care)
        for fire in fired { await post(fire) }
        return fired.isEmpty ? "No place reminder for \(place) right now." : fired.map(\.body).joined(separator: " ")
    }

    func remove(_ id: String) async { await core.remove(id) }

    func setAnchor(_ place: PlaceRemindAsk.Place, _ spot: PlaceSpot?) { core.setAnchor(place, spot) }

    /// Settings: why place reminders cannot ring, in her words; nil when nothing is wrong.
    func status() async -> String? { await core.status() }

    /// Delete All: every watch stops, home and work go, the file goes; the listening stops.
    func wipe() async {
        listening?.cancel()
        listening = nil
        await core.deleteAll()
        PhonePrivateFiles.file(PrivateFiles.placeReminders).remove()
    }

    /// Her line as a notification, now: her name, her words. Time-sensitive, never critical. The body follows iOS's
    /// Show Previews (its own placeholder when hidden).
    private func post(_ fire: PlaceFire) async {
        let content = UNMutableNotificationContent()
        content.title = fire.title
        content.body = fire.body
        content.sound = .default
        content.threadIdentifier = "amika.place-reminders"
        content.interruptionLevel = .timeSensitive
        // Delete All: wipeThisPhone removes every pending and delivered notification (DeleteAll.Store.notifications).
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "amika.place.\(fire.id)",
                                                                                content: content, trigger: nil))
    }
}
