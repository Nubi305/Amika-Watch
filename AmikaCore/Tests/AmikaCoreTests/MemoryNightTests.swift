import Foundation
import Testing
@testable import AmikaCore

/// memory-time (docs/briefs/memory-time.md): her nightly memory pass on the iPhone, as a BGProcessingTask asks for it,
/// and what Forget does after it. The pass's own rules are in the parity vectors (MemoryParityTests). Fixed clock
/// (R-024); every name and fact is made up (D-009). Not measured: its time and battery on a device.
@Suite("Her nightly memory pass: from 03:00, while charging, once a night")
struct MemoryNightTests {
    typealias Clock = MemoryStoreForgetTests.Clock
    static let noon = MemoryStoreForgetTests.noon

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = BrainMemoryStoreTests.zone
        return c
    }

    @Test("It asks iOS for the next 03:00, on external power, with no network")
    func request() {
        let noon = Date(timeIntervalSince1970: Self.noon)
        #expect(MemoryNight.earliest(after: noon, calendar: Self.calendar).timeIntervalSince1970 == Self.noon + 15 * 3600)
        let early = Date(timeIntervalSince1970: Self.noon - 10 * 3600)  // 02:00
        #expect(MemoryNight.earliest(after: early, calendar: Self.calendar).timeIntervalSince1970 == Self.noon - 9 * 3600)
        #expect(MemoryNight.requiresExternalPower && !MemoryNight.requiresNetworkConnectivity)
        #expect(MemoryNight.identifier == "amika-memory-night")
    }

    @Test("A second wake the same night does nothing; the next night runs again")
    func onceANight() throws {
        let clock = Clock(Self.noon)
        let store = try MemoryStoreForgetTests.store(clock)
        #expect(try store.nightlyAt() == nil)
        #expect(try MemoryNight.run(store, now: Self.noon) != nil)
        #expect(try store.nightlyAt() == Self.noon)
        #expect(try MemoryNight.run(store, now: Self.noon + 3600) == nil)
        #expect(try MemoryNight.run(store, now: Self.noon + MemoryNight.minGap) != nil)
        #expect(MemoryNight.due(lastRun: Self.noon, now: Self.noon - 60))  // a clock set back
    }

    @Test("The plist allows the task and background processing")
    func plist() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("AmikaPhone/Info.plist")
        let plist = try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        #expect((plist["BGTaskSchedulerPermittedIdentifiers"] as? [String] ?? []).contains(MemoryNight.identifier))
        #expect((plist["UIBackgroundModes"] as? [String] ?? []).contains("processing"))
    }

    @Test("Forget after the pass folded a copy into a fact: no row holds the copy's words")
    func forgetAfterMerge() throws {
        let clock = Clock(Self.noon)
        let store = try MemoryStoreForgetTests.store(clock)
        try MemoryStoreForgetTests.say(store, "c1", "I love sourdough bread from Quillmere.", at: Self.noon)
        _ = try store.learnInferred([.string("He loves sourdough bread from Quillmere.")], at: Self.noon + 60, turnId: "c1")
        #expect(try store.nightly(at: Self.noon + 120).merged == 1)
        let fact = try #require(try store.entries().first { $0.text.contains("Quillmere") })
        _ = try #require(try store.forget(key: fact.key))
        #expect(try MemoryStoreForgetTests.allRows(store).allSatisfy { !$0.contains("Quillmere") })
    }
}
