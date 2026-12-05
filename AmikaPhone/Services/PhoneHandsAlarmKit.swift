// docs/briefs/phone-hands.md part 2: timers and alarms with AlarmKit (iOS 26), which rings through silent mode and
// Focus like the Clock app's, else PhoneHands falls back to a notification. A timer is booked as an alarm at its end
// time (no countdown on the Lock Screen: that needs a widget extension this app does not have).
// The permission is asked the first time he asks for one (in context); refused, she says so (HandsLine.alarmNotAllowed).
// Not compiled in the Linux container: AlarmKit exists only in Apple's SDK. Not measured: an alarm ringing on a phone.
import Foundation
import AmikaCore
#if canImport(AlarmKit)
import AlarmKit
import SwiftUI
#endif

/// What PhoneHands needs from an alarm service.
@MainActor
protocol PhoneAlarmBooking {
    func schedule(_ booking: HandsBooking) async -> Bool
    func cancel(_ booking: HandsBooking)
}

@MainActor
enum PhoneHandsAlarms {
    /// AlarmKit where this iOS has it; nil: notifications.
    static var available: (any PhoneAlarmBooking)? {
        #if canImport(AlarmKit)
        return AlarmKitBooking()
        #else
        return nil
        #endif
    }
}

#if canImport(AlarmKit)
/// Nothing of his rides in the alarm's metadata.
struct HandsAlarmMetadata: AlarmMetadata {}

@MainActor
struct AlarmKitBooking: PhoneAlarmBooking {
    func schedule(_ booking: HandsBooking) async -> Bool {
        let manager = AlarmManager.shared
        guard let id = UUID(uuidString: booking.id) else { return false }
        if manager.authorizationState == .notDetermined {
            _ = try? await manager.requestAuthorization()
        }
        guard manager.authorizationState == .authorized else { return false }
        let stop = AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill")
        let alert = AlarmPresentation.Alert(title: booking.kind == .timer ? "Amika: your timer is done" : "Amika: your alarm",
                                            stopButton: stop)
        let attributes = AlarmAttributes<HandsAlarmMetadata>(presentation: AlarmPresentation(alert: alert), tintColor: .pink)
        let configuration = AlarmManager.AlarmConfiguration<HandsAlarmMetadata>(
            schedule: .fixed(Date(timeIntervalSince1970: booking.fireAt)), attributes: attributes)
        do {
            _ = try await manager.schedule(id: id, configuration: configuration)
            return true
        } catch {
            return false
        }
    }

    func cancel(_ booking: HandsBooking) {
        guard let id = UUID(uuidString: booking.id) else { return }
        try? AlarmManager.shared.cancel(id: id)
    }
}
#endif
