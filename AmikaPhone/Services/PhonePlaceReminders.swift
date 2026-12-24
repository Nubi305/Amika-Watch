// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// docs/briefs/place-remind.md: reminders that ring when the person arrives at or leaves a place. AmikaCore decides
// everything (the words, the read-back, what rings, the limit, the problems: HandsPlaceRemind, PlaceReminders); this
// file asks iOS: CLMonitor watches the circles, CLLocationManager asks for "Always" (only when the first place
// reminder is set), MapKit finds a named place, UNUserNotificationCenter rings her line.
//
// Privacy (D-009): no location history. Only the places she was asked to watch, home and work, in a private file out
// of backups (PrivateFiles.placeReminders). Nothing leaves the iPhone but a named place's Maps search (its words and
// the area, as Apple Maps sends). AGENT.md's places.remind off: nothing is looked up, set or asked of iOS (AgentHands
// gates the hands before `lookup` or `set`); turning it off stops every watch iOS keeps for the app and drops the
// reminders (home and work stay), and CLMonitor is not opened at launch while it is off (review-53). Delete All stops
// every watch, kept or not.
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
    /// Opened once, by the first caller; any other caller during the open waits for that one (crash-audit item 3: a
    /// second call while the first awaited `CLMonitor(_:)` opened a second monitor with the same name).
    private let monitor = AsyncOnce<CLMonitor> { await CLMonitor(PhonePlaceMonitor.name) }

    private func get() async -> CLMonitor {
        await monitor.value()
    }

    func available() async -> Bool {
        CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self)
    }

    func watch(id: String, latitude: Double, longitude: Double, radius: Double) async throws {
        let condition = CLMonitor.CircularGeographicCondition(
            center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude), radius: radius)
        // No state assumed (review-53): iOS works out where they are and sends it as the first event, which
        // PlaceReminders takes as where they were when it was set, never as an arrival or a leaving.
        await get().add(condition, identifier: id)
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

    /// The checkup: whether iOS lists `id` among the places it watches, and what it last said against it.
    func watched(_ id: String) async -> (listed: Bool, against: Set<PlaceDiagnostic>) {
        let monitor = await get()
        guard await monitor.identifiers.contains(id) else { return (false, []) }
        guard let last = await monitor.record(for: id)?.lastEvent else { return (true, []) }
        var against = Self.diagnostics(last)
        if last.state == .unmonitored { against.insert(.unmonitored) }
        return (true, against)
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
                var flags = Self.diagnostics(event)
                if event.state == .unmonitored { flags.insert(.unmonitored) }  // said, never passed over (review-53)
                await handle(event.identifier, state, flags)
            }
        } catch {
            // The stream ended (iOS stopped it): the next launch starts it again.
        }
    }
}

/// Location permission for place reminders: "Always", asked once, when the first one is set.
@MainActor
final class PhonePlaceAccess: NSObject, PlaceAccessing, CLLocationManagerDelegate {
    /// How long a prompt may take to answer, while it shows.
    static let timeout: Duration = .seconds(120)
    /// How long to wait for iOS to show the "While Using" -> "Always" upgrade: when it shows none (it shows it once,
    /// ever) nothing answers, and the turn goes on.
    static let noPromptWait: Duration = .seconds(3)
    /// NSLocationTemporaryUsageDescriptionDictionary's key in Info.plist: the sentence iOS shows for Precise Location.
    static let purposeKey = "PlaceReminders"
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<Void, Never>?
    /// iOS showed its prompt: the app went inactive after the request.
    private(set) var promptShown = false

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

    /// Never asked: iOS's own prompt. "While Using": the one upgrade to "Always" iOS allows (PlaceReminders asks it
    /// once ever). Waits for their answer: the authorization changes, or the app is active again after the prompt
    /// (they kept "While Using"); when iOS shows no prompt, `noPromptWait`.
    func requestAlways() async -> PlaceAccess {
        let status = manager.authorizationStatus
        guard status == .notDetermined || status == .authorizedWhenInUse else { return await access() }
        promptShown = false
        let center = NotificationCenter.default
        let resigned = center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { @Sendable _ in
            Task { @MainActor [weak self] in self?.promptShown = true }
        }
        let back = center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { @Sendable _ in
            Task { @MainActor [weak self] in if self?.promptShown == true { self?.finish() } }
        }
        defer { center.removeObserver(resigned); center.removeObserver(back) }
        let timer = Task { @MainActor [weak self] in
            try? await Task.sleep(for: PhonePlaceAccess.noPromptWait)
            if Task.isCancelled { return }
            if self?.promptShown != true { self?.finish(); return }
            try? await Task.sleep(for: PhonePlaceAccess.timeout)
            if !Task.isCancelled { self?.finish() }
        }
        defer { timer.cancel() }
        await withCheckedContinuation { continuation in
            waiting = continuation
            manager.requestAlwaysAuthorization()
        }
        return await access()
    }

    /// Approximate location: iOS's Precise Location prompt for now (its sentence: Info.plist's purpose key). Only the
    /// Settings app keeps it on; PlaceReminders says so (PlaceProblem.preciseForNow).
    func requestPrecise() async -> PlaceAccess {
        if manager.accuracyAuthorization == .reducedAccuracy {
            _ = try? await manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: Self.purposeKey)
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
            // a "While Using" kept on the upgrade prompt changes nothing: the app becoming active ends that wait
            if status != .notDetermined, status != .authorizedWhenInUse || !self.promptShown { self.finish() }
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
    /// crisis-late (D-67001): what is watched now, each with the turn that set it (LateFlag.undo reads it).
    var orders: [PlaceRemindOrder] { core.watches.map(\.order) }

    /// At launch (iOS relaunches the app in the background for a watched place's event): listens, watches again what
    /// iOS lost and stops what she no longer keeps (PlaceReminders.reconcile), and rings a leave held when the app
    /// last stopped. Nothing is asked of iOS when nothing is watched.
    func start() {
        guard !core.watches.isEmpty else { return }
        // review-53: off, CLMonitor is not opened to listen; what is still watched is stopped once, then nothing more.
        if Self.off { Task { await turnedOff() }; return }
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

    private static var off: Bool { PhoneSoul.policy().gate("places.remind") == .refuse }

    /// AGENT.md's places.remind turned off (Settings, or AGENT.md read with it off): every watch stops, iOS's too,
    /// the reminders go, home and work stay, and the listening stops (PlaceReminders.turnedOff).
    func turnedOff() async {
        listening?.cancel()
        listening = nil
        await core.turnedOff()
    }

    private func handle(_ id: String, _ event: PlaceEvent?, _ flags: Set<PlaceDiagnostic>) async {
        guard id != HandsItem.placeId else { return }  // the checkup's made-up place: its row says what iOS answered
        // AGENT.md off (changed without Settings): nothing rings, and every watch stops now.
        if Self.off { await turnedOff(); return }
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
        let status = await Deadline.value(within: AwaitBound.settings) { () async -> UNAuthorizationStatus? in
            await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        }
        if status == .denied { return HandsLine.notAllowed }
        if status == .notDetermined {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        }
        let failed = await core.set(order, now: Date())
        if failed == nil { listen() }
        return failed
    }

    /// Said once after a reminder was set (Precise Location on only for now), else nil.
    func note() -> String? { core.takeNote() }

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
        let asked = Handed(request)
        let items = await Deadline.value(within: AwaitBound.maps) { @MainActor () async -> Handed<[MKMapItem]>? in
            Handed((try? await MKLocalSearch(request: asked.value).start().mapItems) ?? [])
        }?.value ?? []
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
        // crisis-late (audit hole 7): the backstop reads what they typed; it is never echoed
        if PlaceReminders.imHereFlagged(place) {
            SpeaksFirstPhone.turnRead(.flagged)
            PhoneNeedsYou.shared.flagged("imhere-" + UUID().uuidString)
            return PlaceReminders.imHereCrisis
        }
        // and the full screen, as an intent's fields are (PhoneModel.intentScreen marks her care and needs-you)
        // (the Fable re-audit, item 2: bounded; no reading in time rings nothing)
        if let model = PhoneIntentDoor.model {
            switch await model.boundedScreen(place) {
            case .unfinished: return LateFlag.couldNotFinish
            case .read(let care?) where care.showsCard: return PlaceReminders.imHereCrisis
            case .read: break
            }
        }
        let care = SpeaksFirstPhone.book.careEpisode(turn: nil, at: Date())
        let fired = await core.imHere(place, leaving: leaving, careEpisode: care)
        for fire in fired { await post(fire) }
        return PlaceReminders.imHereLine(fired: fired)
    }

    func remove(_ id: String) async { await core.remove(id) }

    // The checkup's made-up place (HandsItem.placeId), through the one monitor her place reminders use; never in her book.
    func checkupWatch() async throws {
        guard await monitor.available() else { throw HandsFailure.place(.conditionUnsupported) }
        try await monitor.watch(id: HandsItem.placeId, latitude: HandsItem.placeLatitude, longitude: HandsItem.placeLongitude,
                                radius: 200)
    }
    /// Whether iOS's own list has it; throws iOS's reason when it says it cannot watch it.
    func checkupWatched() async throws -> Bool {
        let (listed, against) = await monitor.watched(HandsItem.placeId)
        if let why = PlaceDiagnostic.allCases.first(where: against.contains) { throw HandsFailure.place(why) }
        return listed
    }
    func checkupListed() async -> Bool { await monitor.watched(HandsItem.placeId).listed }
    func checkupStop() async { await monitor.stop(id: HandsItem.placeId) }

    func setAnchor(_ place: PlaceRemindAsk.Place, _ spot: PlaceSpot?) { core.setAnchor(place, spot) }

    /// Settings: why place reminders cannot ring, in her words; nil when nothing is wrong.
    func status() async -> String? { await core.status() }

    /// Delete All: every watch stops (what iOS watches for the app, kept or not), home and work go, the file goes; the
    /// listening stops.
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
        // the Fable re-audit, item 3: its turns, so a late flag on them takes it off the Lock Screen once it rang
        if !fire.turns.isEmpty { content.userInfo = [LateFlag.turnKey: fire.turns] }
        // Delete All: wipeThisPhone removes every pending and delivered notification (DeleteAll.Store.notifications).
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: LateFlag.placeNotificationId(fire.id),
                                                                                content: content, trigger: nil))
    }
}
