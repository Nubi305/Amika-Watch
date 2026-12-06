import Foundation
import Testing
@testable import AmikaCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private let token = "AAAAAAAAAAAAAAAAAAAAAA"

/// Answers by host, so each URL of a pairing code can be up, down or something else.
final class RoutingTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private let routes: [String: HTTPResponse]
    private(set) var sent: [HTTPRequest] = []

    init(_ routes: [String: HTTPResponse]) { self.routes = routes }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        try lock.withLock {
            sent.append(request)
            guard let response = routes[request.url.host ?? ""] else { throw URLError(.cannotConnectToHost) }
            return response
        }
    }
}

@Suite("PairingLink")
struct PairingLinkTests {
    @Test func parsesTheBridgesOwnPayload() throws {
        let fixture = try jsonObject(try fixture("pair_payload.json"))
        let link = try PairingLink.parse(try #require(fixture["payload"] as? String))
        #expect(link.version == 1 && link.bridgeName == "Desk PC" && link.token == token)
        #expect(link.urls.map(\.absoluteString) == (fixture["urls"] as? [String]))
        #expect(link.skipped.isEmpty)
    }

    @Test func keepsTheBridgesOrder() throws {
        let link = try PairingLink.parse("amika://pair?v=1&n=PC&u=http://pc.local:8000,http://192.168.1.20:8000&t=\(token)")
        #expect(link.urls.map(\.absoluteString) == ["http://pc.local:8000", "http://192.168.1.20:8000"])
    }

    @Test func decodesNamesWithCommasAndAmpersands() throws {
        let link = try PairingLink.parse("amika://pair?v=1&n=Rod%27s%20PC%2C%20A%26B&u=http://10.0.0.2:8000&t=\(token)")
        #expect(link.bridgeName == "Rod's PC, A&B" && link.urls.count == 1)
    }

    @Test func dropsURLsThePolicyRefusesButKeepsTheRest() throws {
        let link = try PairingLink.parse("amika://pair?v=1&n=PC&u=http://8.8.8.8:8000,ftp://x,http://192.168.1.20:8000&t=\(token)")
        #expect(link.urls.map(\.absoluteString) == ["http://192.168.1.20:8000"])
        #expect(link.skipped == ["http://8.8.8.8:8000", "ftp://x"])
    }

    @Test func dropsURLsWithCredentialsOrQueries() throws {
        let link = try PairingLink.parse("amika://pair?v=1&u=http://a:b@10.0.0.2:8000,https://pc.ts.net/x%3Fy%3D1,https://pc.ts.net&t=\(token)")
        #expect(link.urls.map(\.absoluteString) == ["https://pc.ts.net"] && link.skipped.count == 2)
        #expect(link.bridgeName == "Amika Bridge")
    }

    @Test(arguments: [
        ("https://example.com/pair?t=x", PairingLink.ParseError.notAmikaCode),
        ("amika://talk?v=1&u=http://10.0.0.2:8000&t=\(token)", .notAmikaCode),
        ("amika://pair?u=http://10.0.0.2:8000&t=\(token)", .notAmikaCode),
        ("amika://pair?v=2&u=http://10.0.0.2:8000&t=\(token)", .tooNew(2)),
        ("amika://pair?v=1&u=http://10.0.0.2:8000", .missingToken),
        ("amika://pair?v=1&u=http://10.0.0.2:8000&t=short", .missingToken),
        ("amika://pair?v=1&u=http://10.0.0.2:8000&t=AAAAAAAAAAAAAAAA%20AAAAA", .missingToken),
        ("amika://pair?v=1&u=&t=\(token)", .noUsableURL),
        ("amika://pair?v=1&u=http://1.2.3.4:8000&t=\(token)", .noUsableURL),
    ])
    func refusesBadCodes(text: String, expected: PairingLink.ParseError) {
        #expect(throws: expected) { try PairingLink.parse(text) }
        #expect(!expected.userMessage.isEmpty)
    }

    @Test func refusesHugeCodes() {
        let huge = "amika://pair?v=1&u=http://10.0.0.2:8000&t=\(token)&x=" + String(repeating: "a", count: 3000)
        #expect(throws: PairingLink.ParseError.notAmikaCode) { try PairingLink.parse(huge) }
    }
}

@Suite("Pairer")
struct PairerTests {
    let link = try! PairingLink.parse("amika://pair?v=1&n=PC&u=http://192.168.1.20:8000,http://pc.local:8000,https://pc.ts.net&t=\(token)")

    func ok() throws -> HTTPResponse { HTTPResponse(status: 200, body: try fixture("pair_verify_response.json")) }

    @Test func requestMatchesTheBridgeContract() throws {
        let data = try fixture("pair_verify_request.json")
        let decoded = try JSONDecoder().decode(PairVerifyRequest.self, from: data)
        #expect(decoded == PairVerifyRequest(token: token, deviceName: "iPhone"))
        #expect(try jsonObject(try JSONEncoder().encode(decoded)) == (try jsonObject(data)))
    }

    @Test func firstURLThatAnswersWins() async throws {
        let transport = RoutingTransport(["192.168.1.20": try ok()])
        let result = try await Pairer(transport: transport).pair(link, deviceName: "iPhone")
        #expect(result.bridgeURL.absoluteString == "http://192.168.1.20:8000" && result.bridgeName == "Desk PC")
        #expect(result.apiKey == "test-key-for-fixture-xxxxxxxxxxxxxxxxxxxx" && result.warning == BridgeURLPolicy.lanWarning)
        let request = try #require(transport.sent.first)
        #expect(transport.sent.count == 1 && request.method == "POST" && request.url.absoluteString == "http://192.168.1.20:8000/pair/verify")
        #expect(request.headers["X-API-Key"] == nil && request.headers["Content-Type"] == "application/json")
        let body = try jsonObject(try #require(request.body))
        #expect(body["token"] as? String == token && body["device_name"] as? String == "iPhone")
    }

    @Test func triesEachURLInOrderUntilOneAnswers() async throws {
        let transport = RoutingTransport(["pc.ts.net": try ok()])
        let result = try await Pairer(transport: transport).pair(link, deviceName: "iPhone")
        #expect(transport.sent.map { $0.url.host ?? "" } == ["192.168.1.20", "pc.local", "pc.ts.net"])
        #expect(result.bridgeURL.absoluteString == "https://pc.ts.net" && result.warning == nil)
    }

    @Test func skipsAnAddressWhereSomethingElseAnswers() async throws {
        let transport = RoutingTransport(["192.168.1.20": HTTPResponse(status: 404), "pc.local": try ok()])
        let result = try await Pairer(transport: transport).pair(link, deviceName: "iPhone")
        #expect(result.bridgeURL.host == "pc.local")
    }

    @Test func aRefusedCodeStopsTheSearch() async throws {
        let transport = RoutingTransport(["192.168.1.20": HTTPResponse(status: 401, body: try fixture("pair_invalid_token.json")),
                                          "pc.local": try ok()])
        await #expect(throws: PairingError.codeExpired) { try await Pairer(transport: transport).pair(link, deviceName: "iPhone") }
        #expect(transport.sent.count == 1)
    }

    @Test func lockoutIsReported() async throws {
        let transport = RoutingTransport(["192.168.1.20": HTTPResponse(status: 429)])
        await #expect(throws: PairingError.rateLimited) { try await Pairer(transport: transport).pair(link, deviceName: "iPhone") }
    }

    @Test func nothingAnswersListsEveryURLTried() async throws {
        let transport = RoutingTransport([:])
        await #expect(throws: PairingError.unreachable(["http://192.168.1.20:8000", "http://pc.local:8000", "https://pc.ts.net"])) {
            try await Pairer(transport: transport).pair(link, deviceName: "iPhone")
        }
    }

    @Test func aResponseWithoutAKeyIsRefused() async throws {
        let transport = RoutingTransport(["192.168.1.20": HTTPResponse(status: 200, body: Data(#"{"api_key":"","bridge_name":"x","urls":[]}"#.utf8))])
        await #expect(throws: PairingError.invalidResponse) { try await Pairer(transport: transport).pair(link, deviceName: "iPhone") }
    }

    @Test func longDeviceNamesAreCut() {
        #expect(PairVerifyRequest(token: token, deviceName: String(repeating: "x", count: 100)).deviceName.count == 64)
    }
}

@Suite("PairingStep")
struct PairingStepTests {
    let code = "amika://pair?v=1&n=PC&u=http://192.168.1.20:8000&t=\(token)"
    let result = PairingResult(bridgeURL: URL(string: "http://192.168.1.20:8000")!, apiKey: "k", bridgeName: "PC", warning: nil)

    @Test func happyPathAsksBeforeSending() throws {
        let link = try PairingLink.parse(code)
        var step = PairingStep.scanning.next(.scanned(code))
        #expect(step == .confirm(link))
        step = step.next(.confirmed)
        #expect(step == .connecting(link))
        #expect(step.next(.finished(result)) == .paired(result))
    }

    @Test func aBadScanCanBeRescanned() {
        let step = PairingStep.scanning.next(.scanned("hello"))
        #expect(step == .failed(PairingLink.ParseError.notAmikaCode.userMessage, canRescan: true))
        #expect(step.next(.cancelled) == .scanning)
    }

    @Test func cancelOnConfirmGoesBackToScanning() throws {
        #expect(PairingStep.scanning.next(.scanned(code)).next(.cancelled) == .scanning)
    }

    @Test func failuresSayWhy() throws {
        let connecting = PairingStep.connecting(try PairingLink.parse(code))
        #expect(connecting.next(.failed(.codeExpired)) == .failed(PairingError.codeExpired.userMessage, canRescan: true))
        #expect(connecting.next(.failed(.rateLimited)) == .failed(PairingError.rateLimited.userMessage, canRescan: false))
        #expect(PairingStep.scanning.next(.cameraDenied) != .scanning)
    }

    @Test func eventsThatDoNotFitAreIgnored() {
        #expect(PairingStep.scanning.next(.confirmed) == .scanning)
        #expect(PairingStep.paired(result).next(.scanned(code)) == .paired(result))
    }
}

@Suite("AppLockPolicy")
struct AppLockTests {
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    @Test func coldStartIsLockedOnlyWhenEnabled() {
        #expect(AppLockPolicy(enabled: true).locked)
        #expect(!AppLockPolicy(enabled: false).locked)
    }

    @Test func shortTripsAwayDoNotLock() {
        var lock = AppLockPolicy(enabled: true)
        lock.unlocked()
        lock.didEnterBackground(at: t0)
        lock.didBecomeActive(at: t0.addingTimeInterval(10))
        #expect(!lock.locked)
        lock.didEnterBackground(at: t0)
        lock.didBecomeActive(at: t0.addingTimeInterval(30))
        #expect(lock.locked)
    }

    @Test func clockGoingBackwardsLocks() {
        var lock = AppLockPolicy(enabled: true)
        lock.unlocked()
        lock.didEnterBackground(at: t0)
        lock.didBecomeActive(at: t0.addingTimeInterval(-60))
        #expect(lock.locked)
    }

    @Test func becomingActiveWithoutLeavingDoesNotLock() {
        var lock = AppLockPolicy(enabled: true)
        lock.unlocked()
        lock.didBecomeActive(at: t0.addingTimeInterval(1000))
        #expect(!lock.locked)
    }

    @Test func turningItOffUnlocksAndOnDoesNotLockYou() {
        var lock = AppLockPolicy(enabled: true)
        lock.setEnabled(false)
        #expect(!lock.locked)
        lock.setEnabled(true)
        #expect(!lock.locked)
        lock.didEnterBackground(at: t0)
        lock.didBecomeActive(at: t0.addingTimeInterval(31))
        #expect(lock.locked)
    }

    @Test func disabledNeverLocks() {
        var lock = AppLockPolicy(enabled: false)
        lock.didEnterBackground(at: t0)
        lock.didBecomeActive(at: t0.addingTimeInterval(3600))
        #expect(!lock.locked)
    }

    // Review finding 2: cancelling the Face ID sheet goes inactive -> active without the background; that must not
    // ask again on its own (a prompt loop). Only a cold start or a background return that locked asks without a tap.
    @Test func autoPromptOncePerLockNotAfterACancel() {
        var lock = AppLockPolicy(enabled: true)
        var asked = lock.takeAutoPrompt()
        #expect(asked)                           // cold start
        lock.didBecomeActive(at: t0)             // the cancelled sheet returns the app to active
        asked = lock.takeAutoPrompt()
        #expect(lock.locked && !asked)
        lock.unlocked()                          // Unlock button, then a long trip away
        lock.didEnterBackground(at: t0)
        lock.didBecomeActive(at: t0.addingTimeInterval(60))
        asked = lock.takeAutoPrompt()
        #expect(asked)
        asked = lock.takeAutoPrompt()
        #expect(!asked)
        #expect(!AppLockPolicy(enabled: false).autoPromptPending)
    }
}

@Suite("Bonjour discovery")
struct BonjourTests {
    @Test func decodesTheBridgesTXTRecord() throws {
        let fixture = try jsonObject(try fixture("bonjour_txt.json"))
        let txt = try #require(fixture["txt"] as? [String: String])
        let bridge = try #require(BonjourBridge(serviceName: "Amika Bridge", txt: txt))
        #expect(bridge.name == "Amika Bridge" && bridge.urls.map(\.absoluteString) == (fixture["urls"] as? [String]))
        #expect(bridge.id == "Amika Bridge" && BonjourBridge.serviceType == "_amika._tcp")
    }

    @Test func refusesNewerOrUnusableRecords() {
        #expect(BonjourBridge(serviceName: "x", txt: ["v": "2", "u": "http://10.0.0.2:8000"]) == nil)
        #expect(BonjourBridge(serviceName: "x", txt: ["api": "2", "u": "http://10.0.0.2:8000"]) == nil)
        #expect(BonjourBridge(serviceName: "x", txt: ["api": "1", "version": "1.0.0"]) == nil)
        #expect(BonjourBridge(serviceName: "x", txt: ["u": "http://10.0.0.2:8000"]) == nil)
        #expect(BonjourBridge(serviceName: "x", txt: ["v": "1", "u": "http://8.8.8.8:8000"]) == nil)
        #expect(BonjourBridge(serviceName: "x", txt: ["v": "1"]) == nil)
    }

    @Test func missingNameFallsBackToTheServiceName() throws {
        let bridge = try #require(BonjourBridge(serviceName: "amika-pc", txt: ["v": "1", "u": "http://10.0.0.2:8000"]))
        #expect(bridge.name == "amika-pc")
    }

    @Test func statesInOrder() throws {
        let b = try #require(BonjourBridge(serviceName: "b", txt: ["v": "1", "n": "Bravo", "u": "http://10.0.0.2:8000"]))
        let a = try #require(BonjourBridge(serviceName: "a", txt: ["v": "1", "n": "alpha", "u": "http://10.0.0.3:8000"]))
        #expect(BridgeDiscovery.state(found: [], elapsed: 1, failed: false, denied: false) == .searching)
        #expect(BridgeDiscovery.state(found: [], elapsed: 6, failed: false, denied: false) == .nothingFound)
        #expect(BridgeDiscovery.state(found: [], elapsed: 0, failed: true, denied: false) == .nothingFound)
        #expect(BridgeDiscovery.state(found: [], elapsed: 0, failed: true, denied: true) == .denied)
        #expect(BridgeDiscovery.state(found: [b, a], elapsed: 9, failed: true, denied: true) == .found([a, b]))
        #expect(BridgeDiscovery.blockedHelp.contains("QR") && BridgeDiscovery.blockedHelp.contains("by hand"))
        // One short text each, so none is taller than the screen at the largest size (probe run 47550242118).
        #expect(BridgeDiscovery.blockedHelpParagraphs.allSatisfy { $0.count <= BridgeDiscovery.maxParagraph })
        #expect(BridgeDiscovery.blockedHelp.contains("Local Network") && BridgeDiscovery.blockedHelp.contains("same Wi-Fi"))
    }

    // Review finding 1: a spoofed advertiser with a familiar name must not receive the saved key.
    @Test func pickingADifferentHostDropsTheKey() {
        let picked = URL(string: "http://192.168.1.20:8000")!
        #expect(BonjourBridge.keepsKey(saved: "http://192.168.1.20:8000", picked: picked))
        #expect(BonjourBridge.keepsKey(saved: " HTTP://192.168.1.20:8000/ ", picked: picked))
        #expect(!BonjourBridge.keepsKey(saved: "http://192.168.1.66:8000", picked: picked))
        #expect(!BonjourBridge.keepsKey(saved: "http://192.168.1.20:9000", picked: picked))
        #expect(!BonjourBridge.keepsKey(saved: "https://192.168.1.20:8000", picked: picked))
        #expect(!BonjourBridge.keepsKey(saved: "", picked: picked))
        #expect(BonjourBridge.keepsKey(saved: "https://pc.tail.ts.net", picked: URL(string: "https://pc.tail.ts.net:443")!))
    }
}
