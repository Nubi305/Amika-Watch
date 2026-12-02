import Foundation
import Testing
@testable import AmikaCore

/// `theirs` minus the keys whose value is null: Swift leaves nil fields out, which means the same to pydantic.
private func withoutNulls(_ data: Data) throws -> NSDictionary {
    let object = try jsonObject(data).mutableCopy() as! NSMutableDictionary
    for (key, value) in object where value is NSNull { object.removeObject(forKey: key) }
    return object
}

@Suite("Message triage contract (M5 fixtures)")
struct MailTriageContractTests {
    @Test func liveDigestCarriesPriorityBadgesAndSourceStatus() throws {
        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_live_phone.json"))
        #expect(digest.sourceStatus == ["gmail": "connected", "outlook": "connected"] && digest.badges.isEmpty)
        let first = try #require(digest.items.first)
        #expect(first.id == "g-sarah" && first.priority == .high && first.urgency == .needsReply)
        let invite = try #require(digest.items.first { $0.id == "o-invite" })
        #expect(invite.isInvite && invite.priority == .medium && invite.suggestedReply == nil)
        let files = try #require(digest.items.first { $0.id == "o-files" })
        #expect(files.hasAttachment && DigestText.badges(files) == [ItemBadge(label: "Attachment", symbol: "paperclip")])
        #expect(DigestText.badges(invite) == [ItemBadge(label: "Invite", symbol: "calendar")])
        #expect(digest.items.contains { $0.urgency == .waiting } && digest.items.contains { $0.urgency == .done })
    }

    @Test func disconnectedGmailShowsTheBadge() throws {
        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_live_disconnected.json"))
        #expect(digest.sourceStatus["gmail"] == "disconnected")
        #expect(digest.badges == ["Gmail disconnected - Reconnect"])
        #expect(digest.items.allSatisfy { $0.source == .outlook })
        // The line Amika speaks names the problem too (spec 16.10): no view shows `badges` yet.
        #expect(digest.summary.hasSuffix("Gmail is disconnected. Reconnect it on the Mac."))
    }

    @Test func mockDigestStillDecodesAndHasNoBadges() throws {
        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_watch.json"))
        #expect(digest.sourceStatus.isEmpty && digest.badges.isEmpty)
        #expect(digest.items[0].priority == .high && digest.items[2].hasAttachment)
    }

    @Test func actionsShowUpInTheDigest() throws {
        let digest = try JSONDecoder().decode(DigestResponse.self, from: try fixture("digest_phone_after_actions.json"))
        #expect(!digest.items.contains { $0.id == "mock-g-1" })  // snoozed
        let mike = try #require(digest.items.first { $0.id == "mock-o-2" })
        #expect(mike.urgency == .done && mike.suggestedReply == nil)
    }

    @Test func actionResponsesDecode() throws {
        let snooze = try JSONDecoder().decode(DigestActionResponse.self, from: try fixture("snooze_response.json"))
        #expect(snooze.success && snooze.applied && snooze.until == "2026-12-01T15:58:00-05:00")
        for name in ["mute_response.json", "done_response.json", "disconnect_response.json"] {
            let response = try JSONDecoder().decode(DigestActionResponse.self, from: try fixture(name))
            #expect(response.success && response.error.isEmpty, "\(name)")
        }
    }

    @Test func sourcesDecode() throws {
        let live = try JSONDecoder().decode(MailSourcesResponse.self, from: try fixture("sources_live.json"))
        #expect(live.mode == "live" && live.sources.map(\.source) == [.gmail, .outlook])
        #expect(live.sources[0].accountEmail == "me@example.com" && live.sources[0].badge == nil)
        let mock = try JSONDecoder().decode(MailSourcesResponse.self, from: try fixture("sources_mock.json"))
        #expect(mock.mode == "mock" && mock.mutedSenders == ["mike@example.org"] && mock.sources.allSatisfy { $0.status == "mock" })
    }

    @Test func replyErrorDecodes() throws {
        let reply = try JSONDecoder().decode(ReplyResponse.self, from: try fixture("reply_response_disconnected.json"))
        #expect(!reply.success && reply.error == "source_disconnected")
    }

    @Test(arguments: ["mute_request.json", "snooze_request.json", "done_request.json", "disconnect_request.json"])
    func requestsEncodeExactlyAsTheBridgeExpects(name: String) throws {
        let data = try fixture(name)
        let reencoded: Data
        switch name {
        case "mute_request.json": reencoded = try JSONEncoder().encode(try JSONDecoder().decode(MuteRequest.self, from: data))
        case "snooze_request.json": reencoded = try JSONEncoder().encode(try JSONDecoder().decode(SnoozeRequest.self, from: data))
        case "done_request.json": reencoded = try JSONEncoder().encode(try JSONDecoder().decode(DoneRequest.self, from: data))
        default: reencoded = try JSONEncoder().encode(try JSONDecoder().decode(DisconnectRequest.self, from: data))
        }
        #expect(try jsonObject(reencoded) == withoutNulls(data))
    }

    @Test func olderBridgeWithoutM5FieldsStillDecodes() throws {
        let json = Data(#"{"digest_id":"d","timestamp":"t","needs_reply_count":0,"waiting_count":0,"items":[{"id":"x","sender_name":"A","sender_email":"a@b.c","subject":"s","snippet":"p","urgency":"DONE","urgency_reason":"r","received_at":"2026-12-01T15:00:00-05:00","source":"gmail"}],"summary":"s"}"#.utf8)
        let digest = try JSONDecoder().decode(DigestResponse.self, from: json)
        #expect(digest.sourceStatus.isEmpty && digest.items[0].priority == .low && !digest.items[0].hasAttachment && !digest.items[0].isInvite)
    }

    @Test func unknownPriorityAndStatusAreHarmless() throws {
        let item = Data(#"{"id":"x","sender_name":"A","sender_email":"a@b.c","subject":"s","snippet":"p","urgency":"NEEDS_REPLY","urgency_reason":"r","received_at":"2026-12-01T15:00:00-05:00","source":"gmail","priority":"critical"}"#.utf8)
        #expect(try JSONDecoder().decode(DigestItem.self, from: item).priority == .low)
        #expect(MailBadge.text(source: .outlook, status: "quantum") == nil)
        #expect(MailBadge.text(source: .outlook, status: "throttled") == "Outlook busy - retrying")
    }
}

@Suite("BridgeClient message triage")
struct MailTriageClientTests {
    let base = URL(string: "http://192.168.1.10:8000")!

    @Test func muteSnoozeDonePostTheirBodies() async throws {
        let transport = FakeTransport([
            HTTPResponse(status: 200, body: try fixture("mute_response.json")),
            HTTPResponse(status: 200, body: try fixture("snooze_response.json")),
            HTTPResponse(status: 200, body: try fixture("done_response.json")),
        ])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        _ = try await client.mute(MuteRequest(senderEmail: "mike@example.org", updatedAt: "2026-12-01T14:58:00-05:00"))
        let snoozed = try await client.snooze(SnoozeRequest(threadId: "mock-g-1", source: .gmail))
        _ = try await client.markDone(DoneRequest(threadId: "mock-o-2", source: .outlook))
        #expect(transport.sent.map(\.url.path) == ["/digest/mute", "/digest/snooze", "/digest/done"])
        #expect(transport.sent.allSatisfy { $0.method == "POST" && $0.headers["X-API-Key"] == "KEY" })
        let mute = try JSONSerialization.jsonObject(with: try #require(transport.sent[0].body)) as? [String: Any]
        #expect(mute?["sender_email"] as? String == "mike@example.org" && mute?["muted"] as? Bool == true)
        let snooze = try JSONSerialization.jsonObject(with: try #require(transport.sent[1].body)) as? [String: Any]
        #expect(snooze?["minutes"] as? Int == 60 && snooze?["thread_id"] as? String == "mock-g-1" && snooze?["updated_at"] == nil)
        #expect(snoozed.until != nil)
    }

    @Test func sourcesAndDisconnect() async throws {
        let transport = FakeTransport([
            HTTPResponse(status: 200, body: try fixture("sources_live.json")),
            HTTPResponse(status: 200, body: try fixture("disconnect_response.json")),
        ])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let sources = try await client.mailSources()
        #expect(sources.sources.count == 2 && transport.sent[0].method == "GET" && transport.sent[0].url.path == "/digest/sources")
        let gone = try await client.disconnectMail(.outlook)
        #expect(gone.success && transport.sent[1].url.path == "/digest/disconnect")
        let body = try JSONSerialization.jsonObject(with: try #require(transport.sent[1].body)) as? [String: Any]
        #expect(body?["source"] as? String == "outlook")
    }

    @Test func aRefusedActionIsAnAnswerNotAThrow() async throws {
        let refused = Data(#"{"success":false,"applied":false,"updated_at":"","until":null,"error":"invalid_sender_email"}"#.utf8)
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: FakeTransport([HTTPResponse(status: 400, body: refused)]))
        let answer = try await client.mute(MuteRequest(senderEmail: "nope"))
        #expect(!answer.success && answer.error == "invalid_sender_email")
    }

    @Test func replyErrorsFromLiveMailAreAnswersToo() async throws {
        for status in [409, 502, 503] {
            let body = Data(#"{"success":false,"error":"source_disconnected"}"#.utf8)
            let client = try BridgeClient(baseURL: base, apiKey: "K", transport: FakeTransport([HTTPResponse(status: status, body: body)]))
            let reply = try await client.reply(ReplyRequest(threadId: "t", source: .gmail, text: "hi", confirmed: true))
            #expect(!reply.success, "\(status)")
        }
    }
}
