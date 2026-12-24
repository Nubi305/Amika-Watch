// docs/briefs/phone-hands.md part 2: timers and alarms with AlarmKit (iOS 26), which rings through silent mode and
// Focus like the Clock app's, else PhoneHands falls back to a notification. A timer is booked as an alarm at its end
// time (no countdown on the Lock Screen: that needs a widget extension this app does not have).
// The permission is asked the first time he asks for one (in context); refused, she says so (HandsLine.alarmNotAllowed).
// Not compiled in the Linux container: AlarmKit exists only in Apple's SDK. Not measured: an alarm ringing on a phone.
import Foundation
import AmikaCore
#if canImport(AlarmKit)
import AlarmKit
import AppIntents
import SwiftUI
#endif

/// What PhoneHands needs from an alarm service.
@MainActor
protocol PhoneAlarmBooking {
    /// True once booked, false when refused, nil when iOS did not answer within PhoneHands.bookWait (round 30: what
    /// is booked after that is withdrawn, so what rings is what is in her list).
    func schedule(_ booking: HandsBooking) async -> Bool?
    /// Whether iOS lets her set alarms: a false from `schedule` is then the system's refusal, not a permission.
    var allowed: Bool { get }
    /// True when the system cancelled it (round 28: never "cancelled" on a refused call).
    func cancel(_ booking: HandsBooking) -> Bool
}

@MainActor
enum PhoneHandsAlarms {
    /// AlarmKit where this iOS has it; nil: notifications.
    static var available: (any PhoneAlarmBooking)? {
        if PhoneHandsSeam.noAlarmKit { return nil }
        #if canImport(AlarmKit)
        return AlarmKitBooking()
        #else
        return nil
        #endif
    }

    /// AlarmKit's own answer, never asked for here. Settings and the checkup's rows read it (HandsTable).
    static var state: HandsPermissionState {
        #if canImport(AlarmKit)
        switch AlarmManager.shared.authorizationState {
        case .authorized: return .allowed
        case .denied: return .refused
        case .notDetermined: return .notAsked
        @unknown default: return .unknown
        }
        #else
        return .unavailable
        #endif
    }

    /// iOS's own question, from her permission's line in Settings.
    static func ask() async {
        #if canImport(AlarmKit)
        _ = try? await AlarmManager.shared.requestAuthorization()
        #endif
    }

    /// Her made-up alarms that iOS's own list holds (HandsItem.bookingIds): the id and when each rings.
    static func madeUp() throws -> [(id: String, at: Date?)] {
        #if canImport(AlarmKit)
        guard AlarmManager.shared.authorizationState == .authorized else { return [] }
        return try AlarmManager.shared.alarms.compactMap { alarm -> (id: String, at: Date?)? in
            let id = alarm.id.uuidString
            guard HandsItem.bookingIds.contains(id) else { return nil }
            if case .fixed(let at)? = alarm.schedule { return (id, at) }
            return (id, nil)
        }
        #else
        return []
        #endif
    }
}

#if canImport(AlarmKit)
/// her-morning step 3: "I'm up" on a ringing alarm of hers: the alarm stops, and her morning line comes through the gate.
/// It runs in the app's process with the phone locked. Not measured on a device.
struct AlarmUpIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "I'm up"
    static let isDiscoverable = false

    @Parameter(title: "Alarm") var alarmId: String

    init() {}
    init(alarmId: String) { self.alarmId = alarmId }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmId) { try? AlarmManager.shared.stop(id: id) }  // first: it is loud
        await PhoneMorningTrigger.happened(.woke(Date()), settings: PhoneIntentDoor.model?.settings ?? AmikaSettings())
        return .result()
    }
}

/// Nothing of his rides in the alarm's metadata.
struct HandsAlarmMetadata: AlarmMetadata {}

@MainActor
struct AlarmKitBooking: PhoneAlarmBooking {
    var allowed: Bool { AlarmManager.shared.authorizationState == .authorized }

    func schedule(_ booking: HandsBooking) async -> Bool? {
        let manager = AlarmManager.shared
        guard let id = UUID(uuidString: booking.id) else { return false }
        if manager.authorizationState == .notDetermined {
            _ = try? await manager.requestAuthorization()  // his answer to the prompt: not bounded
        }
        guard manager.authorizationState == .authorized else { return false }
        // Round 30 (nit): iOS's answer to the booking, awaited bookWait at most, as a notification's is (PhoneHands.notify).
        // No answer in time: withdrawn, and an answer that comes after withdraws what it booked.
        let wait = HandsWait()
        let answer = await Deadline.value(within: PhoneHands.bookWait) { () async -> Bool? in
            do {
                _ = try await AlarmManager.shared.schedule(id: id, configuration: Self.configuration(booking))
                if wait.gaveUp { Self.withdraw(id) }
                return true
            } catch {
                HandsRefusal.current?.note(error)
                return false
            }
        }
        if answer == nil {
            wait.giveUp()
            Self.withdraw(id)
        }
        return answer
    }

    /// A booking she gave up waiting for is withdrawn; if iOS has none by that id there is nothing to withdraw.
    nonisolated static func withdraw(_ id: UUID) {
        do { try AlarmManager.shared.cancel(id: id) } catch {}
    }

    nonisolated static func configuration(_ booking: HandsBooking) -> AlarmManager.AlarmConfiguration<HandsAlarmMetadata> {
        let stop = AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill")
        // research idea #3: an urgent reminder rings as an alarm and shows what they asked to be reminded of, as her
        // reminder notification does
        let title: LocalizedStringResource = switch booking.kind {
        case .timer: "Amika: your timer is done"
        case .alarm: "Amika: your alarm"
        case .reminder: "Amika: \(booking.lockScreenText)"
        }
        // her-morning step 3: an alarm that wakes them has "I'm up" beside Stop, which also brings her morning line
        var cal = Calendar.current
        cal.timeZone = .current
        let fireAt = Date(timeIntervalSince1970: booking.fireAt)
        let wakes = booking.kind == .alarm && MorningTrigger.wakes(at: fireAt, calendar: cal)
        let up = AlarmButton(text: "I'm up", textColor: .white, systemImageName: "sun.max.fill")
        let alert = wakes ? AlarmPresentation.Alert(title: title, stopButton: stop, secondaryButton: up, secondaryButtonBehavior: .custom)
            : AlarmPresentation.Alert(title: title, stopButton: stop)
        let attributes = AlarmAttributes<HandsAlarmMetadata>(presentation: AlarmPresentation(alert: alert), tintColor: .pink)
        return AlarmManager.AlarmConfiguration<HandsAlarmMetadata>(
            schedule: .fixed(fireAt), attributes: attributes, secondaryIntent: wakes ? AlarmUpIntent(alarmId: booking.id) : nil)
    }

    func cancel(_ booking: HandsBooking) -> Bool {
        guard let id = UUID(uuidString: booking.id) else { return false }
        do {
            try AlarmManager.shared.cancel(id: id)
            return true
        } catch {
            // Round 30 (nit): Apple's page for cancel(id:) does not say what it throws for an alarm that is already gone
            // (rung, or removed in the Clock app); not checked on a phone. So a thrown cancel is "refused" only while
            // AlarmManager.alarms still lists it; gone from that list, it is cancelled. Unreadable list: refused.
            if let alarms = try? AlarmManager.shared.alarms, !alarms.contains(where: { $0.id == id }) { return true }
            AmikaLog.app.error("hands alarm cancel refused")
            return false
        }
    }
}
#endif
