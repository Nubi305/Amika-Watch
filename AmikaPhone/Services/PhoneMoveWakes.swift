// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// docs/briefs/awake-2.md step 2: wakes when they move (AmikaCore MoveWakes decides; this file asks iOS). The
// significant-change service and visits only: iOS wakes the app in the background, or relaunches it, when the person
// has gone somewhere new. Each wake keeps the place (PhoneWhereabouts) and plans the leave-time nudges and the place
// reminders again. No continuous location: nothing here starts location updates or a background location session,
// and the app has no location background mode (AmikaCore's MoveWakeSourceTests reads this file and Info.plist).
//
// Off by default: one switch in Settings > Place reminders (R-016). Turning it on asks iOS for "Always" through the
// place reminders' own asker (PhonePlaceAccess), never at launch and never before the switch.
//
// NOT MEASURED: any wake on a real iPhone, how often iOS gives one, battery.
import AmikaCore
import CoreLocation
import Foundation

@MainActor
final class PhoneMoveWakes: NSObject, CLLocationManagerDelegate {
    static let shared = PhoneMoveWakes()
    private let manager = CLLocationManager()
    private var running: Set<MoveWakes.Service> = []
    private var lastPlan: Date?

    override init() {
        super.init()
        manager.delegate = self
    }

    var on: Bool { MoveWakes.enabled(UserDefaults.standard.object(forKey: MoveWakes.switchKey) as? Bool) }
    private var always: Bool { manager.authorizationStatus == .authorizedAlways }
    private var denied: Bool { [.denied, .restricted].contains(manager.authorizationStatus) }

    /// Settings' line under the switch.
    var status: String? { MoveWakes.status(on: on, always: always, denied: denied) }

    /// At launch (iOS relaunches the app in the background for a move or a visit: the services must be asked for
    /// again to get the event), and after the switch or iOS's permission changes.
    func start() {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        let want = MoveWakes.services(on: on, always: always)
        if want.contains(.significantChanges), CLLocationManager.significantLocationChangeMonitoringAvailable() {
            manager.startMonitoringSignificantLocationChanges()
        } else if running.contains(.significantChanges) {
            manager.stopMonitoringSignificantLocationChanges()
        }
        if want.contains(.visits) { manager.startMonitoringVisits() } else if running.contains(.visits) { manager.stopMonitoringVisits() }
        running = want
    }

    /// The switch. On: iOS is asked for "Always" when it has not given it (its own prompt, once); the services start
    /// only if it did. Off: both stop.
    func set(_ value: Bool) async {
        UserDefaults.standard.set(value, forKey: MoveWakes.switchKey)
        if value, !always, !denied { _ = await PhonePlaceAccess().requestAlways() }
        start()
    }

    /// Delete All: the switch is off again and iOS wakes her for nothing.
    func wipe() {
        UserDefaults.standard.removeObject(forKey: MoveWakes.switchKey)
        manager.stopMonitoringSignificantLocationChanges()
        manager.stopMonitoringVisits()
        running = []
        lastPlan = nil
    }

    /// A wake with a place: kept, then the plans that depend on where they are run again. Twice in a few minutes for
    /// the same stay plans once (MoveWakes.plans).
    private func woke(_ fix: MoveFix) async {
        let now = Date()
        guard on, MoveWakes.accepts(fix, now: now), !PhoneIntentDoor.deleting else { return }
        let before = PhoneWhereabouts.kept.place
        PhoneWhereabouts.saw(latitude: fix.latitude, longitude: fix.longitude, at: fix.at)
        guard let after = PhoneWhereabouts.kept.place,
              MoveWakes.plans(before: before, after: after, lastPlan: lastPlan, now: now) else { return }
        lastPlan = now
        let settings = PhoneIntentDoor.model?.settings ?? PhoneModel.loadSettings()
        await PhoneLeaveTime.refresh(settings: settings, front: false, fix: (fix.latitude, fix.longitude, fix.at))
        PhonePlaceReminders.shared.start()  // listens again, watches again what iOS lost, rings what is due
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        let fix = MoveFix(latitude: last.coordinate.latitude, longitude: last.coordinate.longitude, at: last.timestamp,
                          accuracy: last.horizontalAccuracy)
        Task { @MainActor in await PhoneMoveWakes.shared.woke(fix) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didVisit visit: CLVisit) {
        let arrived = visit.arrivalDate == .distantPast ? nil : visit.arrivalDate
        let left = visit.departureDate == .distantFuture ? nil : visit.departureDate
        let spot = (visit.coordinate.latitude, visit.coordinate.longitude, visit.horizontalAccuracy)
        Task { @MainActor in await PhoneMoveWakes.shared.visited(spot, arrived: arrived, left: left) }
    }

    /// A visit. Finished (iOS gives both times once they have left): it counts toward home and work (step 3). Still
    /// there (no leaving time yet): a place to plan from.
    private func visited(_ spot: (Double, Double, Double), arrived: Date?, left: Date?) async {
        guard on, !PhoneIntentDoor.deleting else { return }
        if let arrived, let left {
            PhoneWhereabouts.visited(latitude: spot.0, longitude: spot.1, arrived: arrived, left: left)
            return
        }
        guard left == nil else { return }
        await woke(MoveFix(latitude: spot.0, longitude: spot.1, at: Date(), accuracy: spot.2))
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}  // no place this time: nothing changes

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in PhoneMoveWakes.shared.start() }  // "Always" given or taken back in the Settings app
    }
}
