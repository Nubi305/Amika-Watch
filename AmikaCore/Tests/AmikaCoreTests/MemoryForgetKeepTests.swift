import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

/// memory-see with Keep her memory (phone-memory's export and import): the new tables travel with the file, and a
/// fact forgotten after an export does not come back when that older file is imported. Every line is made up.
@Suite("Forget and Keep her memory")
struct MemoryForgetKeepTests {
    typealias T = MemoryStoreForgetTests
    static let sealer = CryptoMemorySealer()
    static let phrase = MemoryExportTests.phrase
    static let quick = MemoryExportTests.quick

    @Test("Sources and flagged turns travel with the file; a fact forgotten since the export stays forgotten")
    func forgottenStaysForgotten() throws {
        let clock = T.Clock(T.noon - 9000)
        let store = try T.store(clock)
        try T.filler(store, count: 5, from: T.noon - 9000)
        try T.say(store, "c1", T.cello, at: T.noon - 3000)
        try T.say(store, "k1", "I keep bees on the roof of the old Brindle mill.", at: T.noon - 2500)
        try store.markFlagged(turnId: "f2")
        clock.set(T.noon)
        let older = try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)

        let cello = try #require(try store.facts().first { $0.text.contains(T.needle) })
        _ = try #require(try store.forget(key: cello.key))
        let before = try store.sourceTurns(ofKey: try #require(try store.facts().first { $0.text.contains("bees") }).key)

        try store.importMemory(older, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        #expect(try store.facts().allSatisfy { !$0.text.lowercased().contains("lighthouse") }, "the forgotten fact came back")
        #expect(try store.read("SELECT 1 FROM turns WHERE turn_id = 'c1'").isEmpty, "the forgotten turn came back")
        #expect(try T.allRows(store).allSatisfy { !$0.lowercased().contains("lighthouse") })
        #expect(try T.onDisk(store, "lighthouse").isEmpty)
        let bees = try #require(try store.facts().first { $0.text.contains("bees") })
        #expect(try store.sourceTurns(ofKey: bees.key) == before, "a kept fact's source came with the file")
        #expect(try store.flaggedTurns().contains("f2"), "the flagged turn came with the file")
        #expect(store.wasForgotten(turnId: "c1"))
        #expect(try store.read("SELECT COUNT(*) FROM turns WHERE turn_id LIKE 'f%'")[0][0].int == 5)
    }

    @Test("Into a fresh memory, the file's own forgotten marks hold, and the sweep leaves her files alone")
    func freshImportAndSweep() throws {
        let clock = T.Clock(T.noon - 3000)
        let store = try T.store(clock)
        try T.say(store, "c1", T.cello, at: T.noon - 3000)
        try T.say(store, "k1", "I keep bees on the roof of the old Brindle mill.", at: T.noon - 2500)
        let cello = try #require(try store.facts().first { $0.text.contains(T.needle) })
        _ = try #require(try store.forget(key: cello.key))
        let file = try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        let fresh = try T.store(T.Clock(T.noon))
        try fresh.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer)
        #expect(fresh.wasForgotten(turnId: "c1"))
        #expect(try fresh.facts().contains { $0.text.contains("bees") })
        MemoryStore.sweepSnapshots(beside: store.path)
        #expect(FileManager.default.fileExists(atPath: store.path.path))
        #expect(try store.facts().contains { $0.text.contains("bees") }, "the sweep took nothing of hers")
    }
}
