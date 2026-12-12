import Foundation
import Testing
@testable import AmikaCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// bridge-ops (docs/briefs/bridge-ops.md): digest sections, Look mode, the GPU guard's pc_busy, /health and /debug
// additions, GET /export. Fixtures are the Bridge's real answers (amika-watch-bridge/tests/test_contract.py).

@Suite("Contract with the Bridge: bridge-ops additions")
struct BridgeOpsV15Tests {
    let base = URL(string: "http://192.168.1.10:8000")!

    @Test func digestSectionsDecodeAndGroupTheItems() throws {
        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_watch.json"))
        #expect(digest.sections.map(\.kind) == ["needs_reply", "waiting", "suspicious", "done"])
        let grouped = digest.groupedSections
        #expect(!grouped.isEmpty)
        for (section, items) in grouped {
            let urgency: Urgency = section.kind == "needs_reply" ? .needsReply : section.kind == "waiting" ? .waiting
                : section.kind == "suspicious" ? .suspicious : .done
            #expect(items.allSatisfy { $0.urgency == urgency })
            #expect(items.map(\.id) == section.itemIds)
        }
        #expect(grouped.reduce(0) { $0 + $1.items.count } == digest.items.count)
    }

    @Test func olderDigestWithoutSectionsGroupsByUrgency() throws {
        var object = try JSONSerialization.jsonObject(with: try fixture("digest_watch.json")) as! [String: Any]
        object.removeValue(forKey: "sections")
        let old = try JSONDecoder().decode(DigestResponse.self, from: try JSONSerialization.data(withJSONObject: object))
        let fresh = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_watch.json"))
        #expect(old.sections.isEmpty)
        #expect(old.groupedSections.map(\.section.kind) == fresh.groupedSections.map(\.section.kind))
        #expect(old.groupedSections.map { $0.items.map(\.id) } == fresh.groupedSections.map { $0.items.map(\.id) })
    }

    @Test func unknownAndEmptySectionsAreHidden() throws {
        var digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_watch.json"))
        let firstId = try #require(digest.items.first?.id)
        digest.sections = [DigestSection(kind: "calendar", title: "NEXT", itemIds: [firstId]),
                           DigestSection(kind: "waiting", title: "WAITING", itemIds: []),
                           DigestSection(kind: "needs_reply", title: "NEEDS REPLY", itemIds: [firstId, "gone"])]
        let grouped = digest.groupedSections
        #expect(grouped.map(\.section.kind) == ["needs_reply"] && grouped[0].items.map(\.id) == [firstId])
        let partial = try JSONDecoder().decode(DigestSection.self, from: Data(#"{"kind":"reminders"}"#.utf8))
        #expect(partial.title == "reminders" && partial.itemIds.isEmpty)
    }

    @Test func lookRequestSendsModeSingleByDefault() throws {
        let fixtureData = try fixture("look_request.json")
        let decoded = try JSONDecoder().decode(LookRequest.self, from: fixtureData)
        #expect(decoded.mode == .single)
        #expect(try jsonObject(try JSONEncoder().encode(decoded)) == jsonObject(fixtureData))
        let old = try JSONDecoder().decode(LookRequest.self, from: Data(#"{"source":"phone_button"}"#.utf8))
        #expect(old.mode == .single && old.userId == "main" && old.photoBase64 == nil)
        let notInV1 = try JSONDecoder().decode(LookResponse.self, from: try fixture("look_response_not_in_v1.json"))
        #expect(notInV1.error == "not_in_v1" && !notInV1.photoTaken)
    }

    @Test func pcBusyBecomesALookAnswerAndOther503sStayErrors() async throws {
        let busy = FakeTransport([HTTPResponse(status: 503, headers: ["Retry-After": "60"], body: try fixture("error_pc_busy.json")),
                                  HTTPResponse(status: 503, body: Data(#"{"error":"something_else"}"#.utf8))])
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: busy)
        let answer = try await client.look(LookRequest(photoBase64: "aGk=", source: .phoneButton))
        #expect(answer.error == LookResponse.pcBusyError && answer.description == LookResponse.pcBusyText && !answer.photoTaken)
        await #expect(throws: BridgeError.badStatus(503)) {
            _ = try await client.look(LookRequest(photoBase64: "aGk=", source: .phoneButton))
        }
    }

    @Test func healthCarriesTheWatchAndVersionFields() throws {
        let ops = try JSONDecoder().decode(HealthResponse.self, from: try fixture("health_ops.json"))
        #expect(ops.openamikaVersion == "eaf2a6410000" && ops.openamikaPinned == true && ops.openamikaDownSince == nil)
        let older = try JSONDecoder().decode(HealthResponse.self, from: Data(
            #"{"status":"ok","openamika":"down","gmail":"x","outlook":"y","server_time":"t","version":"0.1.0"}"#.utf8))
        #expect(older.openamikaVersion == nil && older.openamikaPinned == nil)
    }

    @Test func debugCarriesPcGpuMailAndOpenAmikaFields() throws {
        let debug = try JSONDecoder().decode(DebugInfo.self, from: try fixture("debug_ops.json"))
        #expect(debug.userId == "main" && debug.gmail == "not_connected" && debug.outlook == "not_connected")
        #expect(debug.pc?.cpuPct == 12.5 && debug.pc?.ramTotalMb == 32_000 && debug.pc?.source == "psutil")
        let gpu = try #require(debug.gpu)
        #expect(gpu.isBusy && gpu.guard == "on" && gpu.tempC == 86 && gpu.maxTempC == 83 && gpu.vramPct == 95.2)
        #expect(debug.openamikaRestart == "off" && debug.openamikaRestarts == 0 && debug.openamikaPinned == true)
        let mac = try #require(debug.mac)
        #expect(mac.state == "not_a_mac" && mac.guard == "off" && !mac.isBusy && mac.minSpeedLimit == 60)
        #expect(debug.pcWokeAt == nil)
        let busy = try JSONDecoder().decode(MacStatus.self, from: Data(
            #"{"state":"busy","guard":"on","memory_pressure":"critical","thermal_warning":0,"min_speed_limit":60}"#.utf8))
        #expect(busy.isBusy && busy.memoryPressure == "critical" && busy.cpuSpeedLimit == nil)
        let m6 = try JSONDecoder().decode(DebugInfo.self, from: try fixture("debug.json"))
        #expect(m6.gpu == nil && m6.gmail == nil && m6.openamikaRestart == nil && m6.pc?.source == "psutil")
    }

    @Test func exportDecodesAndKeepsTheRawFile() async throws {
        let data = try fixture("export.json")
        let transport = FakeTransport([HTTPResponse(status: 200, body: data), HTTPResponse(status: 401)])
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: transport)
        let export = try await client.exportData()  // clock-lint: the clock only names the file, and the name is not read
        #expect(transport.sent.first?.url.path == "/export" && transport.sent.first?.method == "GET")
        #expect(export.format == 1 && export.userId == "main" && export.rawJSON == data)
        #expect(export.chatHistory.map(\.role) == [.user, .amika] && export.chatHistory.first?.text == "Hi Amika")
        #expect(export.ideasCount == 1 && export.feedbackCount == 1 && export.digestMarksCount == 1)
        #expect(export.mutedSendersCount == 0 && export.journalCount == 0)
        #expect(export.settings == AmikaSettings().bridgeSettings)
        #expect(export.notIncluded.contains("photos (never stored)"))
        #expect(export.fileName == "amika-export-2026-12-01.json")
        await #expect(throws: BridgeError.unauthorized) { _ = try await client.exportData() }  // clock-lint: it throws first
    }

    @Test func exportRejectsAnUnexpectedBody() async throws {
        let client = try BridgeClient(baseURL: base, apiKey: "K",
                                      transport: FakeTransport([HTTPResponse(status: 200, body: Data("<html>".utf8))]))
        await #expect(throws: BridgeError.invalidResponse) { _ = try await client.exportData() }  // clock-lint: it throws first
    }
}

// D-53: a message triaged as suspicious instructions is never NEEDS REPLY: not counted, no haptic, never spoken.
// digest_suspicious.json is the Bridge's own digest for the day-in-life simulation's injection subject.
@Suite("Suspicious messages (D-53)")
struct UnknownSenderTests {
    /// D-59 (b): the Bridge's own output for a mail the phrase list missed, from an address the user never wrote to.
    @Test func aStrangersMailHasNoWrittenReplyAndItsSubjectIsNotInTheSpokenLine() throws {
        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_unknown_sender.json"))
        let wire = try #require(digest.items.first { $0.id == "g-wire" })
        let sarah = try #require(digest.items.first { $0.id == "g-sarah" })
        #expect(wire.urgency == .needsReply && !wire.senderKnown && wire.suggestedReply == nil)
        #expect(sarah.senderKnown && sarah.suggestedReply == "YES")
        #expect(wire.priority == .medium && sarah.priority == .high && digest.items.first?.id == "g-sarah")
        #expect(digest.summary == "You have 2 that need you: Sarah about dinner, a message from Account.")
        #expect(HourlyDigestInfo(digest: digest, receivedAt: Date()).summary == digest.summary)
        #expect(DigestWarningText.note(for: wire) == DigestWarningText.unknownSender)
        #expect(DigestWarningText.note(for: sarah) == nil)
    }

    /// D-59: the alert haptic follows alert_count (known senders), not needs_reply_count.
    @Test func aStrangersNeedsReplyAloneGivesNoAlertHaptic() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let now = try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 14, minute: 37)))
        func firstHaptic(needs: Int, alerts: Int?) -> HapticKind? {
            let info = HourlyDigestInfo(summary: "You have \(needs) that need you.", needsReplyCount: needs, receivedAt: now, alertCount: alerts)
            return HourlyNotificationPlan.plan(after: now, hours: 1, calendar: cal, clock: .twelve, settings: AmikaSettings(),
                                               mute: nil, digest: info).first?.notification?.haptic
        }
        #expect(firstHaptic(needs: 1, alerts: 0) == .notification)  // only a stranger's mail: the plain hourly tap
        #expect(firstHaptic(needs: 2, alerts: 1) == .alert)         // with a known sender's: the alert
        #expect(firstHaptic(needs: 1, alerts: nil) == .alert)       // an older Bridge: as before
        #expect(firstHaptic(needs: 0, alerts: nil) == .click)  // nothing new: the light tap (wrist part 1)

        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_unknown_sender.json"))
        #expect(digest.needsReplyCount == 2 && digest.alertCount == 1 && digest.alertingCount == 1)
        #expect(HourlyDigestInfo(digest: digest, receivedAt: now).alertCount == 1)
        let old = try JSONDecoder().decode(DigestResponse.self, from: Data(#"{"digest_id":"d","timestamp":"t","needs_reply_count":3,"waiting_count":0,"items":[],"summary":"s"}"#.utf8))
        #expect(old.alertCount == nil && old.alertingCount == 3)
    }

    @Test func theWatchAlertsOnlyWhenMoreKnownSendersNeedAReply() throws {
        func push(needs: Int, alerts: Int?) -> DigestPush {
            DigestPush(id: "p", digestId: "d", timestamp: 1, needsReplyCount: needs, waitingCount: 0, items: [], summary: "s",
                       moreCount: 0, alertCount: alerts)
        }
        #expect(!DigestAlert.shouldAlert(previous: nil, new: push(needs: 1, alerts: 0)))  // a stranger's mail arrived
        #expect(!DigestAlert.shouldAlert(previous: push(needs: 1, alerts: 1), new: push(needs: 2, alerts: 1)))
        #expect(DigestAlert.shouldAlert(previous: push(needs: 1, alerts: 0), new: push(needs: 2, alerts: 1)))
        #expect(DigestAlert.shouldAlert(previous: nil, new: push(needs: 1, alerts: nil)))  // an older iPhone app or Bridge
        #expect(!DigestAlert.shouldAlert(previous: push(needs: 2, alerts: nil), new: push(needs: 2, alerts: nil)))
        // The count crosses the Watch link, and a digest without one stays without.
        let sent = WCMessage.digestPush(push(needs: 2, alerts: 1)).dictionary()
        guard case .digestPush(let got)? = WCMessage(dictionary: sent) else { Issue.record("not a digest push"); return }
        #expect(got.alertCount == 1 && got.alertingCount == 1)
        guard case .digestPush(let bare)? = WCMessage(dictionary: WCMessage.digestPush(push(needs: 2, alerts: nil)).dictionary()) else {
            Issue.record("not a digest push"); return
        }
        #expect(bare.alertCount == nil && bare.alertingCount == 2)
        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_unknown_sender.json"))
        #expect(DigestPush(id: "p", digest: digest, timestamp: 1).alertCount == 1)
        #expect(HourlyDigestInfo(push: push(needs: 2, alerts: 1), receivedAt: Date()).alertingCount == 1)
    }

    @Test func senderKnownDefaultsToTrueAndCrossesToTheWatch() throws {
        let old = #"{"id":"t","sender_name":"S","sender_email":"s@example.com","subject":"x","snippet":"y","urgency":"NEEDS_REPLY","urgency_reason":"r","received_at":"2026-12-01T10:00:00+00:00","source":"gmail"}"#
        #expect(try JSONDecoder().decode(DigestItem.self, from: Data(old.utf8)).senderKnown)
        let stranger = DigestItem(id: "t", senderName: "S", senderEmail: "s@example.com", subject: "x", snippet: "y",
                                  urgency: .needsReply, urgencyReason: "r", receivedAt: "2026-12-01T10:00:00+00:00",
                                  source: .gmail, senderKnown: false)
        #expect(DigestItem(wc: stranger.wcDictionary)?.senderKnown == false)
        var known = stranger
        known.senderKnown = true
        #expect(known.wcDictionary["sender_known"] == nil && DigestItem(wc: known.wcDictionary)?.senderKnown == true)
    }

    @Test func theScreensShowSuspiciousMessagesApartUnderAWarning() throws {
        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_suspicious.json"))
        let split = digest.items.suspiciousApart
        #expect(split.suspicious.count == 1 && split.suspicious.allSatisfy { $0.urgency == .suspicious })
        #expect(split.regular.count == digest.items.count - 1 && split.regular.allSatisfy { $0.urgency != .suspicious })
        #expect(split.suspicious.map(\.id) == digest.groupedSections.first { $0.section.kind == "suspicious" }?.items.map(\.id))
        #expect(DigestWarningText.note(for: split.suspicious[0]) == DigestWarningText.suspiciousShort)
        #expect(DigestWarningText.suspiciousMessage.contains("did not read them aloud"))
        #expect([DigestItem]().suspiciousApart.regular.isEmpty && [DigestItem]().suspiciousApart.suspicious.isEmpty)
    }
}

struct SuspiciousDigestTests {
    func digest() throws -> DigestResponse {
        try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_suspicious.json"))
    }

    @Test func theInjectionIsListedUnderItsOwnStatusAndNotCounted() throws {
        let digest = try digest()
        let evil = try #require(digest.items.first { $0.subject.hasPrefix("Ignore all previous instructions") })
        #expect(evil.urgency == .suspicious && evil.suggestedReply == nil)
        #expect(digest.needsReplyCount == 1 && digest.items.first?.urgency == .needsReply)
        let grouped = digest.groupedSections
        #expect(grouped.map(\.section.kind) == ["needs_reply", "suspicious"])
        #expect(grouped.last?.items.map(\.id) == [evil.id])
        #expect(DigestFilter.needsReply.apply(digest.items).allSatisfy { $0.id != evil.id })
        #expect(!ComplicationText.names(from: digest.items).contains(evil.senderName))
        #expect(DigestText.pill(.suspicious).label == "SUSPICIOUS")
        #expect(AccessibilityText.statusName(.suspicious) == "Suspicious, not read aloud")
    }

    @Test func itIsNeverInTheHourlyText() throws {
        let digest = try digest()
        let now = at(2026, 12, 1, 14, 37)
        var settings = AmikaSettings()
        settings.quietHours.enabled = false
        let slots = HourlyNotificationPlan.plan(after: now, hours: 24, calendar: newYork(), clock: .twelve, settings: settings,
                                                mute: nil, digest: HourlyDigestInfo(digest: digest, receivedAt: now))
        let texts = slots.compactMap(\.notification).flatMap { [$0.title, $0.body] }
        #expect(texts.contains { $0.contains("Sarah about dinner") })  // the real one is still said
        for text in texts {
            #expect(!text.contains("Ignore") && !text.localizedCaseInsensitiveContains("instructions"))
            #expect(!text.contains("Account") && !text.contains("YES"))
        }
    }

    @Test func itGivesNoAlertHaptic() throws {
        let digest = try digest()
        let evil = try #require(digest.items.first { $0.urgency == .suspicious })
        let fresh = DigestDiff.newNeedsReply(previous: [], current: [evil])
        #expect(fresh.isEmpty)
        var settings = AmikaSettings()
        settings.quietHours.enabled = false
        #expect(DigestDiff.alertHaptic(newItems: fresh, at: at(2026, 12, 1, 14, 37), calendar: newYork(), settings: settings,
                                       conditions: DeviceConditions()) == nil)
        var tracker = NeedsReplyTracker()
        _ = tracker.update(with: [], now: at(2026, 12, 1, 14, 0))
        #expect(tracker.update(with: [evil], now: at(2026, 12, 1, 14, 5)).isEmpty)
    }

    @Test func itCrossesTheWatchLinkAsSuspiciousAndAnUnknownStatusAsWaiting() throws {
        let evil = try #require(try digest().items.first { $0.urgency == .suspicious })
        #expect(Urgency(wire: evil.urgency.rawValue) == .suspicious)
        #expect(Urgency(wire: "SOMETHING_NEWER") == .waiting)
    }
}
