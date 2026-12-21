import Foundation
import Testing
@testable import AmikaCore

/// ways-in take 6: the Watch's link status from a fake WCSession and a clock passed in (R-024); no waits (R-97200).
@Suite("ways-in take 6: honest link status and one haptic per burst")
struct WatchLinkHonestyTests {
    /// A fake WCSession: what the Watch's session would say.
    struct FakeSession: WatchLinkSession {
        var activated = true
        var activationFailed = false
        var reachable = true
    }

    static let t0: TimeInterval = 1_800_000_000
    static let down = FakeSession(reachable: false)
    static let up = FakeSession()

    @Test func aShortDropIsNeverCalledNotReachable() {
        var grace = LinkGrace(grace: 5)
        #expect(grace.observe(Self.down, now: Self.t0) == .waiting)
        #expect(grace.observe(Self.down, now: Self.t0 + 3) == .waiting)
        #expect(grace.observe(Self.up, now: Self.t0 + 3) == .reachable)
        #expect(grace.recheckAt == nil)
        // The grace starts again at the next drop, not from the first one.
        #expect(grace.observe(Self.down, now: Self.t0 + 4) == .waiting)
        #expect(grace.observe(Self.down, now: Self.t0 + 8.9) == .waiting)
    }

    @Test func aLongDropIsNotReachableExactlyFromTheGrace() {
        var grace = LinkGrace(grace: 5)
        #expect(grace.observe(Self.down, now: Self.t0) == .waiting)
        #expect(grace.recheckAt == Self.t0 + 5)
        #expect(grace.observe(Self.down, now: Self.t0 + 4.999) == .waiting)
        #expect(grace.observe(Self.down, now: Self.t0 + 5) == .notReachable)
        #expect(grace.observe(Self.down, now: Self.t0 + 9) == .notReachable)
        #expect(grace.observe(Self.up, now: Self.t0 + 9.5) == .reachable)
    }

    @Test func aFailedActivationIsSaidAtOnce() {
        var grace = LinkGrace(grace: 5)
        #expect(grace.observe(FakeSession(activated: false, activationFailed: true, reachable: false), now: Self.t0) == .notReachable)
    }

    @Test func aSessionStillActivatingIsWaitingThenNotReachable() {
        var grace = LinkGrace(grace: 5)
        let activating = FakeSession(activated: false, reachable: false)
        #expect(grace.observe(activating, now: Self.t0) == .waiting)
        #expect(grace.observe(activating, now: Self.t0 + 6) == .notReachable)
        // reachable is read only while activated: a stale true while not activated is not reachable.
        #expect(grace.observe(FakeSession(activated: false, reachable: true), now: Self.t0 + 7) == .notReachable)
    }

    @Test func eachStatusHasItsOwnLineAndSymbol() {
        #expect(Set(IPhoneLink.allCases.map(\.line)).count == 3)
        #expect(Set(IPhoneLink.allCases.map(\.symbol)).count == 3)
        #expect(IPhoneLink.notReachable.line == "iPhone not reachable")
    }

    @Test func aBurstOfResultsPlaysOneHaptic() {
        var gate = HapticGate(minGap: 0.6)
        let plays = [0.0, 0.1, 0.25, 0.59, 0.6, 0.7, 1.3].map { gate.allow(.success, now: $0) }
        #expect(plays == [true, false, false, false, true, false, true])
    }

    @Test func aFailureAndAnAlertAlwaysPlay() {
        var gate = HapticGate(minGap: 0.6)
        let first = gate.allow(.click, now: 0)
        let failure = gate.allow(.failure, now: 0.01)
        let alert = gate.allow(.alert, now: 0.02)
        let success = gate.allow(.success, now: 0.03)  // the failure and alert just played: this one is dropped
        #expect(first && failure && alert && !success)
    }

    @Test func aClockThatWentBackDoesNotSilenceHaptics() {
        var gate = HapticGate(minGap: 0.6)
        let first = gate.allow(.notification, now: 100)
        let earlier = gate.allow(.notification, now: 50)
        #expect(first && earlier)
    }

    /// The Watch wires both: the session's reading feeds the grace, and every haptic goes through the gate.
    @Test func theWatchUsesBoth() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func source(_ path: String) throws -> String {
            try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8)
        }
        let haptics = try source("AmikaWatch/Services/WatchSystem.swift")
        #expect(haptics.contains("gate.allow(kind, now:"))
        let resilience = try source("AmikaWatch/Services/WatchResilience.swift")
        #expect(resilience.contains("grace.observe(WatchConnectivityManager.shared.reading, now:"))
        // No guess on a flip: the view model no longer sets "iPhone not connected" the moment reachability drops.
        let model = try source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(!model.contains(#"banner = reachable ? nil : "iPhone not connected""#))
    }
}
