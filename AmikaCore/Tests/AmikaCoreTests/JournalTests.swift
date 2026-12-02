import Foundation
import Testing
@testable import AmikaCore

@Suite("Our Story journal (docs/STORY.md)")
struct JournalTests {
    @Test func decodesTheBridgeFixtures() throws {
        let list = try JSONDecoder().decode(JournalList.self, from: try fixture("journal_list.json"))
        let entry = try #require(list.entries.first)
        #expect(entry.date == "2026-12-01" && entry.writtenBy == "ollama" && entry.postcard == .none)
        #expect(entry.counts == JournalCounts(talks: 2, ideas: 0, looks: 2, workouts: 1, needsReply: 2, waiting: 1))
        #expect(entry.coveredFrom == "2026-12-01T00:00:00-05:00" && !entry.createdAt.isEmpty)
        // Every sentence cites facts that exist in the entry (the Bridge drops any that do not).
        let ids = Set(entry.facts.map(\.id))
        #expect(!entry.sentences.isEmpty)
        for sentence in entry.sentences { #expect(!sentence.facts.isEmpty && Set(sentence.facts).isSubset(of: ids)) }
        #expect(entry.facts.map(\.kind) == ["talk_count", "talk", "talk", "look_count", "workout", "digest"])

        #expect(entry.title == "Tuesday, December 1")  // the Bridge always titles a page with its date
        let run = try JSONDecoder().decode(JournalRunResponse.self, from: try fixture("journal_run_response.json"))
        #expect(run == JournalRunResponse(started: true, date: "2026-12-01"))
        let settings = try JSONDecoder().decode(JournalSettings.self, from: try fixture("journal_settings.json"))
        #expect(settings == JournalSettings(retentionDays: 365))
    }

    @Test func unknownPostcardStateReadsAsNone() throws {
        let data = Data(#"["ready", "painting"]"#.utf8)
        #expect(try JSONDecoder().decode([JournalPostcard].self, from: data) == [.ready, .none])
    }

    @Test func settingsEncodeSnakeCase() throws {
        let data = try JSONEncoder().encode(JournalSettings(retentionDays: 90))
        #expect(String(decoding: data, as: UTF8.self) == #"{"retention_days":90}"#)
    }

    @Test func countsLineLeavesZerosOut() {
        #expect(JournalText.countsLine(JournalCounts()) == nil)
        #expect(JournalText.countsLine(JournalCounts(talks: 1, ideas: 2, looks: 0, workouts: 1, needsReply: 1))
                == "1 talk · 2 ideas · 1 workout · 1 needs a reply")
        #expect(JournalText.countsLine(JournalCounts(looks: 3, needsReply: 2)) == "3 looks · 2 need a reply")
    }

    @Test func sourceAndPostcardLines() {
        var entry = JournalEntry.sample
        #expect(JournalText.sourceLine(entry) == "Written on your Mac from what happened that day")
        #expect(JournalText.emptyMessage.contains("around 9 pm"))
        entry.writtenBy = "plain"
        #expect(JournalText.sourceLine(entry).hasPrefix("Just the facts"))
        #expect(JournalText.postcardLine(.none) == nil && JournalText.postcardLine(.ready) == nil)
        #expect(JournalText.postcardLine(.queued) != nil && JournalText.postcardLine(.failed) != nil)
    }

    @Test func dateLineAndAccessibility() {
        let us = Locale(identifier: "en_US")
        #expect(JournalText.dateLine("2026-12-01", locale: us) == "Tuesday, December 1")
        #expect(JournalText.dateLine("2026-03-08", locale: us) == "Sunday, March 8")  // a DST day: still the right date
        #expect(JournalText.dateLine("not a date", locale: us) == "not a date")
        var entry = JournalEntry.sample
        entry.postcard = .ready
        let label = JournalText.accessibilityLabel(entry, locale: us)
        #expect(label.hasPrefix("Tuesday, December 1. You talked with Amika 2 times"))  // the date-title is said once
        #expect(!JournalText.showsTitle(entry, locale: us))
        entry.title = "A good day"
        #expect(JournalText.showsTitle(entry, locale: us))
        #expect(JournalText.accessibilityLabel(entry, locale: us).hasPrefix("Tuesday, December 1. A good day. You talked"))
        #expect(label.hasSuffix("2 talks · 1 idea · 1 workout. Has a postcard"))
    }

    @Test func retentionLabels() {
        #expect(JournalSettings.retentionChoices.map(JournalSettings.label) == ["1 month", "3 months", "1 year", "2 years", "10 years"])
        #expect(JournalSettings.label(45) == "45 days")
        #expect(JournalSettings.retentionChoices.contains(JournalSettings.defaultRetentionDays))
    }

    @Test func screenState() {
        #expect(ListScreenState.journal(loaded: false, error: nil, count: 0) == .loading(slow: false))
        #expect(ListScreenState.journal(loaded: true, error: nil, count: 0) == .empty)
        #expect(ListScreenState.journal(loaded: true, error: "Bridge offline", count: 0) == .error("Bridge offline"))
        #expect(ListScreenState.journal(loaded: true, error: "Bridge offline", count: 2) == .items)  // keep showing what we have
    }

    @Test func clientCallsTheJournalRoutes() async throws {
        let transport = JournalTransport()
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "k", transport: transport)
        #expect(try await client.journal(days: 7).entries.count == 1)
        #expect(try await client.runJournal().started)
        #expect(try await client.journalSettings().retentionDays == 365)
        #expect(try await client.updateJournalSettings(JournalSettings(retentionDays: 90)).retentionDays == 365)
        #expect(try await client.journalPostcard(date: "2026-12-01") == Data([0x89, 0x50, 0x4E, 0x47, 1]))
        #expect(try await client.journalPostcard(date: "2026-11-30") == nil)  // 404: none yet
        let requests = await transport.requests
        #expect(requests.map { "\($0.method) \($0.url.absoluteString)" } == [
            "GET http://192.168.1.10:8000/journal?days=7",
            "POST http://192.168.1.10:8000/journal/run",
            "GET http://192.168.1.10:8000/journal/settings",
            "POST http://192.168.1.10:8000/journal/settings",
            "GET http://192.168.1.10:8000/journal/2026-12-01/postcard",
            "GET http://192.168.1.10:8000/journal/2026-11-30/postcard",
        ])
        #expect(requests.allSatisfy { $0.headers["X-API-Key"] == "k" })
        #expect(requests[3].body == Data(#"{"retention_days":90}"#.utf8))
    }

    @Test func postcardThatIsNotAPNGIsIgnored() async throws {
        let transport = JournalTransport(postcard: Data("<html>".utf8))
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "k", transport: transport)
        #expect(try await client.journalPostcard(date: "2026-12-01") == nil)
    }
}

private actor JournalTransport: HTTPTransport {
    private(set) var requests: [HTTPRequest] = []
    let postcard: Data

    init(postcard: Data = Data([0x89, 0x50, 0x4E, 0x47, 1])) { self.postcard = postcard }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        requests.append(request)
        let path = request.url.path
        if path.hasSuffix("/postcard") {
            return path.contains("2026-12-01") ? HTTPResponse(status: 200, headers: [:], body: postcard)
                                               : HTTPResponse(status: 404, headers: [:], body: Data(#"{"error":"no_postcard"}"#.utf8))
        }
        let name = path.hasSuffix("/settings") ? "journal_settings.json" : path.hasSuffix("/run") ? "journal_run_response.json" : "journal_list.json"
        return HTTPResponse(status: 200, headers: [:], body: try fixture(name))
    }
}
