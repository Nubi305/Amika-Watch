import Foundation
import Testing
@testable import AmikaCore

/// Round 4's seam: a ranker set on the store fills the second heading; what it offers stays unless ticked (D-422).
/// Every line here is made up.
@Suite("The second heading's ranker seam")
struct NearSeamTests {
    typealias T = MemoryStoreForgetTests

    /// Offers one fixed row, whatever the text: stands in for a ranker by meaning.
    struct Fixed: MemoryNearRanking {
        let id: String
        func near(_ text: String, among rows: [MemoryNearRow], limit: Int) -> [MemoryNearHit] {
            rows.contains { $0.id == id } ? [MemoryNearHit(id: id, closeness: 0.9)] : []
        }
    }

    @Test("A ranker set on the store fills the second heading; unticked it stays, ticked it goes")
    func seam() throws {
        let store = try T.store(T.Clock(T.noon))
        try T.say(store, "c1", T.cello, at: T.noon - 600)
        try store.addTurn(turnId: "far", userText: "The strings on the old instrument hum at night.", replyText: "Mm.",
                          replyRaw: "Mm.", at: T.noon - 300)
        let key = try #require(try store.facts().first { $0.text.contains(T.needle) }?.key)
        store.nearRanker = Fixed(id: "turn:far")
        let plan = try #require(try store.forgetPlan(key: key))
        #expect(plan.maybe.map(\.id) == ["turn:far"])
        #expect(plan.maybe.first?.score == 0.9)
        guard case .forgotten(let gone) = try store.forget(key: key, shown: plan) else { Issue.record("changed"); return }
        #expect(try store.read("SELECT 1 FROM turns WHERE turn_id = 'far'").count == 1, "an unticked row was removed")
        try store.restore(gone)
        let again = try #require(try store.forgetPlan(key: key))
        guard case .forgotten = try store.forget(key: key, shown: again, also: ["turn:far"]) else { Issue.record("changed"); return }
        #expect(try store.read("SELECT 1 FROM turns WHERE turn_id = 'far'").isEmpty, "a ticked row stayed")
    }
}

@Suite("The plan off the main actor")
struct MemoryPlanLoadTests {
    final class Box: @unchecked Sendable { let lock = NSLock(); var value: Int?; var at: Double = 0 }

    @Test("With a slow store, the call returns within 100 ms; the plan arrives after, on the main actor")
    @MainActor func slowStore() async throws {
        let box = Box()
        let started = Date()
        MemoryPlanLoad.start({ () -> Int in
            Thread.sleep(forTimeInterval: 0.4)  // an injected slow store: the plan takes 400 ms
            return 7
        }, done: { v in box.lock.withLock { box.value = v; box.at = Date().timeIntervalSince(started) } })
        let returned = Date().timeIntervalSince(started)
        #expect(returned < 0.1, "the sheet would wait \(returned) s")
        for _ in 0..<300 where box.lock.withLock({ box.value }) == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(box.lock.withLock { box.value } == 7)
        #expect(box.lock.withLock { box.at } >= 0.4)
    }

    @Test("Delete All while a plan is worked out off the main actor: no stem of his words is kept after it")
    @MainActor func emptiedWhileLoading() async throws {
        let box = Box()
        MemoryPlanLoad.start({ () -> Int in
            MemoryRules.forgetCachedText()  // Delete All lands while the plan is worked out
            _ = MemoryRules.stem("quillowmarsh")  // a made-up word of his, stemmed after it
            return 1
        }, done: { v in box.lock.withLock { box.value = v } })
        for _ in 0..<300 where box.lock.withLock({ box.value }) == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(box.lock.withLock { box.value } == 1)
        #expect(!MemoryRules.cacheHolds("quillowmarsh"), "a stem made after Delete All was kept")
    }
}
