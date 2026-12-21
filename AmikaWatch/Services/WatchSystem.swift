// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import Foundation
import WatchKit
import AmikaCore

/// Haptics (spec 16.9, 19.2). The user can turn them off in Settings.
/// ways-in take 6: every haptic goes through one gate (AmikaCore HapticGate), so a burst of results plays once; a
/// failure and an alert always play.
enum Haptics {
    @MainActor private static var gate = HapticGate()

    @MainActor
    static func play(_ kind: HapticKind, enabled: Bool = true) {
        guard enabled, gate.allow(kind, now: ProcessInfo.processInfo.systemUptime) else { return }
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

// Wrist down during a Talk turn (watch-real, decided 2026-12-06 from Apple's pages, read at the source):
// - "Each app can only support one type of extended runtime session" and "Select a session type based on the app's
//   intended use - not based on the features that the session provides" (developer.apple.com/documentation/watchkit/
//   using-extended-runtime-sessions). The types are self care, mindfulness, physical therapy and smart alarm. This
//   app's one type is mindfulness, for Breathing (VoiceRouteTests pins one type); a conversation is none of them.
// - Background sessions "can only monitor workouts, track the user's location, or play audio files" (same page).
//   Recording started in the foreground keeps running in the background through the `audio` background mode
//   (F-listening-01; Apple engineer, developer.apple.com/forums/thread/750432). Between the end of recording and her
//   first voice nothing records or plays, so nothing may hold the app there: with the wrist down it is suspended.
// So Talk holds no runtime session. Her reply survives the pause instead (AmikaCore ReplyParts.swift): its parts are
// numbered, the iPhone keeps them until the Watch confirms the last one, the whole text goes by transferUserInfo when
// the Watch is away, and the Watch asks for what it missed when it runs again. On a real Watch: not measured.
