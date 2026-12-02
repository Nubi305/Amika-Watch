// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import Foundation
import WatchKit
import AmikaCore

/// Haptics (spec 16.9, 19.2). The user can turn them off in Settings.
enum Haptics {
    @MainActor
    static func play(_ kind: HapticKind, enabled: Bool = true) {
        guard enabled else { return }
        let type: WKHapticType = switch kind {
        case .notification: .notification
        case .alert: .retry
        case .success: .success
        case .failure: .failure
        case .click: .click
        }
        WKInterfaceDevice.current().play(type)
    }
}

/// Keeps the app running through a Talk turn (spec 18.5, 22.4). Not verified on a real Watch: whether an
/// extended runtime session starts for this app's background mode is measured at M2 on device.
@MainActor
final class RuntimeKeeper: NSObject, WKExtendedRuntimeSessionDelegate {
    private var session: WKExtendedRuntimeSession?

    func begin() {
        guard session == nil else { return }
        let new = WKExtendedRuntimeSession()
        new.delegate = self
        new.start()
        session = new
    }

    func end() {
        session?.invalidate()
        session = nil
    }

    nonisolated func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    nonisolated func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    nonisolated func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession,
                                            didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: Error?) {
        Task { @MainActor in self.session = nil }
    }
}
