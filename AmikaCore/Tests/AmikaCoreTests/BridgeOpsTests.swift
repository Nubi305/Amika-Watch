import Foundation
import Testing
@testable import AmikaCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// The Bridge's M6/M7 endpoints: /settings, /health-context, /avatar-state, /feedback, DELETE /data, /debug.
// The fixtures are the Bridge's real answers (amika-watch-bridge/tests/test_contract.py writes them).

@Suite("Contract with the Bridge: settings, health, Delete All, debug")
struct BridgeOpsContractTests {
    @Test func swiftDefaultsAreTheBridgeDefaults() throws {
        let response = try JSONDecoder().decode(SettingsResponse.self, from: try fixture("settings_default.json"))
        #expect(response.settings == AmikaSettings().bridgeSettings)
        #expect(response.updatedAt == nil && response.ignored.isEmpty && !response.settings.healthContextEnabled)
    }

    @Test func bridgeSettingsUseTheWatchSyncKeys() throws {
        let encoded = try jsonObject(try JSONEncoder().encode(AmikaSettings().bridgeSettings))
        let watchKeys = Set(AmikaSettings().wcDictionary().keys).subtracting(AmikaSettings.watchOnlyKeys)
        #expect(Set(encoded.allKeys.compactMap { $0 as? String }) == watchKeys)
    }

    @Test func settingsRequestEncodesExactlyAsTheBridgeExpects() throws {
        let data = try fixture("settings_request.json")
        let decoded = try JSONDecoder().decode(BridgeSettings.self, from: data)
        #expect(try jsonObject(try JSONEncoder().encode(decoded)) == jsonObject(data))
        let app = AmikaSettings(bridge: decoded)
        #expect(app.bridgeSettings == decoded)
        #expect(app.quietHours.start == ClockTime(hour: 22, minute: 30) && app.voiceSpeed == .fast && !app.outlook)
    }

    @Test func decodesTheStoredSettings() throws {
        let response = try JSONDecoder().decode(SettingsResponse.self, from: try fixture("settings_response.json"))
        #expect(response.settings.healthContextEnabled && response.settings.quietEnd == "06:45")
        #expect(response.updatedAt == "2026-12-01T15:00:00-05:00")
    }

    @Test func malformedValuesFromTheBridgeKeepTheDefaults() throws {
        var odd = AmikaSettings().bridgeSettings
        odd.quietStart = "25:99"
        odd.voiceSpeed = "warp"
        let app = AmikaSettings(bridge: odd)
        #expect(app.quietHours.start == ClockTime(hour: 23, minute: 0) && app.voiceSpeed == .normal)
    }

    @Test func anOlderBridgeMissingNewerKeysStillDecodes() throws {
        // A newer iPhone may know a key that an older Bridge does not send: the missing key takes the app's default.
        let full = try #require(try JSONSerialization.jsonObject(with: try fixture("settings_response.json")) as? [String: Any])
        var older = full
        older.removeValue(forKey: "quiet_start")
        older.removeValue(forKey: "voice_during_workout")
        let data = try JSONSerialization.data(withJSONObject: older)
        let response = try JSONDecoder().decode(SettingsResponse.self, from: data)
        let defaults = AmikaSettings().bridgeSettings
        #expect(response.settings.quietStart == defaults.quietStart && response.settings.quietStart != "22:30")
        #expect(response.settings.voiceDuringWorkout == defaults.voiceDuringWorkout)
        #expect(response.settings.healthContextEnabled && response.settings.quietEnd == "06:45")  // the rest as sent
        #expect(try JSONDecoder().decode(BridgeSettings.self, from: Data("{}".utf8)) == defaults)
        // A key that is there with the wrong type is still an error, not a silent default.
        var wrong = full
        wrong["voice_enabled"] = "yes"
        let wrongData = try JSONSerialization.data(withJSONObject: wrong)
        #expect(throws: DecodingError.self) { _ = try JSONDecoder().decode(BridgeSettings.self, from: wrongData) }
    }

    @Test func healthContextRoundTrip() throws {
        let data = try fixture("health_context_request.json")
        let mine = HealthContextRequest(heartRate: 92, stepsToday: 6500, workoutActive: true, workoutType: "Running")
        #expect(try jsonObject(try JSONEncoder().encode(mine)) == jsonObject(data))
        let stored = try JSONDecoder().decode(HealthContextResponse.self, from: try fixture("health_context_response.json"))
        #expect(stored.ok && stored.stored && !stored.bridgeHasHealthOff)
        let off = try JSONDecoder().decode(HealthContextResponse.self, from: try fixture("health_context_off.json"))
        #expect(!off.ok && off.bridgeHasHealthOff)
    }

    @Test func nilHealthValuesAreSentAsNull() throws {
        let sent = try jsonObject(try JSONEncoder().encode(HealthContextRequest(heartRate: 70)))
        #expect(sent["steps_today"] is NSNull && sent["workout_type"] is NSNull && sent["heart_rate"] as? Int == 70)
    }

    @Test func decodesAvatarAndFeedback() throws {
        let avatar = try JSONDecoder().decode(AvatarStateResponse.self, from: try fixture("avatar_state.json"))
        #expect(avatar.avatar == .talking && avatar.updatedAt != nil)
        let data = try fixture("feedback_request.json")
        let request = try JSONDecoder().decode(FeedbackRequest.self, from: data)
        #expect(try jsonObject(try JSONEncoder().encode(request)) == jsonObject(data))
        #expect(try JSONDecoder().decode(FeedbackResponse.self, from: try fixture("feedback_response.json")).received)
    }

    @Test func deleteAllRequestAndAnswers() throws {
        #expect(try jsonObject(try JSONEncoder().encode(DeleteDataRequest())) == jsonObject(try fixture("delete_request.json")))
        let done = try JSONDecoder().decode(DeleteDataResponse.self, from: try fixture("delete_response.json"))
        #expect(done.deleted && done.counts["feedback"] == 1 && done.openamikaMemory == "skipped_mock")
        #expect(done.userMessage == "All Amika data deleted")
        let busy = try JSONDecoder().decode(DeleteDataResponse.self, from: try fixture("delete_response_busy.json"))
        #expect(!busy.deleted && busy.openamikaMemory == "busy" && busy.userMessage.contains("busy"))
    }

    @Test func decodesDebugInfo() throws {
        let debug = try JSONDecoder().decode(DebugInfo.self, from: try fixture("debug.json"))
        #expect(debug.openamika == "mock" && debug.uptimeS == 0 && debug.lastTalkAt != nil && debug.lastDigestAt == nil)
        #expect(debug.storeCounts["feedback"] == .some(1) && debug.healthContextEnabled && debug.lanOnly)
        #expect(debug.backupWarning == "No Bridge backup found - run backup on the Mac")
        var aged = debug
        aged.backupAgeDays = 9.5
        #expect(aged.backupWarning == "Last Bridge backup is 9 days old - run backup on the Mac")
        aged.backupAgeDays = 2
        #expect(aged.backupWarning == nil)
    }
}

@Suite("BridgeClient: settings, health, Delete All, debug")
struct BridgeOpsClientTests {
    let base = URL(string: "http://192.168.1.10:8000")!

    @Test func updateSettingsPostsTheWholeDictionary() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("settings_response.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        var settings = AmikaSettings()
        settings.healthContext = true
        let response = try await client.updateSettings(settings.bridgeSettings)
        #expect(response.settings.healthContextEnabled)
        let request = try #require(transport.sent.first)
        #expect(request.method == "POST" && request.url.path == "/settings" && request.headers["X-API-Key"] == "KEY")
        let body = try jsonObject(try #require(request.body))
        #expect(body["health_context_enabled"] as? Bool == true && body.count == 22 + AmikaSettings.momentKeys.count + 3)  // 17 + the 4 Always Listening keys (D-007) + crisis_card_enabled (D-31) + Moments + 3 day-context switches
    }

    @Test func readsSettingsBack() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("settings_default.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: transport)
        #expect(try await client.settings().settings == AmikaSettings().bridgeSettings)
        #expect(transport.sent.first?.method == "GET")
    }

    @Test func healthContextOffIsAnAnswerNotAnError() async throws {
        let transport = FakeTransport([HTTPResponse(status: 409, body: try fixture("health_context_off.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: transport)
        let response = try await client.sendHealthContext(HealthContextRequest(heartRate: 92))
        #expect(response.bridgeHasHealthOff && transport.sent.first?.url.path == "/health-context")
    }

    @Test func deleteAllSendsTheConfirmationWithALongTimeout() async throws {
        let transport = FakeTransport([HTTPResponse(status: 409, body: try fixture("delete_response_busy.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: transport)
        let response = try await client.deleteAllData(force: true)
        #expect(!response.deleted && response.openamikaMemory == "busy")
        let request = try #require(transport.sent.first)
        #expect(request.method == "DELETE" && request.url.path == "/data" && request.timeout == BridgeClient.deleteTimeout)
        let body = try jsonObject(try #require(request.body))
        #expect(body["confirm"] as? String == "DELETE" && body["force"] as? Bool == true)
    }

    @Test func deleteAllWithoutAJSONBodyIsATypedStatusError() async throws {
        // An unhandled Bridge exception (or a proxy) answers in plain text: that is "Bridge error 500", not "update".
        for status in [500, 502, 503] {
            let transport = FakeTransport([HTTPResponse(status: status, body: Data("Internal Server Error".utf8))])
            let client = try BridgeClient(baseURL: base, apiKey: "K", transport: transport)
            await #expect(throws: BridgeError.badStatus(status)) { _ = try await client.deleteAllData() }
        }
        let garbled = FakeTransport([HTTPResponse(status: 200, body: Data("<html>".utf8))])
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: garbled)
        await #expect(throws: BridgeError.invalidResponse) { _ = try await client.deleteAllData() }
    }

    @Test func otherCallsKeepTheNormalTimeout() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("debug.json")),
                                       HTTPResponse(status: 200, body: try fixture("avatar_state.json")),
                                       HTTPResponse(status: 200, body: try fixture("feedback_response.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: transport)
        #expect(try await client.debugInfo().version == "0.1.0")
        #expect(try await client.avatarState().avatar == .talking)
        #expect(try await client.sendFeedback(FeedbackRequest(said: "x", shouldSay: "y")).received)
        #expect(transport.sent.map(\.url.path) == ["/debug", "/avatar-state", "/feedback"])
        #expect(transport.sent.allSatisfy { $0.timeout == 10 })
    }

    @Test func authAndServerErrorsStayTyped() async throws {
        for (status, expected) in [(401, BridgeError.unauthorized), (500, .badStatus(500))] {
            let transport = FakeTransport([HTTPResponse(status: status), HTTPResponse(status: status)])
            let client = try BridgeClient(baseURL: base, apiKey: "K", transport: transport)
            await #expect(throws: expected) { _ = try await client.debugInfo() }
            await #expect(throws: expected) { _ = try await client.settings() }
        }
    }
}

@Suite("Clock drift (spec 18.7)")
struct ClockDriftWarningTests {
    let now = ISO8601.parse("2026-12-01T15:00:00-05:00")!

    @Test func warnsBeyondFiveMinutesEitherWay() {
        #expect(ClockDrift.warning(serverTime: "2026-12-01T15:12:00-05:00", now: now) == "Mac clock is off by 12 min - Fix Mac clock for correct hourly")
        #expect(ClockDrift.warning(serverTime: "2026-12-01T14:50:00-05:00", now: now) == "Mac clock is off by 10 min - Fix Mac clock for correct hourly")
    }

    @Test func quietWithinFiveMinutesOrUnreadable() {
        #expect(ClockDrift.warning(serverTime: "2026-12-01T15:04:59-05:00", now: now) == nil)
        #expect(ClockDrift.warning(serverTime: "2026-12-01T20:00:00Z", now: now) == nil)  // same instant, other zone
        #expect(ClockDrift.warning(serverTime: "yesterday", now: now) == nil)
    }
}

@Suite("Bridge settings sync (spec 16.8)")
struct BridgeSettingsSyncTests {
    @Test func sendsOncePerChangeAndNotAgainOnceAcknowledged() {
        var sync = BridgeSettingsSync()
        var settings = AmikaSettings()
        let first = sync.next(for: settings)
        #expect(first == BridgeSettings(settings))
        #expect(sync.next(for: settings) == nil)  // in flight: no second POST
        sync.sent(first!)
        #expect(sync.next(for: settings) == nil)  // the Bridge has it: health checks cost nothing
        settings.quietHours.enabled.toggle()
        #expect(sync.next(for: settings)?.quietHoursEnabled == settings.quietHours.enabled)
    }

    @Test func aChangeDuringAPostGoesOutAfterItSoTheNewestWins() {
        var sync = BridgeSettingsSync()
        var settings = AmikaSettings()
        let old = sync.next(for: settings)!
        settings.healthContext.toggle()
        #expect(sync.next(for: settings) == nil)  // never two POSTs racing
        sync.sent(old)
        #expect(sync.next(for: settings)?.healthContextEnabled == settings.healthContext)
    }

    @Test func aFailedPostIsTriedAgain() {
        var sync = BridgeSettingsSync()
        let settings = AmikaSettings()
        let copy = sync.next(for: settings)!
        sync.failed(copy)
        #expect(sync.next(for: settings) == copy)
    }

    @Test func aBridgeThatMayHaveForgottenGetsThemAgain() {
        var sync = BridgeSettingsSync()
        let settings = AmikaSettings()
        sync.sent(sync.next(for: settings)!)
        sync.health(reachable: true)
        #expect(sync.next(for: settings) == nil)  // first check after launch: nothing to forget
        sync.health(reachable: false)
        sync.health(reachable: true)  // it came back: it may have restarted on a fresh database
        let again = sync.next(for: settings)
        #expect(again != nil)
        sync.sent(again!)
        sync.forget()  // new URL or key, or a 409 health_context_off
        #expect(sync.next(for: settings) != nil)
    }
}
