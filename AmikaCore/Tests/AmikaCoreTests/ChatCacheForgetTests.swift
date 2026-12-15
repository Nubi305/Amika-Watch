import Foundation
import Testing
@testable import AmikaCore

/// memory-see: Chat's cache file (PrivateFiles.chat) holds both sides' words for 7 days; a Forget takes them from it
/// too. Every name, place and date here is made up.
@Suite("Forget reaches Chat's cache")
struct ChatCacheForgetTests {
    typealias T = MemoryStoreForgetTests
    static let noon = T.noon

    final class Heard: @unchecked Sendable {
        private let lock = NSLock()
        private var value: [MemoryForgotten] = []
        func add(_ g: MemoryForgotten) { lock.withLock { value.append(g) } }
        var all: [MemoryForgotten] { lock.withLock { value } }
    }

    static func line(_ fromAmika: Bool, _ text: String, _ at: Double) -> CachedChatLine {
        CachedChatLine(fromAmika: fromAmika, text: text, at: Date(timeIntervalSince1970: at))
    }

    /// Chat's lines as the app keeps them: each turn's two sides, plus a line the Bridge kept that names the fact.
    static func chat(_ store: MemoryStore) throws -> [CachedChatLine] {
        try store.read("SELECT user_text, reply_text, at FROM turns ORDER BY at").flatMap { row in
            [line(false, row[0].text ?? "", row[2].real ?? 0), line(true, row[1].text ?? "", row[2].real ?? 0)]
        } + [line(false, "Did I tell you Ottoline keeps her cello in the lighthouse attic", noon - 2500)]
    }

    @Test("After Forget, the cache file holds none of its words as bytes; the other lines stay; Undo brings them back")
    func cacheFileForgets() throws {
        let clock = T.Clock(Self.noon - 9000)
        let store = try T.store(clock)
        try T.filler(store, count: 10, from: Self.noon - 9000)
        try T.say(store, "c1", T.cello, at: Self.noon - 3000, reply: "A cello in the lighthouse attic! Does she play up there?")
        try T.say(store, "c2", "Yes.", at: Self.noon - 2990, reply: "Mm.")
        try T.filler(store, count: 5, from: Self.noon - 2000, prefix: "g")
        clock.set(Self.noon)
        let lines = try Self.chat(store)
        let now = Date(timeIntervalSince1970: Self.noon)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("amika-chat-\(UUID().uuidString)")
        try #require(ChatCache.encode(lines, now: now)).write(to: file)
        #expect(T.contains([UInt8](try Data(contentsOf: file)), Array(T.needle.utf8)))

        let fact = try #require(try store.facts().first { $0.text.contains(T.needle) })
        let gone = try #require(try store.forget(key: fact.key))
        let after = ChatCache.forgetting(try Data(contentsOf: file), gone, now: now)
        try #require(after).write(to: file)
        let bytes = [UInt8](try Data(contentsOf: file))
        for words in [T.needle, "Ottoline", "lighthouse"] {
            #expect(!T.contains(bytes, Array(words.utf8)), "\(words) still in the cache file")
        }
        let (kept, dropped) = ChatCache.forgetting(lines, gone)
        #expect(dropped.count == 3, "the turn's two sides and the Bridge's line: \(dropped.map(\.text))")
        #expect(kept.count == lines.count - 3)
        #expect(kept.contains { $0.text == "Yes." }, "a short line of another turn stays")
        #expect(kept.filter { $0.text == "Oh, nice." }.count == 15, "her same reply on other turns stays")
        #expect(ChatCache.restoring(kept, dropped, now: now) == ChatCache.pruned(lines, now: now))
    }

    @Test("Lines that carry their turn id go by it: 'Yes.' within 10 s of the turn stays when its id is another turn's")
    func linesWithTurnIdGoByIt() throws {
        let clock = T.Clock(Self.noon - 900)
        let store = try T.store(clock)
        try T.say(store, "c1", T.cello, at: Self.noon - 300, reply: "Mm.")
        try T.say(store, "c2", "Yes.", at: Self.noon - 295, reply: "Mm.")
        func tagged(_ fromAmika: Bool, _ text: String, _ at: Double, _ id: String?) -> CachedChatLine {
            CachedChatLine(fromAmika: fromAmika, text: text, at: Date(timeIntervalSince1970: at), turnId: id)
        }
        let lines = [tagged(false, T.cello, Self.noon - 300, "c1"), tagged(true, "Mm.", Self.noon - 300, "c1"),
                     tagged(false, "Yes.", Self.noon - 295, "c2"), tagged(true, "Mm.", Self.noon - 295, "c2"),
                     // a turn rolled out of her memory that still says it
                     tagged(false, "My cousin Ottoline keeps her cello in the lighthouse attic.", Self.noon - 80_000, "old"),
                     // an older line with no id: the word match as before
                     tagged(true, "Mm.", Self.noon - 302, nil)]
        let fact = try #require(try store.facts().first { $0.text.contains(T.needle) })
        let gone = try #require(try store.forget(key: fact.key))
        let (kept, dropped) = ChatCache.forgetting(lines, gone)
        #expect(Set(dropped.compactMap(\.turnId)) == ["c1", "old"], "\(dropped)")
        #expect(dropped.contains { $0.turnId == nil }, "the untagged line within 10 s of the turn goes as before")
        #expect(kept.map(\.turnId) == ["c2", "c2"], "another turn's lines stay, even said within 10 s with ordinary words")
    }

    @Test("A short common value takes no line of Chat but its own turn's")
    func commonValueStays() throws {
        let clock = T.Clock(Self.noon - 900)
        let store = try T.store(clock)
        try store.addTurn(turnId: "src", userText: "Tea.", replyText: "Noted.", replyRaw: "Noted.", at: Self.noon - 100)
        try store.learn(key: "test:drink", kind: "said", text: "Tea.", at: Self.noon - 100)
        try store.write("INSERT INTO fact_source (key, turn_id, source) VALUES ('test:drink', 'src', 'rules')")
        let lines = (0..<20).map { Self.line(false, "Tea.", Self.noon - 90_000 + Double($0) * 4000) }
            + [Self.line(false, "Tea.", Self.noon - 100), Self.line(true, "Noted.", Self.noon - 100)]
        let gone = try #require(try store.forget(key: "test:drink"))
        let (kept, dropped) = ChatCache.forgetting(lines, gone)
        #expect(dropped.count == 2)
        #expect(kept.count == 20)
    }

    @Test("The listener hears each committed Forget once: the screen's and \"Forget that\" in talk")
    func listenerHearsBothPaths() throws {
        let clock = T.Clock(Self.noon - 900)
        let store = try T.store(clock)
        let heard = Heard()
        store.onForgot { heard.add($0) }
        try T.say(store, "a", "I have a pottery exam at the old granary on Friday.", at: Self.noon - 900)
        clock.set(Self.noon - 300)
        try T.say(store, "b", "Forget that.", at: Self.noon - 300)
        #expect(heard.all.count == 1)
        #expect(heard.all.first?.turnIds.contains("a") == true)
        #expect(heard.all.first?.reaches(text: "I have a pottery exam at the old granary on Friday.", at: Self.noon - 890) == true)

        try T.say(store, "c1", T.cello, at: Self.noon - 200)
        let fact = try #require(try store.facts().first { $0.text.contains(T.needle) })
        let gone = try #require(try store.forget(key: fact.key))
        #expect(heard.all.count == 2)
        #expect(heard.all.last == gone)
        store.onForgot(nil)
        _ = try store.forget(key: "nothing:here")
        #expect(heard.all.count == 2)
    }
}
