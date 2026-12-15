import Foundation
import Testing
@testable import AmikaCore

/// memory-see (the lead's inventory): the copies that wait for the Mac or the Bridge lose what a Forget took. Every
/// line is made up.
@Suite("Forget reaches the copies waiting for the Mac")
struct ForgetCopiesTests {
    typealias T = MemoryStoreForgetTests

    static func gone() throws -> (MemoryForgotten, Double) {
        let at = T.noon - 600
        let store = try T.store(T.Clock(at))
        try T.say(store, "c1", T.cello, at: at)
        let fact = try #require(try store.facts().first { $0.text.contains(T.needle) })
        return (try #require(try store.forget(key: fact.key)), at)
    }

    static func iso(_ t: Double) -> String { ISO8601.string(Date(timeIntervalSince1970: t), timeZone: BrainMemoryStoreTests.zone) }

    @Test("The outbox for the Mac, the Lite turns and the cached core facts lose it; the rest stays")
    func copiesForget() throws {
        let (gone, at) = try Self.gone()
        var outbox = PhoneTurnOutbox()
        let now = Date(timeIntervalSince1970: at + 60)
        outbox.append(PhoneTurn(turnId: "c1", sessionId: "s", user: T.cello, amika: "Oh, nice.", at: Self.iso(at)), now: now)
        outbox.append(PhoneTurn(turnId: "x", sessionId: "s", user: "Ottoline keeps her cello in the lighthouse attic, out of the damp.",
                                amika: "Lovely.", at: Self.iso(at + 30)), now: now)
        outbox.append(PhoneTurn(turnId: "y", sessionId: "s", user: "Tea, please.", amika: "Oh, nice.", at: Self.iso(at + 40)), now: now)
        #expect(outbox.forget(gone, now: now) == 2)
        #expect(outbox.pending.map(\.turnId) == ["y"])

        var lite = LiteHistory()
        lite.append(LiteTurn(sessionId: "s", user: T.cello, amika: "Oh, nice.", at: Self.iso(at)))
        lite.append(LiteTurn(sessionId: "s", user: "Tea, please.", amika: "Sure.", at: Self.iso(at + 40)))
        #expect(lite.forget(gone) == 1)
        #expect(lite.pending.map(\.user) == ["Tea, please."])

        var cache = PhoneMemoryCache()
        cache.update(from: BrainRecall(core: ["Lives in Brindle.", "Cousin Ottoline keeps a cello in the lighthouse attic."],
                                       source: "brain"), now: at)
        #expect(cache.forget { gone.reaches(text: $0, at: at) })
        #expect(cache.core == ["Lives in Brindle."])
        let bytes = [UInt8](try JSONEncoder().encode(outbox) + JSONEncoder().encode(lite) + JSONEncoder().encode(cache))
        #expect(!T.contains(bytes, Array("lighthouse".utf8)))
    }
}
