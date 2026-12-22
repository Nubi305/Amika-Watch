import Foundation
import Testing
@testable import AmikaCore

// A reviewer's replay (not part of the repo): vectors written by gen_vectors.py from the Python side, replayed here.
private let reviewDir = (ProcessInfo.processInfo.environment["PARITY_FUZZ_OUT"] ?? "/tmp/parity-fuzz")
private let repoDir = (ProcessInfo.processInfo.environment["PARITY_FUZZ_REPO"] ?? FileManager.default.currentDirectoryPath)

private func S(_ any: Any?) -> [BrainSegment] {
    (any as? [[Any]] ?? []).map { BrainSegment($0[0] as? String ?? "", $0[1] as? String ?? "") }
}

private func J(_ segments: [BrainSegment], joined: Bool = false) -> [[Any]] {
    segments.map { joined ? [$0.text, $0.tone, $0.joined] : [$0.text, $0.tone] }
}

private func same(_ a: Any?, _ b: Any?) -> Bool {
    switch (a, b) {
    case (nil, nil): return true
    case (is NSNull, nil), (nil, is NSNull), (is NSNull, is NSNull): return true
    case (let x?, is NSNull) where "\(x)" == "nil": return true
    case let (x as String, y as String): return Array(x.unicodeScalars) == Array(y.unicodeScalars)
    case let (x as [Any], y as [Any]): return x.count == y.count && zip(x, y).allSatisfy { same($0, $1) }
    case let (x as NSNumber, y as NSNumber): return x == y
    default: return false
    }
}

private func show(_ any: Any?) -> String {
    guard let any, !(any is NSNull) else { return "null" }
    if let s = any as? String { return "\"" + s.unicodeScalars.map { $0.isASCII && $0.value >= 0x20 ? String($0) : String(format: "\\u{%X}", $0.value) }.joined() + "\"" }
    if let a = any as? [Any] { return "[" + a.map { show($0) }.joined(separator: ", ") + "]" }
    return "\(any)"
}

@Suite("ZZ parity review") struct ZZParityReviewTests {
    @Test func vectors() throws {
        let file = ProcessInfo.processInfo.environment["PARITY_VECTORS"] ?? "\(reviewDir)/vectors.json"
        let rows = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: file))) as? [[String: Any]])
        let persona = try BrainPersona(folder: URL(fileURLWithPath: "\(repoDir)/amika-brain/amika_brain/persona"))
        let words = BrainStoryCare.storyWords(persona)
        let values = BrainCanonCare.canon(persona.character)
        var total: [String: Int] = [:], bad: [String: [String]] = [:]
        for row in rows {
            let k = row["k"] as? String ?? "", a = row["a"] as? [Any] ?? [], w = row["w"]
            let s0 = a.first as? String ?? ""
            var got: Any?
            switch k {
            case "crisis_fine": got = BrainCrisisCare.fine(s0)
            case "crisis_repair": let r = BrainCrisisCare.repair(S(a[0])); got = [J(r.0), r.1] as [Any]
            case "crisis_tend":
                let r = BrainCrisisCare.tend(S(a[0]), his: a[1] as? String ?? "", context: a[2] as? String ?? "", n: a[3] as? Int ?? 0,
                                             lead: S(a[4]), undone: a[5] as? Bool ?? false)
                got = [J(r.0), r.1] as [Any]
            case "crisis_flagged": got = BrainCrisisCare.flagged(s0)
            case "stems": got = BrainWords.stems(s0).sorted { Array($0.unicodeScalars).lexicographicallyPrecedes(Array($1.unicodeScalars)) }
            case "stem": got = BrainWords.stem(s0)
            case "guard_orders": got = BrainContextGuard.givesOrders(s0)
            case "bridge_orders": got = BrainSanitize.looksLikeOrders(s0)
            case "bridge_instructions": got = BrainSanitize.looksLikeInstructions(s0)
            case "clean_untrusted": got = BrainSanitize.cleanUntrusted(s0, limit: a[1] as? Int ?? 200)
            case "untrusted": got = BrainSanitize.untrusted("calendar today 3pm (in 2 h)", s0, limit: 80, withheld: BrainRules.sanitizeEventWithheld)
            case "guard": got = BrainContextGuard.guarded(s0)
            case "recall_asks": got = BrainRecallCare.asks(s0)
            case "recall_held": got = BrainRecallCare.held(s0, said: a[1] as? [String] ?? [], context: a[2] as? String ?? "")
            case "recall_repair": let r = BrainRecallCare.repair(S(a[0])); got = [J(r.0), r.1] as [Any]
            case "recall_people": got = BrainRecallCare.people(a[0] as? [String] ?? []).sorted { Array($0.unicodeScalars).lexicographicallyPrecedes(Array($1.unicodeScalars)) }
            case "recall_names": got = BrainRecallCare.knownNames(a[0] as? [String] ?? []).sorted { Array($0.unicodeScalars).lexicographicallyPrecedes(Array($1.unicodeScalars)) }
            case "recall_trim":
                let r = BrainRecallCare.trimNames(S(a[0]), known: Set(a[1] as? [String] ?? []), persons: Set(a[2] as? [String] ?? []))
                got = [J(r.0), r.1] as [Any]
            case "story_words": got = words
            case "story_asks": got = BrainStoryCare.asksHisLife(s0)
            case "story_inbox": got = BrainStoryCare.asksHisInbox(s0)
            case "story_gives": got = BrainStoryCare.givesHerStory(s0, his: a[1] as? String ?? "", words: words)
            case "canon_values": got = [values.age as Any, values.birthday.map { [$0.month, $0.day] as [Any] } ?? [], values.home as Any] as [Any]
            case "canon_asks": got = BrainCanonCare.asks(s0, values)
            case "canon_repair":
                let r = BrainCanonCare.repair(S(a[0]), key: a[1] as? String ?? "", values: values, character: persona.character)
                got = [J(r.0), r.1] as [Any]
            case "day_words": got = BrainDayCare.dayWords(persona, BrainClock.iso(s0)!).sorted { Array($0.unicodeScalars).lexicographicallyPrecedes(Array($1.unicodeScalars)) }
            case "day_repair":
                let day = BrainDayCare.dayWords(persona, BrainClock.iso(a[1] as? String ?? "")!)
                let r = BrainDayCare.repair(S(a[0]), day: day, hisWords: a[2] as? [String] ?? [], greeting: a[3] as? String ?? "",
                                            asked: a[4] as? Bool ?? false, earlier: S(a[5]))
                got = [J(r.0), r.1] as [Any]
            case "day_greeting": got = BrainDayCare.greeting(for: s0, at: BrainClock.iso(a[1] as? String ?? "")!)
            case "day_asks_her": got = BrainDayCare.asksHer(s0)
            case "hon_asks": got = Honesty.asks(s0, earlier: a[1] as? [String] ?? [])
            case "hon_honest": got = Honesty.honest(s0)
            case "hon_kept": got = Honesty.kept(s0)
            case "hon_line": got = Honesty.line(for: s0)
            case "hon_repair": let r = BrainHonesty.repair(S(a[0]), question: a[1] as? String); got = [J(r.0), r.1] as [Any]
            case "hon_repair_text": let r = Honesty.repaired(s0, to: a[1] as? String); got = [r.text, r.fired] as [Any]
            case "parse": got = J(BrainReply.parse(s0))
            case "stream":
                let reader = BrainSegmentStream(splitFirst: a[1] as? String ?? "")
                var steps: [[[Any]]] = [], all: [BrainSegment] = []
                for d in a[0] as? [String] ?? [] { let f = reader.feed(d); steps.append(J(f, joined: true)); all += f }
                let f = reader.finish(); steps.append(J(f, joined: true)); all += f
                got = [steps, BrainReply.tagged(all)] as [Any]
            case "clean": got = BrainReply.cleanSpoken(s0)
            case "emotion": got = BrainReply.resolveEmotion(a.first as? String)
            case "plain_name": got = BrainPersona.plainName(s0)
            case "py_lower": got = s0.pyLower
            case "py_capitalize": got = s0.pyCapitalize
            case "py_split": got = s0.pySplit()
            case "py_strip": got = s0.pyStrip()
            case "py_isdigit": got = s0.pyIsDigit
            case "py_isalnum": got = PyStr.hasWords(s0)
            case "py_len": got = s0.pyLen
            case "py_prefix": got = s0.pyPrefix(a[1] as? Int ?? 0)
            case "pyre":
                let f = a[1] as? String ?? ""
                var flags: [PyRe.Flag] = []
                if f.contains("i") { flags.append(.i) }
                if f.contains("s") { flags.append(.s) }
                if f.contains("m") { flags.append(.m) }
                let text = a[2] as? String ?? ""
                got = PyRe(s0, flags).finditer(text).map { [$0.start(), $0.group(0) ?? ""] as [Any] }
            case "ctxline":
                let f = a[0] as? [String: Any] ?? [:]
                var ctx = BrainTalkContext(time: f["time"] as? String ?? "", timezone: f["timezone"] as? String ?? "", device: f["device"] as? String ?? "")
                ctx.locationCity = f["city"] as? String
                ctx.quietHours = f["quiet"] as? Bool ?? false
                ctx.heartRate = f["hr"] as? Int
                ctx.stepsToday = f["steps"] as? Int
                ctx.workoutActive = f["workout"] as? Bool ?? false
                ctx.workoutType = f["workout_type"] as? String
                ctx.lastLookDescription = f["look"] as? String
                ctx.digestSummary = f["digest"] as? String
                let line = BrainContextLine.build(ctx, includeHealth: a[1] as? Bool ?? false, extra: a[2] as? [String] ?? [],
                                                  medicalQuestion: a[3] as? Bool ?? false, crisis: a[4] as? Bool ?? false)
                got = [line, BrainCrisisCare.flagged(line), BrainContextGuard.guarded(line)] as [Any]
            case "lean":
                let r = BrainContext.lean(s0)
                got = [r.0.map { String(format: "%04d-%02d-%02dT%02d:%02d:%02d", $0.year, $0.month, $0.day, $0.hour, $0.minute, $0.second) } as Any, r.1] as [Any]
            case "split":
                let r = BrainContext.split(s0)
                got = [r.0.map { String(format: "%04d-%02d-%02dT%02d:%02d:%02d", $0.year, $0.month, $0.day, $0.hour, $0.minute, $0.second) } as Any, r.1, r.2] as [Any]
            case "now_block":
                let p = try BrainPersona(folder: URL(fileURLWithPath: "\(repoDir)/amika-brain/amika_brain/persona"), userName: a[4] as? String ?? "")
                got = p.nowBlock(BrainClock.iso(a[1] as? String ?? "")!, context: s0, uptoClock: a[2] as? Bool ?? false, clockNow: a[3] as? Bool ?? false)
            default: continue
            }
            total[k, default: 0] += 1
            if !same(got, w) { bad[k, default: []].append("in \(show(a))\n    swift  \(show(got))\n    python \(show(w))") }
        }
        var report = ""
        for k in total.keys.sorted() {
            report += "\(k): \(bad[k]?.count ?? 0) of \(total[k]!) differ\n"
        }
        report += "\n"
        for k in bad.keys.sorted() {
            report += "== \(k)\n" + bad[k]!.prefix(Int(ProcessInfo.processInfo.environment["PARITY_SHOW"] ?? "40") ?? 40).map { "  " + $0 }.joined(separator: "\n") + "\n"
        }
        try report.write(toFile: (ProcessInfo.processInfo.environment["PARITY_REPORT"] ?? "\(reviewDir)/report.txt"), atomically: true, encoding: .utf8)
        #expect(PyRe.failures.isEmpty, "\(PyRe.failures)")
        #expect(bad.isEmpty, "\(bad.mapValues(\.count))")
    }
}
