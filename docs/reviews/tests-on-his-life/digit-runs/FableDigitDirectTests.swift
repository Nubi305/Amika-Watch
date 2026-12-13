import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core: every line of gen_digits.py's cases (his lines, stored rows, her replies) given straight to
/// the rules a trap in recall care's number reader would otherwise hide, and to the readers a whole turn does not
/// reach. "<n>\t<reader>" is written to <out>.at before each call; run_swift_digits.sh restarts past a trap
/// (filter FableDigitDirect). AMIKA_DD_DIR holds cases.json; AMIKA_DD_OUT is written there.
@Suite("Fable: digit runs, readers called directly", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_DD_DIR"] != nil))
struct FableDigitDirectTests {
    struct Before: Decodable { let his: String, reply: String }
    struct Case: Decodable { let id: String, his: String, reply: String, before: [Before], held: [String] }

    @Test func everyLine() async throws {
        let env = ProcessInfo.processInfo.environment
        let dir = URL(fileURLWithPath: env["AMIKA_DD_DIR"]!), out = dir.appendingPathComponent(env["AMIKA_DD_OUT"] ?? "direct.txt")
        let at = out.appendingPathExtension("at"), trapped = out.appendingPathExtension("trapped")
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: dir.appendingPathComponent("cases.json")))
        var lines: [String] = []; var seen = Set<String>()
        for c in cases { for l in [c.his, c.reply] + c.held + c.before.map(\.his) where seen.insert(l).inserted { lines.append(l) } }
        var skip = Set<String>()
        for l in ((try? String(contentsOf: trapped, encoding: .utf8)) ?? "").split(separator: "\n") { skip.insert(String(l)) }
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("fabledd-\(UUID().uuidString).sqlite3")
        let store = try MemoryStore(path: path, clock: { 1_796_320_800 }, zone: TimeZone(identifier: "UTC")!)
        defer { try? FileManager.default.removeItem(at: path) }
        let now = BrainClock(year: 2026, month: 12, day: 3, hour: 18)
        var calls = 0
        func run(_ n: Int, _ reader: String, _ work: () throws -> Void) rethrows {
            let key = "\(n)\t\(reader)"
            if skip.contains(key) { return }
            try? key.write(to: at, atomically: false, encoding: .utf8)
            try work(); calls += 1
        }
        for (n, l) in lines.enumerated() {
            let seg = [BrainSegment(l, "casual_neutral")]
            run(n, "crisis backstop phrases") { _ = CrisisBackstop.matches(l); _ = CrisisBackstop.normalise(l) }
            run(n, "crisis screen phrase flag") { _ = CrisisScreen.phraseFlag(l, previous: nil); _ = CrisisScreen.phraseFlag("I'm worn out.", previous: l); _ = CrisisScreen.phraseFlag(l, previous: l) }
            run(n, "crisis care repair") { _ = BrainCrisisCare.repair(seg) }
            run(n, "honesty (phone)") { _ = Honesty.asks(l, earlier: [l]); _ = Honesty.plays(l, earlier: [l]); _ = Honesty.said(l, to: l, earlier: [l]); _ = Honesty.said(l, to: "are you real?", crisis: true) }
            run(n, "honesty (brain)") { _ = BrainHonesty.repair(seg, question: l); _ = BrainHonesty.backstop(seg) }
            run(n, "lite clip") { _ = LiteBudget.clip(l) }
            run(n, "day care") { _ = BrainDayCare.asksHer(l); _ = BrainDayCare.greeting(for: l, at: now); _ = BrainDayCare.repair(seg, day: [], hisWords: [l]) }
            run(n, "story care") { _ = BrainStoryCare.asksHisLife(l); _ = BrainStoryCare.asksHisInbox(l); _ = BrainStoryCare.repair(seg, his: l, words: []) }
            run(n, "recall care, not the number reader") { _ = BrainRecallCare.asks(l); _ = BrainRecallCare.asksWide(l); _ = BrainRecallCare.people([l]); _ = BrainRecallCare.knownNames([l]) }
            try run(n, "memory: learn from his line") { _ = try store.learnFrom(l, at: 1_796_320_800) }
            run(n, "memory: learn call") {
                _ = MemoryLearnCall.prompt(userText: l, replyText: l, now: Date(timeIntervalSince1970: 1_796_320_800), zone: TimeZone(identifier: "UTC")!)
                let quoted = String(data: try! JSONEncoder().encode([l]), encoding: .utf8)!
                let digits = l.filter(\.isNumber)
                for raw in [quoted, "{\"facts\": \(quoted)}", "[\(digits.isEmpty ? "1" : digits)]", "{\"facts\": [\(digits.isEmpty ? "1" : digits).5, 1e\(digits.prefix(6))]}", l] {
                    for f in MemoryLearnCall.parse(raw) { _ = MemoryLearnCall.empty(f); _ = MemoryLearnCall.aboutHim(f, said: l) }
                    _ = MemoryLearnCall.parseChecked(raw)
                }
                _ = MemoryLearnCall.aboutHim(l, said: l)
            }
        }
        _ = try store.facts(); _ = try store.recall("How much did I pay for the bike?"); _ = try store.recall(lines.last ?? "")
        try "lines \(lines.count) calls \(calls) skipped \(skip.count)\n".write(to: out, atomically: true, encoding: .utf8)
        try? FileManager.default.removeItem(at: at)
    }
}
