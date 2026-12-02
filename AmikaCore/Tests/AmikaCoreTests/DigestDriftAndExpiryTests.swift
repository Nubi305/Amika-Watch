import Foundation
import Testing
@testable import AmikaCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@Suite("Digest diff: new NEEDS REPLY (spec 19.2)")
struct DigestDiffTests {
    let cal = newYork()
    let afternoon = at(2026, 12, 1, 15)

    @Test func newThreadsAndThreadsThatNeedAReplyAgain() {
        let previous = [m3Item("1", "Sarah", .needsReply), m3Item("2", "Mike", .needsReply), m3Item("3", "Ana", .waiting)]
        let current = [m3Item("1", "Sarah", .needsReply), m3Item("3", "Ana", .needsReply), m3Item("4", "Lee", .needsReply),
                       m3Item("5", "Kim", .waiting)]
        #expect(DigestDiff.newNeedsReply(previous: previous, current: current).map(\.id) == ["3", "4"])
        #expect(DigestDiff.newNeedsReply(previous: current, current: current).isEmpty)
        #expect(DigestDiff.newNeedsReply(previous: nil, current: current).isEmpty, "no baseline, no buzz")
    }

    @Test func alertHapticRespectsSettingsAndQuietTimes() {
        let new = [m3Item("4", "Lee", .needsReply)]
        func haptic(_ settings: AmikaSettings = AmikaSettings(), at date: Date? = nil,
                    conditions: DeviceConditions = DeviceConditions(), items: [DigestItem]? = nil) -> HapticKind? {
            DigestDiff.alertHaptic(newItems: items ?? new, at: date ?? afternoon, calendar: cal, settings: settings, conditions: conditions)
        }
        #expect(haptic() == .alert && HapticEvent.newNeedsReply.kind == .alert)
        #expect(haptic(items: []) == nil)
        var off = AmikaSettings()
        off.haptics = false
        #expect(haptic(off) == nil)
        #expect(haptic(at: at(2026, 12, 2, 1)) == nil, "quiet hours")
        #expect(haptic(conditions: DeviceConditions(focusActive: true)) == nil && haptic(conditions: DeviceConditions(theaterMode: true)) == nil)
        #expect(haptic(conditions: DeviceConditions(workoutActive: true)) == .alert, "a workout still gets the tap")
    }

    /// Feeds digests (list of (id, urgency)) at hour offsets; returns the new ids of each.
    func feed(_ tracker: inout NeedsReplyTracker, _ digests: [(TimeInterval, [(String, Urgency)])]) -> [[String]] {
        digests.map { offset, items in
            tracker.update(with: items.map { m3Item($0.0, "x", $0.1) }, now: afternoon.addingTimeInterval(offset * 3600)).map(\.id)
        }
    }

    @Test func trackerBuzzesOnlyForReallyNewThreads() {
        var tracker = NeedsReplyTracker()
        let new = feed(&tracker, [
            (0, [("a", .needsReply), ("b", .needsReply)]),  // baseline
            (1, [("a", .needsReply), ("c", .needsReply), ("c", .needsReply)]),  // c new (once); b dropped off the 10
            (2, [("a", .needsReply), ("b", .needsReply), ("c", .waiting)]),  // b back: not new
            (3, [("a", .needsReply), ("c", .needsReply)]),  // c wrote again: new
            (30, [("a", .needsReply)]),  // a day later: forgotten, new again
        ])
        #expect(new == [[], ["c"], [], ["c"], ["a"]])
        #expect(tracker.hasBaseline && tracker.lastSeen.keys.sorted() == ["a"])
        tracker.reset()
        #expect(feed(&tracker, [(31, [("z", .needsReply)])]) == [[]], "after Delete All the next digest is a baseline")
    }

    @Test func trackerKeepsIdsOnly() throws {
        var tracker = NeedsReplyTracker()
        _ = tracker.update(with: [m3Item("t1", "Sarah Lee", .needsReply, subject: "dinner", snippet: "still on?")], now: afternoon)
        let stored = String(decoding: try JSONEncoder().encode(tracker), as: UTF8.self)
        #expect(stored.contains("t1") && !stored.contains("Sarah") && !stored.contains("dinner") && !stored.contains("still on"))
    }
}

@Suite("Digest banner: never stale as fresh (spec 4.4, 16.3, 16.10)")
struct DigestBannerTests {
    let now = at(2026, 12, 1, 15)
    var hourOld: Date { now.addingTimeInterval(-3600) }

    @Test func freshAndFineShowsNothing() {
        #expect(DigestBanner.make(updatedAt: now.addingTimeInterval(-14 * 60), now: now, link: .ok) == nil)
    }

    @Test func oldButReachableSaysHowOld() {
        #expect(DigestBanner.make(updatedAt: hourOld, now: now, link: .ok)
                == DigestBanner(title: nil, detail: "Updated 1h ago - Tap to refresh", tapToRetry: true))
    }

    @Test func bridgeDownShowsTheErrorTheAgeAndRetry() {
        #expect(DigestBanner.make(updatedAt: hourOld, now: now, link: .failed(.bridgeDown))
                == DigestBanner(title: "Bridge offline", detail: "Updated 1h ago - Tap to retry", tapToRetry: true))
        #expect(DigestBanner.make(updatedAt: now.addingTimeInterval(-5 * 60), now: now, link: .failed(.bridgeDown))?.detail
                == "Updated 5m ago - Tap to retry", "a failed link always shows the age, even when it is recent")
        #expect(DigestBanner.make(updatedAt: now.addingTimeInterval(-20), now: now, link: .failed(.iPhoneWiFiOff))?.detail
                == "Updated just now - Tap to retry")
        #expect(DigestBanner.make(updatedAt: nil, now: now, link: .failed(.bridgeDown))?.detail == "No digest yet - Tap to retry")
    }

    @Test func airplaneModeHasNoRetryLoop() {
        #expect(DigestBanner.make(updatedAt: hourOld, now: now, link: .airplane)
                == DigestBanner(title: "Airplane Mode - Amika offline", detail: "Updated 1h ago", tapToRetry: false))
    }

    @Test func aCauseOnlyTheUserCanFixOffersNoRetry() {
        let banner = DigestBanner.make(updatedAt: hourOld, now: now, link: .failed(.wcSessionNotActivated))
        #expect(banner == DigestBanner(title: "Watch not paired - Check iPhone", detail: "Updated 1h ago", tapToRetry: false))
    }

    @Test(arguments: [15.0, 16, 59, 60, 61, 90, 180, 1440, 4000])
    func anOldDigestAlwaysSaysSo(minutes: Double) {
        let links: [DigestLink] = [.ok, .airplane] + AmikaFailure.allCases.map { .failed($0) }
        for link in links {
            let banner = DigestBanner.make(updatedAt: now.addingTimeInterval(-minutes * 60), now: now, link: link)
            #expect(banner?.detail.hasPrefix("Updated ") == true && banner?.detail.contains("ago") == true, "\(link)")
        }
    }
}

/// Answers every request with one canned response (prefixed: other test files share this module).
final class M3Transport: HTTPTransport, @unchecked Sendable {
    let response: HTTPResponse
    init(_ response: HTTPResponse) { self.response = response }
    func send(_ request: HTTPRequest) async throws -> HTTPResponse { response }
}

/// A clock that moves 10 seconds each time it is read.
final class M3SteppingClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date
    init(_ start: Date) { current = start }
    func read() -> Date {
        lock.lock()
        defer { lock.unlock() }
        let value = current
        current = current.addingTimeInterval(10)
        return value
    }
}

@Suite("Mac clock drift (spec 18.7)")
struct ClockDriftTests {
    let local = at(2026, 12, 1, 15, 12)

    @Test func twelveMinutesBehindWarnsInTheSpecsWords() throws {
        let health = try JSONDecoder().decode(HealthResponse.self, from: try fixture("health.json"))
        let drift = try #require(ClockDrift.measure(serverTime: health.serverTime, sentAt: local, receivedAt: local))
        #expect(drift.offset == -12 * 60 && !drift.isAhead && drift.isOff)
        #expect(drift.warning == "Mac clock is off by 12 min - Fix Mac clock for correct hourly")
    }

    @Test func onlyAboveFiveMinutes() {
        func warning(_ seconds: TimeInterval) -> String? {
            let server = ISO8601.string(local.addingTimeInterval(seconds), timeZone: TimeZone(identifier: "UTC")!)
            return ClockDrift.measure(serverTime: server, sentAt: local, receivedAt: local)?.warning
        }
        #expect(warning(299) == nil && warning(300) == nil && warning(-300) == nil)
        #expect(warning(301) == "Mac clock is off by 5 min - Fix Mac clock for correct hourly")
        #expect(warning(-330) == "Mac clock is off by 6 min - Fix Mac clock for correct hourly")
        #expect(warning(90 * 60) == "Mac clock is off by 1 h 30 min - Fix Mac clock for correct hourly")
        #expect(warning(2 * 3600) == "Mac clock is off by 2 h - Fix Mac clock for correct hourly")
        #expect(warning(-3 * 86_400) == "Mac clock is off by 3 days - Fix Mac clock for correct hourly")
    }

    @Test func comparesWithTheMiddleOfTheRoundTrip() throws {
        let drift = try #require(ClockDrift.measure(serverTime: "2026-12-01T15:12:05-05:00", sentAt: local,
                                                    receivedAt: local.addingTimeInterval(10)))
        #expect(drift.offset == 0 && drift.warning == nil)
    }

    @Test func anotherTimeZoneIsNotDrift() throws {
        let drift = try #require(ClockDrift.measure(serverTime: "2026-12-01T20:12:00Z", sentAt: local, receivedAt: local))
        #expect(drift.offset == 0)
        #expect(ClockDrift.measure(serverTime: "2026-12-01T15:12:00.250-05:00", sentAt: local, receivedAt: local)?.offset == 0.25)
    }

    @Test func aTimeWithoutAnOffsetIsNotGuessed() {
        #expect(ClockDrift.measure(serverTime: "2026-12-01T15:00:00", sentAt: local, receivedAt: local) == nil)
        #expect(ClockDrift.measure(serverTime: "yesterday", sentAt: local, receivedAt: local) == nil)
    }

    @Test func readsTheHeaderInAnyCase() {
        let response = HTTPResponse(status: 200, headers: ["x-server-time": "2026-12-01T15:00:00-05:00"])
        #expect(ClockDrift.measure(response: response, sentAt: local, receivedAt: local)?.warning != nil)
        #expect(ClockDrift.measure(response: HTTPResponse(status: 200), sentAt: local, receivedAt: local) == nil)
    }

    @Test func theObserverMeasuresEveryBridgeResponse() async throws {
        let body = try fixture("health.json")
        let fake = M3Transport(HTTPResponse(status: 200, headers: ["X-Server-Time": "2026-12-01T15:00:00-05:00"], body: body))
        let clock = M3SteppingClock(local)  // sent 15:12:00, received 15:12:10
        let observer = ClockDriftObserver(wrapping: fake, now: { clock.read() })
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "k", transport: observer)
        #expect(observer.latest == nil)
        _ = try await client.health()
        let drift = try #require(observer.latest)
        #expect(drift.offset == -12 * 60 - 5 && drift.measuredAt == local.addingTimeInterval(10))
        #expect(drift.warning == "Mac clock is off by 12 min - Fix Mac clock for correct hourly")
    }

    @Test func theClientCanCheckOnDemand() async throws {
        let fake = M3Transport(HTTPResponse(status: 200, body: try fixture("health.json")))
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "k", transport: fake)
        let clock = M3SteppingClock(local)
        let drift = try #require(try await client.clockDrift(now: { clock.read() }))
        #expect(drift.offset == -12 * 60 - 5)
    }
}

@Suite("Sideload expiry (spec 16.14)")
struct SideloadExpiryTests {
    let now = at(2026, 12, 1, 15)

    /// A profile as Xcode writes it: binary signature bytes around an XML property list.
    func profileData(created: Date, expires: Date) throws -> Data {
        let plist: [String: Any] = ["Name": "iOS Team Provisioning Profile: *", "TeamName": "Example Team",
                                    "CreationDate": created, "ExpirationDate": expires, "ProvisionedDevices": ["00008110-0001"]]
        let xml = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        return Data([0x30, 0x82, 0x1F, 0x00, 0x06, 0x09]) + xml + Data([0xA0, 0x82, 0x03, 0x00, 0x30])
    }

    @Test func readsTheDatesFromAnEmbeddedProfile() throws {
        let free = try #require(ProvisioningProfile.parse(try profileData(created: now, expires: now.addingTimeInterval(7 * 86_400))))
        #expect(free.expirationDate == now.addingTimeInterval(7 * 86_400) && free.creationDate == now)
        #expect(free.isFreeAccount && free.teamName == "Example Team")
        let paid = try #require(ProvisioningProfile.parse(try profileData(created: now, expires: now.addingTimeInterval(365 * 86_400))))
        #expect(!paid.isFreeAccount)
        #expect(ProvisioningProfile.parse(Data("not a profile".utf8)) == nil)
        #expect(ProvisioningProfile.parse(Data("<?xml version=\"1.0\"?><plist><dict></dict></plist>".utf8)) == nil)
    }

    @Test func warnsInTheLastDayOnly() {
        func status(_ secondsLeft: TimeInterval) -> SideloadExpiry.Status {
            SideloadExpiry.status(expiresAt: now.addingTimeInterval(secondsLeft), now: now)
        }
        #expect(status(48 * 3600) == .ok(expiresAt: now.addingTimeInterval(48 * 3600)))
        #expect(status(86_401) == .ok(expiresAt: now.addingTimeInterval(86_401)))
        #expect(status(86_400) == .expiringSoon(warning: "Amika expires in 24 h - Re-sideload from Xcode"))
        #expect(status(84_600) == .expiringSoon(warning: "Amika expires in 23 h - Re-sideload from Xcode"))
        #expect(status(1800) == .expiringSoon(warning: "Amika expires in 30 min - Re-sideload from Xcode"))
        #expect(status(10) == .expiringSoon(warning: "Amika expires in 1 min - Re-sideload from Xcode"))
        #expect(status(0) == .expired && status(-1) == .expired)
        #expect(SideloadExpiry.status(expiresAt: nil, now: now) == .unknown)
        #expect(SideloadExpiry.warning(expiresAt: now.addingTimeInterval(3600), now: now) == "Amika expires in 1 h - Re-sideload from Xcode")
        #expect(SideloadExpiry.warning(expiresAt: now.addingTimeInterval(3 * 86_400), now: now) == nil)
    }

    @Test func aFreshSevenDayInstallWarnsOnDaySix() throws {
        let profile = try #require(ProvisioningProfile.parse(try profileData(created: now, expires: now.addingTimeInterval(7 * 86_400))))
        let day = { (d: Double) in SideloadExpiry.warning(expiresAt: profile.expirationDate, now: now.addingTimeInterval(d * 86_400)) }
        #expect(day(5.9) == nil && day(6) != nil && day(6.9) != nil && day(7) == nil)
    }
}
