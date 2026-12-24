// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Real tasks step 3 (docs/briefs/real-tasks.md): "Turn on everything" asks iOS for each permission her tools need, in
// AmikaCore PhonePermission's order, one at a time, each after its sentence of why. What each answer means and the
// walk's order are AmikaCore's (PermissionWalk, tested on Linux); this only asks iOS. A permission already answered is
// read, not asked again (iOS shows each sheet once). Under UI tests no system sheet is shown: every permission answers
// "allowed", except those named after -AmikaRefusePermission (to show a refused one and its Open Settings button).
// On a real iPhone, what each sheet looks like and how long the walk takes: not measured.
import Contacts
import CoreLocation
import EventKit
import Foundation
import HealthKit
import MediaPlayer
import UserNotifications
import AmikaCore

@MainActor
enum PhonePermissions {
    private static var arguments: [String] { ProcessInfo.processInfo.arguments }
    private static var uiTest: Bool { arguments.contains("-AmikaUITest") }

    /// The permissions a UI test has refused (-AmikaRefusePermission contacts,location).
    private static var refusedInTest: Set<String> {
        guard let at = arguments.firstIndex(of: "-AmikaRefusePermission"), at + 1 < arguments.count else { return [] }
        return Set(arguments[at + 1].split(separator: ",").map(String.init))
    }

    /// Asks iOS for `permission` (or reads its answer when already given).
    static func ask(_ permission: PhonePermission) async -> AbilityAnswer {
        if uiTest { return refusedInTest.contains(permission.rawValue) ? .refused : (permission == .siri ? .nothingToAsk : .allowed) }
        switch permission {
        case .notifications:
            let center = UNUserNotificationCenter.current()
            switch await center.notificationSettings().authorizationStatus {
            case .authorized, .provisional, .ephemeral: return .allowed
            case .denied: return .refused
            default:
                let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
                return granted ? .allowed : .refused
            }
        case .calendars:
            switch EKEventStore.authorizationStatus(for: .event) {
            case .fullAccess: return .allowed
            case .denied, .restricted, .writeOnly: return .refused
            default:
                let store = EKEventStore()  // kept until iOS has the answer
                let granted = (try? await store.requestFullAccessToEvents()) ?? false
                withExtendedLifetime(store) {}
                return granted ? .allowed : .refused
            }
        case .contacts:
            switch CNContactStore.authorizationStatus(for: .contacts) {
            case .authorized, .limited: return .allowed
            case .denied, .restricted: return .refused
            default:
                let granted = (try? await CNContactStore().requestAccess(for: .contacts)) ?? false
                return granted ? .allowed : .refused
            }
        case .location:
            return await LocationAsk().ask()
        case .music:
            switch MPMediaLibrary.authorizationStatus() {
            case .authorized: return .allowed
            case .notDetermined:
                let granted = await withCheckedContinuation { done in
                    MPMediaLibrary.requestAuthorization { @Sendable status in done.resume(returning: status == .authorized) }
                }
                return granted ? .allowed : .refused
            default: return .refused
            }
        case .health:
            // The same read types PhoneHealth asks for; read only, nothing written. iOS never says what was chosen.
            guard HKHealthStore.isHealthDataAvailable() else { return .unavailable }
            let read: Set<HKObjectType> = [HKCategoryType(.sleepAnalysis), HKQuantityType(.stepCount), HKQuantityType(.heartRate)]
            do { try await HKHealthStore().requestAuthorization(toShare: [], read: read) } catch { return .refused }
            return .askedNotTold
        case .siri:
            // Her App Shortcuts (AskTellIntents.swift) reach Siri with no permission to ask: SiriKit's own
            // authorization is for SiriKit intents, which she does not use.
            return .nothingToAsk
        }
    }
}

/// "While using" location: asked once, answered by the delegate's next authorization change. Bounded: a sheet left
/// open for `timeout` reads as not allowed yet (the walk shows Open Settings; nothing is lost).
@MainActor
private final class LocationAsk: NSObject, CLLocationManagerDelegate {
    static let timeout: Duration = .seconds(600)
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<AbilityAnswer, Never>?

    override init() {
        super.init()
        manager.delegate = self
    }

    private static func answer(_ status: CLAuthorizationStatus) -> AbilityAnswer? {
        switch status {
        case .authorizedWhenInUse, .authorizedAlways: return .allowed
        case .denied, .restricted: return .refused
        default: return nil
        }
    }

    func ask() async -> AbilityAnswer {
        if let known = Self.answer(manager.authorizationStatus) { return known }
        let timer = Task { @MainActor [weak self] in
            try? await Task.sleep(for: LocationAsk.timeout)
            if !Task.isCancelled { self?.finish(.refused) }
        }
        defer { timer.cancel() }
        return await withCheckedContinuation { continuation in
            waiting = continuation
            manager.requestWhenInUseAuthorization()
        }
    }

    private func finish(_ answer: AbilityAnswer) {
        waiting?.resume(returning: answer)
        waiting = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            if let answer = LocationAsk.answer(status) { self.finish(answer) }
        }
    }
}
