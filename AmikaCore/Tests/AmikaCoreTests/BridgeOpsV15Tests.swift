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
        #expect(digest.sections.map(\.kind) == ["needs_reply", "waiting", "done"])
        let grouped = digest.groupedSections
        #expect(!grouped.isEmpty)
        for (section, items) in grouped {
            let urgency: Urgency = section.kind == "needs_reply" ? .needsReply : section.kind == "waiting" ? .waiting : .done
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
        let export = try await client.exportData()
        #expect(transport.sent.first?.url.path == "/export" && transport.sent.first?.method == "GET")
        #expect(export.format == 1 && export.userId == "main" && export.rawJSON == data)
        #expect(export.chatHistory.map(\.role) == [.user, .amika] && export.chatHistory.first?.text == "Hi Amika")
        #expect(export.ideasCount == 1 && export.feedbackCount == 1 && export.digestMarksCount == 1)
        #expect(export.mutedSendersCount == 0 && export.journalCount == 0)
        #expect(export.settings == AmikaSettings().bridgeSettings)
        #expect(export.notIncluded.contains("photos (never stored)"))
        #expect(export.fileName == "amika-export-2026-12-01.json")
        await #expect(throws: BridgeError.unauthorized) { _ = try await client.exportData() }
    }

    @Test func exportRejectsAnUnexpectedBody() async throws {
        let client = try BridgeClient(baseURL: base, apiKey: "K",
                                      transport: FakeTransport([HTTPResponse(status: 200, body: Data("<html>".utf8))]))
        await #expect(throws: BridgeError.invalidResponse) { _ = try await client.exportData() }
    }
}
