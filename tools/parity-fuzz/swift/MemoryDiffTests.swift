import XCTest
import Foundation
@testable import AmikaCore

/// Review harness (run by tools/parity-fuzz/run.sh, not part of the AmikaCore test target): runs the Swift port on the inputs gen.py ran memory.py / ollama.py on.
final class MemReviewDiffTests: XCTestCase {
    struct Case: Decodable {
        let fn: String; let args: [String]; let expected: [String]
        // set where the text holds code points the running Python has unassigned (gen.py `per_text`): for each set
        // of them taken out ("129769,129770"), the text without them and what Python gives on it
        let py_unassigned: [UInt32]?; let stripped: [String: Stripped]?
    }
    struct Stripped: Decodable {
        let text: String, expected: [String]
        init(from d: Decoder) throws { var c = try d.unkeyedContainer(); text = try c.decode(String.self); expected = try c.decode([String].self) }
    }
    struct Cases: Decodable { let unidata_version: String; let cases: [Case] }

    /// A difference from Python's older Unicode tables alone: some code points Python has unassigned are assigned in
    /// Swift's, and with exactly those taken out the two sides agree. Told by rule, no code point named (F-parity-1404).
    static func unicodeVersionOnly(_ c: Case) throws -> Bool {
        guard let points = c.py_unassigned, let sets = c.stripped else { return false }
        let known = points.filter { Unicode.Scalar($0).map { $0.properties.generalCategory != .unassigned } ?? false }
        guard !known.isEmpty, let pair = sets[known.map(String.init).joined(separator: ",")] else { return false }
        let alt = Case(fn: c.fn, args: [pair.text] + c.args.dropFirst(), expected: pair.expected, py_unassigned: nil, stripped: nil)
        return try run(alt) == pair.expected
    }

    static let dir = (ProcessInfo.processInfo.environment["PARITY_FUZZ_OUT"] ?? "/tmp/parity-fuzz") + "/"
    static let utc = TimeZone(identifier: "UTC")!
    static let said = MemoryDay(year: 2026, month: 11, day: 18)!

    static func S(_ b: Bool) -> String { b ? "True" : "False" }
    static func num(_ d: Double) -> String { "\(d)" }
    static func opt(_ s: String?) -> String { s ?? "<None>" }

    static func dump(_ store: MemoryStore) throws -> String {
        var lines = try store.facts().map { "F|\($0.key)|\($0.kind)|\($0.text)|\(num($0.at))|\(opt($0.eventOn))|\(opt($0.person))" }
        lines += try store.threads().map { "T|\($0.key)|\($0.text)|\(num($0.saidAt))|\(opt($0.eventOn))|\($0.state)|\(opt($0.askedAt.map(num)))|\(opt($0.settledAt.map(num)))" }
        lines += try store.history().map { "H|\($0.key)|\($0.kind)|\($0.text)|\(num($0.at))" }
        return lines.joined(separator: "\n")
    }

    final class Now: @unchecked Sendable { var t = 0.0 }

    static func scenario(_ opsJSON: String) throws -> [String] {
        let ops = try JSONSerialization.jsonObject(with: Data(opsJSON.utf8)) as! [[Any]]
        let folder = URL(fileURLWithPath: dir + "swtmp/" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let now = Now()
        let store = try MemoryStore(path: folder.appendingPathComponent("m.sqlite3"), clock: { now.t }, zone: utc)
        store.forgetsTranscript = false  // memory.py leaves other turns that say it in other words (docs/KNOWN_ISSUES.md)
        defer { store.close() }
        var out: [String] = []
        for op in ops {
            do {
                switch op[0] as! String {
                case "turn":
                    let at = (op[3] as! NSNumber).doubleValue
                    now.t = at
                    try store.addTurn(turnId: op[1] as! String, userText: op[2] as! String, replyText: "Okay.", replyRaw: "Okay.", at: at)
                    let n = try store.learnFrom(op[2] as! String, at: at)
                    out.append("n=\(n)\n" + (try dump(store)))
                case "inferred":
                    let at = (op[3] as! NSNumber).doubleValue
                    now.t = at
                    let n = try store.learnInferred((op[1] as! [String]).map(MemoryJSON.string), at: at, said: op[2] as? String)
                    out.append("n=\(n)\n" + (try dump(store)))
                case "recall":
                    now.t = (op[2] as! NSNumber).doubleValue
                    let r = try store.recall(op[1] as! String, skipRecent: op.count > 3 ? (op[3] as! NSNumber).intValue : 12)
                    out.append((["R"] + r.facts + ["M"] + r.moments + ["U", r.followUp]).joined(separator: "\n") + "\n" + (try dump(store)))
                default: out.append("?")
                }
            } catch {
                out.append("RAISES:Swift")
            }
        }
        return out
    }

    static func run(_ c: Case) throws -> [String] {
        let t = c.args[0]
        let R = MemoryRules.self
        switch c.fn {
        case "parse": return MemoryLearnCall.parse(t)
        case "prompt": return [MemoryLearnCall.prompt(userText: t, replyText: t, now: Date(timeIntervalSince1970: 1795080600), zone: utc)]
        case "oneLine": return [R.oneLine(t)]
        case "sentences": return R.sentences(t)
        case "words": return R.words(t).sorted()
        case "stems": return R.stems(t).sorted()
        case "keyFor": return [R.keyFor(t, "life")]
        case "eventDate": return [opt(R.eventDate(t, said: said)?.iso)]
        case "eventDay": return [opt(R.eventDay(t, said: said)?.iso)]
        case "factsFrom": return R.factsFrom(t).map { "\($0.key)|\($0.kind)|\($0.text)" }
        case "peopleFrom": return R.peopleFrom(t, known: ["nora": "sister"]).map { "\($0.name)|\($0.relation)" }
        case "chunksFrom": return R.chunksFrom(t)
        case "threadOf": return [R.threadOf(t, saidOn: said).map { opt($0.day?.iso) + "|" + $0.why.rawValue } ?? "<None>"]
        case "opensWithGreeting": return [S(R.opensWithGreeting(t))]
        case "followUpMoment": return [opt(R.followUpMoment(t)?.rawValue)]
        case "isDiet": return [S(R.isDiet(t))]
        case "dietRank": return ["\(R.dietRank(t))"]
        case "asksAboutFood": return [S(R.asksAboutFood(t))]
        case "values": return R.values(t).sorted()
        case "statements": return [R.statements(t)]
        case "statedName": return [R.statedName(t)]
        case "bare": return [R.bare(t)]
        case "unwrapped": return [R.unwrapped(t)]
        case "topic": return R.topic(t).sorted()
        case "feels": return [S(R.feels(t))]
        case "tokens": return ["\(R.tokens(t))"]
        case "unsaidA": return R.unsaid(t, said: "I work at Harbor Books with Nora on Friday, 12 people")
        case "unsaidB": return R.unsaid("He works at Harbor Books with Nora since March 12.", said: t)
        case "unsaidC": return R.unsaid(t, said: t, initial: true)
        case "rx:distress": return [S(R.distress.test(t))]
        case "rx:low": return [S(R.low.test(t))]
        case "rx:forget": return [S(R.forget.test(t))]
        case "rx:change": return [S(R.change.test(t))]
        case "rx:cancel": return [S(R.cancel.test(t))]
        case "rx:calledOff": return [S(R.calledOff.test(t))]
        case "rx:ongoing": return [S(R.ongoing.test(t))]
        case "rx:longAgo": return [S(R.longAgo.test(t))]
        case "rx:past": return [S(R.past.test(t))]
        case "rx:planToday": return [S(R.planToday.test(t))]
        case "scenario": return try scenario(t)
        default: return ["?fn"]
        }
    }

    func testDifferential() throws {
        let file = try JSONDecoder().decode(Cases.self, from: Data(contentsOf: URL(fileURLWithPath: Self.dir + "cases.json")))
        let cases = file.cases
        var report = "", unicodeReport = ""
        var counts: [String: Int] = [:], unicodeCounts: [String: Int] = [:]
        for c in cases {
            var got = try Self.run(c)
            var want = c.expected
            if c.fn == "scenario", got != want {  // only the first op that differs
                if let i = (0..<min(got.count, want.count)).first(where: { got[$0] != want[$0] }) { got = ["op \(i)", got[i]]; want = ["op \(i)", want[i]] }
            }
            if got != want, try Self.unicodeVersionOnly(c) {
                unicodeCounts[c.fn, default: 0] += 1
                unicodeReport += "== \(c.fn) \(String(reflecting: c.args[0]))\n  swift:  \(String(reflecting: got))\n  python: \(String(reflecting: want))\n"
            } else if got != want {
                counts[c.fn, default: 0] += 1
                if counts[c.fn]! <= 400 {
                    report += "== \(c.fn) \(c.fn == "scenario" ? c.args[1] : String(reflecting: c.args[0]))\n  swift:  \(String(reflecting: got))\n  python: \(String(reflecting: want))\n"
                }
            }
        }
        try report.write(toFile: Self.dir + "diff-report.txt", atomically: true, encoding: .utf8)
        try unicodeReport.write(toFile: Self.dir + "unicode-report.txt", atomically: true, encoding: .utf8)
        print("MEMREVIEW mismatches:", counts.sorted { $0.key < $1.key })
        print("MEMREVIEW unicode-version (accepted: Python \(file.unidata_version)'s tables have unassigned what Swift's know):",
              unicodeCounts.values.reduce(0, +), unicodeCounts.sorted { $0.key < $1.key })
        XCTAssertTrue(counts.isEmpty, "mismatches by function: \(counts)")
    }
}
