import Foundation
import Testing
@testable import AmikaCore

@Suite("Quick Idea (#17) and Send to Phone (#35)")
struct IdeasTests {
    let when = Date(timeIntervalSince1970: 1_764_619_080)  // 2026-12-01T19:58:00Z

    @Test func makeTrimsAndRefusesEmpty() throws {
        #expect(QuickIdea.make("   \n ", at: when) == nil)
        let idea = try #require(QuickIdea.make("  Buy milk \n", at: when, id: "a"))
        #expect(idea == QuickIdea(id: "a", text: "Buy milk", createdAt: when))
        #expect(QuickIdea.make(String(repeating: "x", count: 1500), at: when)?.text.count == QuickIdea.maxLength)
    }

    @Test func outboxKeepsIdeasUntilAcknowledged() {
        var box = IdeaOutbox()
        #expect(box.waitingLine(for: "iPhone") == nil)
        box.add(QuickIdea(id: "1", text: "one", createdAt: when))
        box.add(QuickIdea(id: "2", text: "two", createdAt: when))
        box.add(QuickIdea(id: "1", text: "one again", createdAt: when))  // a resend: ignored
        #expect(box.pending.map(\.id) == ["1", "2"] && box.waitingLine(for: "iPhone") == "2 ideas waiting for iPhone")
        box.acknowledge("1")
        #expect(box.pending.map(\.id) == ["2"] && box.waitingLine(for: "the Bridge") == "1 idea waiting for the Bridge")
        box.acknowledge("unknown")
        #expect(box.count == 1)
    }

    @Test func outboxDropsTheOldestOnlyPastCapacity() {
        var box = IdeaOutbox()
        for i in 0..<IdeaOutbox.capacity { #expect(box.add(QuickIdea(id: "\(i)", text: "t", createdAt: when)) == nil) }
        let dropped = box.add(QuickIdea(id: "new", text: "t", createdAt: when))
        #expect(dropped?.id == "0" && box.count == IdeaOutbox.capacity && box.pending.last?.id == "new")
    }

    @Test func outboxSurvivesSaveAndLoad() throws {
        var box = IdeaOutbox()
        box.add(QuickIdea(id: "1", text: "keep me", createdAt: when))
        let loaded = try JSONDecoder().decode(IdeaOutbox.self, from: JSONEncoder().encode(box))
        #expect(loaded == box)
    }

    @Test func quickIdeaMessagesRoundTrip() throws {
        let idea = QuickIdea(id: "i-1", text: "Ask about the trip", createdAt: when)
        let d = WCMessage.quickIdea(idea).dictionary()
        #expect(d["type"] as? String == "quick_idea" && d["protocol_version"] as? Int == 1)
        #expect(WCMessage(dictionary: d) == .quickIdea(idea))
        #expect(WCMessage.quickIdea(idea).fitsInSendMessage())
        let ack = WCMessage.quickIdeaAck(id: "i-1", timestamp: 5)
        #expect(WCMessage(dictionary: ack.dictionary()) == ack && ack.type == "quick_idea_ack")
        #expect(WCMessage(dictionary: ["type": "quick_idea", "id": "x"]) == nil)  // no text: refused
        #expect(WCMessage(dictionary: ["type": "quick_idea_ack"]) == nil)
    }

    @Test func sendToPhoneRoundTripsAndFits() throws {
        let handoff = PhoneHandoff(id: "h-1", text: String(repeating: "word ", count: 2000), timestamp: 7)
        #expect(handoff.text.count == PhoneHandoff.maxLength)
        let message = WCMessage.sendToPhone(handoff)
        #expect(message.type == "send_to_phone" && message.fitsInSendMessage())
        #expect(WCMessage(dictionary: message.dictionary()) == message)
        #expect(WCMessage(dictionary: ["type": "send_to_phone", "id": "h"]) == nil)
        #expect(PhoneHandoff(text: "short", timestamp: 0).notificationBody == "short")
        #expect(handoff.notificationBody.count == 120 && handoff.notificationBody.hasSuffix("…"))
    }

    @Test func ideaRequestMatchesTheBridgeFixture() throws {
        let data = try fixture("idea_request.json")
        let decoded = try JSONDecoder().decode(IdeaRequest.self, from: data)
        #expect(decoded.id == "7A0E1C2B-0000-4000-8000-0000000000AA" && decoded.source == "watch")
        let idea = QuickIdea(id: decoded.id, text: decoded.text, createdAt: try #require(ISO8601.parse(decoded.createdAt)))
        let rebuilt = IdeaRequest(idea, timeZone: try #require(TimeZone(identifier: "America/New_York")))
        #expect(try jsonObject(JSONEncoder().encode(rebuilt)) == (try jsonObject(data)))
    }

    @Test func decodesIdeaResponses() throws {
        let created = try JSONDecoder().decode(IdeaResponse.self, from: try fixture("idea_response.json"))
        #expect(!created.duplicate && created.idea.text == "Ask Amika about the trip budget")
        #expect(created.idea.createdAt == "2026-12-01T19:58:00+00:00" && created.idea.receivedAt == "2026-12-01T20:00:00.000000+00:00")
        let list = try JSONDecoder().decode(IdeasList.self, from: try fixture("ideas_list.json"))
        #expect(list.ideas == [created.idea])
    }

    @Test func clientPostsAndListsIdeas() async throws {
        let transport = IdeaTransport()
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "k", transport: transport)
        let saved = try await client.postIdea(IdeaRequest(QuickIdea(id: "7A0E1C2B-0000-4000-8000-0000000000AA",
                                                                    text: "Ask Amika about the trip budget", createdAt: when)))
        #expect(!saved.duplicate)
        let list = try await client.ideas(since: "2026-12-01T00:00:00+00:00", limit: 50)
        #expect(list.ideas.count == 1)
        let requests = await transport.requests
        #expect(requests[0].method == "POST" && requests[0].url.absoluteString == "http://192.168.1.10:8000/ideas")
        #expect(requests[0].headers["X-API-Key"] == "k")
        #expect(requests[1].url.absoluteString == "http://192.168.1.10:8000/ideas?limit=50&since=2026-12-01T00:00:00%2B00:00")
    }
}

private actor IdeaTransport: HTTPTransport {
    private(set) var requests: [HTTPRequest] = []

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        requests.append(request)
        let name = request.method == "POST" ? "idea_response.json" : "ideas_list.json"
        return HTTPResponse(status: request.method == "POST" ? 201 : 200, headers: [:], body: try fixture(name))
    }
}
