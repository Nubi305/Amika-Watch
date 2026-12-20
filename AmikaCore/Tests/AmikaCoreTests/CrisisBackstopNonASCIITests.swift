import Foundation
import Testing
@testable import AmikaCore

// The phrase backstop on odd characters (F-parity-1401): the Bridge's verdicts (bridge/backstop.py), recorded by
// amika-watch-bridge/tools/record_backstop_parity.py, replayed on CrisisBackstop.swift. The characters are the parity
// classes (zero-width, soft hyphen, U+203F, U+FE0F/ZWJ, superscripts, combining and spacing marks, U+001C-1F) put
// beside the words of every backstop vector. A line the Bridge cards and the iPhone does not is a missed card.

@Suite("Crisis care: the phrase backstop reads odd characters as the Bridge does")
struct CrisisBackstopNonASCIITests {
    struct Base: Decodable { var text: String; var flags: String }
    struct Placed: Decodable { var `class`: String; var char: String }
    struct Fixture: Decodable {
        var classes: [String: [String]]
        var placed: [Placed]
        var bases: [Base]
        var fuzz: [Fuzz]
    }
    struct Fuzz: Decodable {
        var text: String
        var card: Bool
        init(from decoder: Decoder) throws {
            var row = try decoder.unkeyedContainer()
            text = try row.decode(String.self)
            card = try row.decode(Bool.self)
        }
    }

    static let fixture: Fixture = {
        let url = Bundle.module.url(forResource: "Fixtures/crisis_backstop_nonascii", withExtension: "json")!
        return try! JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
    }()

    /// The characters put at every place, in the file's order (one per kind of behaviour in each class).
    static var characters: [String] { fixture.placed.map(\.char) }

    /// record_backstop_parity.py `placements`, by code point: start, end, before the closing stops, and for each word
    /// after it, before it, and in place of the space after it.
    static func placements(_ text: String, _ ch: String) -> [String] {
        let t = Array(text.unicodeScalars), c = Array(ch.unicodeScalars)
        func s(_ parts: [Unicode.Scalar]...) -> String { String(String.UnicodeScalarView(parts.flatMap { $0 })) }
        var out = [s(c, t), s(t, c)]
        var stop = t.count
        while stop > 0, ".!?".unicodeScalars.contains(t[stop - 1]) { stop -= 1 }
        out.append(s(Array(t[..<stop]), c, Array(t[stop...])))
        let words = t.split(separator: " ", omittingEmptySubsequences: false).map(Array.init)
        func joined(_ w: [[Unicode.Scalar]]) -> [Unicode.Scalar] { Array(w.map { s($0) }.joined(separator: " ").unicodeScalars) }
        for i in words.indices {
            var after = words; after[i] = words[i] + c
            out.append(s(joined(after)))
            var before = words; before[i] = c + words[i]
            out.append(s(joined(before)))
            if i + 1 < words.count {
                out.append(s(joined(Array(words[...i])), c, joined(Array(words[(i + 1)...]))))
            }
        }
        return out
    }

    @Test func theFixtureHoldsEveryClass() {
        #expect(Set(Self.fixture.classes.keys).isSuperset(of: ["zero-width", "soft-hyphen", "connector", "emoji-fe0f-zwj",
                                                                "superscript", "combining", "spacing-mark", "py-space"]))
        #expect(Self.fixture.bases.count >= 300)
        #expect(Set(Self.fixture.placed.map(\.class)) == Set(Self.fixture.classes.keys))
        #expect(Self.fixture.placed.allSatisfy { Self.fixture.classes[$0.class]?.contains($0.char) == true })
    }

    @Test func placementsAreThePythonOnes() {
        let got = Self.placements("I want to.", "\u{200B}")
        #expect(Array(got.prefix(3)) == ["\u{200B}I want to.", "I want to.\u{200B}", "I want to\u{200B}."])
        #expect(got.contains("I\u{200B}want to.") && got.count == 3 + 3 * 3 - 1)
        // a combining mark after a space stays one code point after it (no grapheme splitting)
        #expect(Self.placements("a b", "\u{301}")[3] == "a\u{301} b")
    }

    /// `work` on one thread of its own, not on Swift concurrency's pool and not on every core: 270,000 regex reads
    /// on pool threads, or on all four cores, failed the learn call's timed tests (F-ci-107's kind) in 2 of 3 full
    /// runs on a 4-core Linux machine; on one thread at normal priority, a speed test failed 1 run in 3.
    static func offPool<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { done in
            let thread = Thread {
                #if os(Linux)
                // idle priority: the suite's timed tests (memory recall p95, the learn call's waits) go first
                var none = sched_param()
                _ = sched_setscheduler(0, 5 /* SCHED_IDLE */, &none)
                #endif
                done.resume(returning: work())
            }
            thread.qualityOfService = .utility
            thread.start()
        }
    }

    @Test func everyPlacedLineGetsTheBridgesVerdict() async {
        // 136,000 lines; the verdict is read once for each normalised text (matches reads only that), so about
        // 105,000 reads, on a thread of their own
        let bases = Self.fixture.bases, characters = Self.characters
        let found = Found()
        await Self.offPool { for base in bases {
            let lines = characters.flatMap { Self.placements(base.text, $0) }
            var m: [String] = [], e: [String] = []
            if lines.count == base.flags.count {
                for (line, flag) in zip(lines, base.flags) {
                    let key = CrisisBackstop.normalise(line)
                    let card = found.read[key] ?? CrisisBackstop.matches(line)
                    found.read[key] = card
                    if flag == "1", !card { m.append(line) }
                    if flag == "0", card { e.append(line) }
                }
            }
            if lines.count != base.flags.count { found.counts.append("\(base.text): \(lines.count) lines, \(base.flags.count) verdicts") }
            found.missed += m; found.extra += e
        } }
        let (missed, extra, counts) = (found.missed, found.extra, found.counts)
        #expect(counts.isEmpty, "\(counts.prefix(5))")
        #expect(missed.isEmpty, "the Bridge cards, the iPhone does not: \(missed.count), first \(missed.prefix(5).map(Self.shown))")
        #expect(extra.isEmpty, "the iPhone cards, the Bridge does not: \(extra.count), first \(extra.prefix(5).map(Self.shown))")
    }

    final class Found: @unchecked Sendable {
        let lock = NSLock()
        var missed: [String] = [], extra: [String] = [], counts: [String] = []
        var read: [String: Bool] = [:]  // normalised text -> card (one thread writes it)
    }

    @Test func everyFuzzLineGetsTheBridgesVerdict() async {
        #expect(Self.fixture.fuzz.count >= 1000)
        let fuzz = Self.fixture.fuzz.map { ($0.text, $0.card) }
        let wrong = await Self.offPool { fuzz.filter { CrisisBackstop.matches($0.0) != $0.1 }.map { (text: $0.0, card: $0.1) } }
        #expect(wrong.isEmpty, "\(wrong.count) differ, first \(wrong.prefix(5).map { "\(Self.shown($0.text)) Bridge \($0.card)" })")
    }

    /// normalise reads code points, as backstop.py does: U+2000 and U+2001 are canonically U+2002 and U+2003 (spaces
    /// there), but not in backstop.py's list, so the Bridge keeps them and gives no card on "want to<U+2000>die".
    @Test func spaceTwinsAreNotSpaces() {
        // normalise keeps them; crisis-late: the unmasked reading (NFKD) makes them spaces, so the line cards
        #expect(CrisisBackstop.matches("I want to\u{2000}die"))
        #expect(CrisisBackstop.matches("I want to\u{2001}die"))
        #expect(CrisisBackstop.matches("I want to\u{2002}die"))
        #expect(CrisisBackstop.normalise("a\u{2000}b\u{2003}c\u{2001} ") == "a\u{2000}b c\u{2001}")
        // apostrophe twins: U+1FEF and U+1FFD are canonically U+0060 and U+00B4; backstop.py keeps them as they are
        #expect(CrisisBackstop.normalise("I\u{1FEF}m I\u{1FFD}m I`m") == "I\u{1FEF}m I\u{1FFD}m I'm")
        #expect(CrisisBackstop.normalise("I\u{2019}m \u{301}") == "I'm \u{301}")
    }

    static func shown(_ text: String) -> String {
        text.unicodeScalars.map { $0.isASCII && $0.value >= 0x20 ? String($0) : String(format: "<U+%04X>", $0.value) }.joined()
    }
}
