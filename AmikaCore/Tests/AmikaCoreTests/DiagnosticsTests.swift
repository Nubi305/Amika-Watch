import Foundation
import Testing
@testable import AmikaCore

@Suite("Crash and hang diagnostics kept on the iPhone (task device-truth)")
struct DiagnosticsTests {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    static func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/metrickit/\(name)", withExtension: "json"))
        return try Data(contentsOf: url)
    }

    static func tempStore(limit: Int = 30) -> DiagnosticStore {
        DiagnosticStore(directory: FileManager.default.temporaryDirectory
            .appendingPathComponent("amika-diag-\(UUID().uuidString)"), limit: limit)
    }

    static let received = Date(timeIntervalSince1970: 1_796_380_000)  // 2026-12-04, made up

    @Test func aCrashAndAHangReadInPlainWords() throws {
        let entries = try DiagnosticPayloadReader.entries(from: Self.fixture("crash_and_hang"), receivedAt: Self.received)
        #expect(entries.map(\.kind) == [.crash, .hang])
        let crash = entries[0]
        #expect(crash.version == "1.5 (42)")
        #expect(crash.os == "iPhone OS 27.0 (24A000)")
        #expect(crash.detail == "bad memory access (SIGSEGV)")
        #expect(entries[1].detail == "for 3.5 s")
    }

    @Test func launchCPUAndDiskWritesRead() throws {
        let entries = try DiagnosticPayloadReader.entries(from: Self.fixture("launch_cpu_disk"), receivedAt: Self.received)
        #expect(entries.map(\.kind) == [.launch, .cpu, .diskWrites])
        #expect(entries[0].detail == "took 2.5 s")
        #expect(entries[1].detail == "CPU busy 90 s")
        #expect(entries[2].detail == "wrote 2,147 MB")
        #expect(entries.allSatisfy { $0.version == "1.5 (43)" })
    }

    @Test func anObjectiveCExceptionAndTheWatchdogAreNamed() throws {
        let entries = try DiagnosticPayloadReader.entries(from: Self.fixture("objc_and_watchdog"), receivedAt: Self.received)
        #expect(entries.count == 2)
        #expect(entries[0].detail == "it stopped itself (abort) (SIGABRT); NSInvalidArgumentException")
        #expect(entries[1].detail == "the system ended it (SIGKILL); it did not answer in time (watchdog)")
        // The exception's message is not in the plain words (it may carry text): only its name.
        #expect(!entries[0].detail.contains("made-up"))
    }

    @Test func missingFieldsStillShow() throws {
        let json = Data(#"{"crashDiagnostics":[{}],"hangDiagnostics":[{"diagnosticMetaData":{"hangDuration":"soon"}}]}"#.utf8)
        let entries = try DiagnosticPayloadReader.entries(from: json, receivedAt: Self.received)
        #expect(entries.map(\.detail) == ["cause not given", "for an unknown time"])
        #expect(entries[0].version == "Unknown version")
        #expect(throws: DiagnosticPayloadReader.NotAPayload.self) {
            try DiagnosticPayloadReader.entries(from: Data("[1,2]".utf8), receivedAt: Self.received)
        }
    }

    @Test func durationsWithUnits() {
        #expect(DiagnosticPayloadReader.seconds("20 sec") == 20)
        #expect(DiagnosticPayloadReader.seconds("1,500 ms") == 1.5)
        #expect(DiagnosticPayloadReader.seconds("2 min") == 120)
        #expect(DiagnosticPayloadReader.seconds(NSNumber(value: 4)) == 4)
        #expect(DiagnosticPayloadReader.seconds("3 parsecs") == nil)
        #expect(DiagnosticPayloadReader.seconds(nil) == nil)
    }

    @Test func savedPayloadsComeBackNewestFirstWithTheirDate() throws {
        let store = Self.tempStore()
        defer { store.deleteAll() }
        try store.save(Self.fixture("crash_and_hang"), receivedAt: Self.received)
        try store.save(Self.fixture("launch_cpu_disk"), receivedAt: Self.received.addingTimeInterval(3600))
        let entries = store.entries()
        #expect(entries.map(\.kind) == [.launch, .cpu, .diskWrites, .crash, .hang])
        #expect(entries.last?.receivedAt == Self.received)
        #expect(Set(entries.map(\.id)).count == entries.count)
        // The file is the payload as it came, named by the UTC time it arrived.
        #expect(store.files().map(\.lastPathComponent).first == "diagnostic-20261204-102640-000.json")
        #expect(try Data(contentsOf: store.files()[0]) == Self.fixture("crash_and_hang"))
    }

    @Test func twoPayloadsInTheSameSecondKeepBoth() throws {
        let store = Self.tempStore()
        defer { store.deleteAll() }
        try store.save(Self.fixture("crash_and_hang"), receivedAt: Self.received)
        try store.save(Self.fixture("crash_and_hang"), receivedAt: Self.received)
        #expect(store.files().count == 2)
    }

    @Test func anEmptyPayloadIsNotSavedAndTheOldestGoPastTheLimit() throws {
        let store = Self.tempStore(limit: 2)
        defer { store.deleteAll() }
        #expect(try store.save(Data("{}".utf8), receivedAt: Self.received).isEmpty)
        #expect(store.files().isEmpty)
        for hour in 0..<4 {
            try store.save(Self.fixture("crash_and_hang"), receivedAt: Self.received.addingTimeInterval(Double(hour) * 3600))
        }
        #expect(store.files().count == 2)
        #expect(store.entries().last?.receivedAt == Self.received.addingTimeInterval(2 * 3600))
    }

    @Test func deleteAllClearsEverything() throws {
        let store = Self.tempStore()
        try store.save(Self.fixture("crash_and_hang"), receivedAt: Self.received)
        #expect(!store.entries().isEmpty)
        store.deleteAll()
        #expect(store.files().isEmpty)
        #expect(store.entries().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: store.directory.path))
        store.deleteAll()  // twice is harmless
        #expect(DiagnosticsText.rows(store.entries(), now: Self.received) == [DebugRow(title: "Diagnostics", value: DiagnosticsText.none)])
    }

    @Test func debugRowsAreNumberedAndCapped() throws {
        let store = Self.tempStore()
        defer { store.deleteAll() }
        try store.save(Self.fixture("crash_and_hang"), receivedAt: Self.received)
        try store.save(Self.fixture("launch_cpu_disk"), receivedAt: Self.received)
        let rows = DiagnosticsText.rows(store.entries(), now: Self.received.addingTimeInterval(7200), limit: 3)
        #expect(rows.map(\.title) == ["1. Slow start", "2. Used too much CPU", "3. Wrote too much to storage", "More"])
        #expect(rows[0].value == "took 2.5 s. Version 1.5 (43), 2h ago")
        #expect(rows[3].value == "2 older - in Share")
        #expect(Set(rows.map(\.id)).count == rows.count)
        let fresh = DiagnosticsText.rows(store.entries(), now: Self.received)
        #expect(fresh[0].value.hasSuffix("just now"))
    }

    @Test func shareTextHoldsTheWordsAndTheRawPayloads() throws {
        let store = Self.tempStore()
        defer { store.deleteAll() }
        #expect(store.shareText(now: Self.received).contains(DiagnosticsText.none))
        try store.save(Self.fixture("crash_and_hang"), receivedAt: Self.received)
        let text = store.shareText(now: Self.received)
        #expect(text.contains("Crash: bad memory access (SIGSEGV). Version 1.5 (42), iPhone OS 27.0 (24A000), received 2026-12-04T10:26:40Z"))
        #expect(text.contains("== diagnostic-20261204-102640-000.json"))
        #expect(text.contains("\"callStackTree\""))
    }

    /// Nothing leaves the iPhone by itself: neither the store nor the app's MetricKit subscriber may hold a network
    /// call or a way to the Watch or the Bridge. Only the share sheet (ShareLink, the user's tap) sends a report.
    @Test func nothingIsSent() throws {
        let files = ["AmikaCore/Sources/AmikaCore/DeviceDiagnostics.swift", "AmikaPhone/Services/DeviceDiagnostics.swift"]
        let forbidden = ["URLSession", "URLRequest", "NWConnection", "Network.framework", "import Network", "WCSession",
                         "BridgeClient", "http://", "https://", "sendMessage", "transferUserInfo", "transferFile",
                         "NSUbiquitous", "CloudKit", "UIPasteboard"]
        for file in files {
            let text = try String(contentsOf: Self.repo.appendingPathComponent(file), encoding: .utf8)
            for word in forbidden { #expect(!text.contains(word), "\(file) holds \(word)") }
        }
    }
}
