// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import Foundation
import WatchKit
import AmikaCore

/// AmikaCore's DeviceConditions, filled from the watchOS public APIs that exist. Read fresh each time (no polling).
///
/// From a public API:
/// - Low Power Mode: ProcessInfo.isLowPowerModeEnabled.
/// - VoiceOver: WKAccessibilityIsVoiceOverRunning().
/// - Reduce Motion: not a DeviceConditions field; the views read SwiftUI's \.accessibilityReduceMotion (avatar, cursor).
/// - Battery level (for the 5% Talk gate, spec 23.5): WKInterfaceDevice.batteryLevel; the simulator reports -1, read as unknown.
///
/// No public API on watchOS, and the proxy used:
/// - Water Lock: an app can turn it on (WKInterfaceDevice.enableWaterLock()) but cannot read it. Proxy: none. While it is
///   on the system ignores touches, so the hold area and Talk button cannot fire; the TalkGate check still runs on every
///   start, so a source that knows (a future API, or the user's own Water Lock switch) blocks Talk with spec 23.5's message.
/// - Theater Mode: no API. Proxy: none (false). The Watch is silent and dark in Theater Mode anyway.
/// - Focus: INFocusStatusCenter needs the Communication Notifications capability, which a free Apple ID (D-005) has not
///   been checked to grant; not used. Proxy: none (false).
/// - On-wrist: no API (wrist detection is not exposed). Proxy: none (false); the iPhone side decides who speaks.
/// - Workout: false until the HealthKit piece is merged; it should set this from its HKWorkoutSession state.
enum DeviceState {
    @MainActor
    static func conditions() -> DeviceConditions {
        DeviceConditions(lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                         voiceOverRunning: WKAccessibilityIsVoiceOverRunning())
    }

    /// 0...1, or nil when unknown.
    @MainActor
    static var batteryLevel: Float? {
        let device = WKInterfaceDevice.current()
        device.isBatteryMonitoringEnabled = true
        let level = device.batteryLevel
        return level < 0 ? nil : level
    }
}
