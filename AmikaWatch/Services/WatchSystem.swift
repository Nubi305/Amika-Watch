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

// No WKExtendedRuntimeSession for Talk: it needs a session type declared in WKBackgroundModes that this app does
// not have, so it would fail on a device. Recording started in the foreground keeps running in the background
// through the `audio` background mode (F-listening-01; Apple engineer, developer.apple.com/forums/thread/750432).
