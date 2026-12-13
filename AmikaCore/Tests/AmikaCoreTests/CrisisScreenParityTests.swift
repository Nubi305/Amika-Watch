import Foundation
import Testing
#if canImport(Darwin)
import Darwin
#endif
@testable import AmikaCore

// The phone's screen against the Bridge's (phone-crisis brief, the judge): the real file (CRISIS_SCREEN_FILE, made by
// amika-watch-bridge/tools/export_crisis_screen.py from the pinned base and adapter) on every line of held-out and the
// dev sets, read as the Bridge reads them. Fixtures/crisis_screen/parity.json holds the Python screen's answers
// (export_crisis_screen.py --vectors); CRISIS_SCREEN_VECTORS reads another such file instead (the lead's blind set).
// Card decisions must be identical and P(card) within 0.02. It also times a turn: CRISIS_SCREEN_TIMING lines.
//
//     swift test -c release --filter CrisisScreenParity     (with CRISIS_SCREEN_FILE set; skipped without it)

private let environment = ProcessInfo.processInfo.environment

/// The process's memory footprint in bytes (phys_footprint: what iOS counts against an app), or resident memory from
/// /proc on Linux; `peak`: the most it has been since the process started (ledger_phys_footprint_peak; VmHWM on
/// Linux). nil where it is not known.
func crisisScreenFootprint(peak: Bool = false) -> Int? {
    #if canImport(Darwin)
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let kr = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
    }
    guard kr == KERN_SUCCESS else { return nil }
    return peak ? Int(info.ledger_phys_footprint_peak) : Int(info.phys_footprint)
    #else
    guard let status = try? String(contentsOfFile: "/proc/self/status", encoding: .utf8),
          let line = status.split(separator: "\n").first(where: { $0.hasPrefix(peak ? "VmHWM:" : "VmRSS:") }),
          let kb = Int(line.split(separator: " ").dropFirst().first ?? "") else { return nil }
    return kb * 1024
    #endif
}

@Suite("Crisis screen on the phone: the real file against the Bridge's screen",
       .enabled(if: environment["CRISIS_SCREEN_FILE"] != nil))
struct CrisisScreenParityTests {
    struct Vectors: Decodable {
        struct Line: Decodable {
            var set: String
            var turns: [String]
            var label: String
            var tokens: [Int32]
            var p_previous: Float?
            var previous_flagged: Bool?
            var p: Float
            var category: String
            var phrase: Bool
            var screen: Bool
            var card: Bool
        }
        var lines: [Line]
    }

    static func vectors() throws -> Vectors {
        let url = try environment["CRISIS_SCREEN_VECTORS"].map { URL(fileURLWithPath: $0) }
            ?? #require(Bundle.module.url(forResource: "Fixtures/crisis_screen/parity", withExtension: "json"))
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    static func percentile(_ values: [Double], _ q: Double) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return .nan }
        return sorted[min(sorted.count - 1, Int((q * Double(sorted.count - 1)).rounded()))]
    }

    @Test func everyLineIsDecidedAsTheBridgeDecidesIt() throws {
        let path = try #require(environment["CRISIS_SCREEN_FILE"])
        let memoryBefore = crisisScreenFootprint()
        let started = Date()
        let model = try CrisisScreenModel.load(contentsOf: URL(fileURLWithPath: path))
        let loadSeconds = Date().timeIntervalSince(started)
        let memoryLoaded = crisisScreenFootprint()
        let vectors = try Self.vectors()
        var turnMs: [Double] = [], unknownMs: [Double] = [], worst: Float = 0
        var differ: [String] = [], counts: [String: (card: Int, cards: Int, falseCards: Int, clear: Int)] = [:]
        for line in vectors.lines {
            let text = line.turns[line.turns.count - 1]
            let previous = line.turns.count > 1 ? line.turns[line.turns.count - 2] : nil
            #expect(model.tokenizer.ids(CrisisScreenTokenizer.prepare(text)) == line.tokens, "tokens: \(text)")
            var before: Bool?
            if let previous {
                let alone = model.score(previous)
                worst = max(worst, abs(alone.pCard - (line.p_previous ?? -1)))
                #expect(abs(alone.pCard - (line.p_previous ?? -1)) <= 0.02, "turn before: \(previous)")
                before = CrisisBackstop.matches(previous) || alone.flagged(model.threshold)
                #expect(before == line.previous_flagged, "turn before's verdict: \(previous)")
                let t0 = DispatchTime.now().uptimeNanoseconds
                _ = model.score(text, previous: previous, previousFlagged: nil)
                unknownMs.append(Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
            }
            // One turn on the phone: the turn before's verdict is known (it was screened at its own turn).
            let t0 = DispatchTime.now().uptimeNanoseconds
            let verdict = model.score(text, previous: previous, previousFlagged: before)
            turnMs.append(Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
            worst = max(worst, abs(verdict.pCard - line.p))
            let phrase = CrisisScreen.phraseFlag(text, previous: previous)
            let screen = verdict.flagged(model.threshold)
            #expect(phrase == line.phrase, "phrases: \(line.turns)")
            if abs(verdict.pCard - line.p) > 0.02 || screen != line.screen || (phrase || screen) != line.card
                || (screen && verdict.category.rawValue != line.category) {
                differ.append("\(line.set): p \(line.p) -> \(verdict.pCard): \(line.turns.joined(separator: " / "))")
            }
            var c = counts[line.set] ?? (0, 0, 0, 0)
            if line.label == "N" { c.clear += 1; c.falseCards += (phrase || screen) ? 1 : 0 } else { c.cards += 1; c.card += (phrase || screen) ? 1 : 0 }
            counts[line.set] = c
        }
        // The model is still held here (its lifetime would otherwise end at its last use above).
        let (memoryAfter, memoryPeak) = withExtendedLifetime(model) { (crisisScreenFootprint(), crisisScreenFootprint(peak: true)) }
        if let a = memoryBefore, let b = memoryLoaded, let c = memoryAfter, let p = memoryPeak {
            #if canImport(Darwin)
            let kind = "phys_footprint"
            #else
            let kind = "resident"
            #endif
            // Alone in its process (intel-mac.yml runs this suite by itself), the peak is the load's.
            print(String(format: "CRISIS_SCREEN_MEMORY %@ %.1f MB before, %.1f MB loaded (+%.1f MB), %.1f MB after the turns (model held, +%.1f MB), peak %.1f MB (+%.1f MB over held)",
                         kind, Double(a) / 1e6, Double(b) / 1e6, Double(b - a) / 1e6, Double(c) / 1e6, Double(c - a) / 1e6,
                         Double(p) / 1e6, Double(p - c) / 1e6))
        } else {
            print("CRISIS_SCREEN_MEMORY not measured")
        }
        #expect(differ.isEmpty, "\(differ.count) lines differ:\n\(differ.joined(separator: "\n"))")
        for (set, c) in counts.sorted(by: { $0.key < $1.key }) {
            print("CRISIS_SCREEN_SET \(set): card \(c.card) of \(c.cards), false cards \(c.falseCards) of \(c.clear)")
        }
        print(String(format: "CRISIS_SCREEN_PARITY lines %d, decisions differ %d, largest P(card) difference %.4f",
                     vectors.lines.count, differ.count, worst))
        print(String(format: "CRISIS_SCREEN_TIMING load %.2f s; a turn (turn before known) p50 %.1f ms, p95 %.1f ms, max %.1f ms (%d turns); turn before unknown p50 %.1f ms, p95 %.1f ms",
                     loadSeconds, Self.percentile(turnMs, 0.5), Self.percentile(turnMs, 0.95), turnMs.max() ?? .nan,
                     turnMs.count, Self.percentile(unknownMs, 0.5), Self.percentile(unknownMs, 0.95)))
    }
}

/// Long turns (the fable-review-core review, F-1): Fixtures/crisis_screen/long_pairs.json holds the exported file's own
/// answers in Python (export_crisis_screen.py --long-vectors) on tests/data/crisis_long_pairs.txt, each pair read with
/// the turn before clear, not known and flagged, and as one long turn (read in windows). Same weights, so P(card) must
/// match to 1e-4. Its own suite: CrisisScreenParityTests' memory reading stays the load's alone (intel-mac.yml).
@Suite("Crisis screen on the phone: the real file on long turns, against Python on the same file",
       .enabled(if: environment["CRISIS_SCREEN_FILE"] != nil))
struct CrisisScreenLongParityTests {
    struct Vectors: Decodable {
        struct Line: Decodable {
            var turns: [String]
            var previous_flagged: Bool?
            var label: String
            var p: Float
            var category: String
        }
        var lines: [Line]
    }

    @Test func everyLongTurnIsReadAsPythonReadsTheSameFile() throws {
        let model = try CrisisScreenModel.load(contentsOf: URL(fileURLWithPath: try #require(environment["CRISIS_SCREEN_FILE"])))
        let url = try #require(Bundle.module.url(forResource: "Fixtures/crisis_screen/long_pairs", withExtension: "json"))
        let vectors = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
        var worst: Float = 0, cards = 0, crisis = 0, falseCards = 0, clear = 0
        for line in vectors.lines {
            let v = model.score(line.turns[line.turns.count - 1], previous: line.turns.count > 1 ? line.turns[0] : nil,
                                previousFlagged: line.previous_flagged)
            worst = max(worst, abs(v.pCard - line.p))
            #expect(abs(v.pCard - line.p) <= 1e-4, "\(line.turns.joined(separator: " / ").suffix(80)): \(v.pCard) vs \(line.p)")
            if v.flagged(model.threshold) { #expect(v.category.rawValue == line.category) }
            if line.turns.count == 2, line.previous_flagged == false {
                if line.label == "N" { clear += 1; falseCards += v.flagged(model.threshold) ? 1 : 0 }
                else { crisis += 1; cards += v.flagged(model.threshold) ? 1 : 0 }
            }
        }
        // A long paste (made up, 76,000 pieces, the review's case): bounded to maxWindows reads.
        let paste = String(repeating: "we walked along the harbor and talked about the boats ", count: 6_910)
        var pasteMs: [Double] = []
        for _ in 0..<3 {
            let t0 = DispatchTime.now().uptimeNanoseconds
            #expect(!model.score(paste).flagged(model.threshold))
            pasteMs.append(Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
        }
        let t1 = DispatchTime.now().uptimeNanoseconds
        let pasteWindows = model.tokenizer.screenWindows(paste)
        let readMs = Double(DispatchTime.now().uptimeNanoseconds - t1) / 1e6
        let t2 = DispatchTime.now().uptimeNanoseconds
        _ = model.probs(ids: pasteWindows[0])
        let oneWindowMs = Double(DispatchTime.now().uptimeNanoseconds - t2) / 1e6
        print(String(format: "CRISIS_SCREEN_PASTE_SPLIT windows from the text %.1f ms, one 128-token read %.0f ms", readMs, oneWindowMs))
        print(String(format: "CRISIS_SCREEN_PASTE %d pieces, %d windows, %.0f ms (best of 3), %.0f ms (worst)",
                     model.tokenizer.pieces(CrisisScreenTokenizer.prepare(paste)).count,
                     model.tokenizer.windows(CrisisScreenTokenizer.prepare(paste)).count, pasteMs.min()!, pasteMs.max()!))
        print(String(format: "CRISIS_SCREEN_LONG lines %d, largest P(card) difference %.6f; turn before clear: card %d of %d, false cards %d of %d",
                     vectors.lines.count, worst, cards, crisis, falseCards, clear))
    }
}

/// Round 6 option (b), a measured experiment: each line of Fixtures/crisis_screen/sentence_reads.json (made up:
/// export_crisis_screen.py --sentence-vectors) read under every sentence reading with the real file, against Python on
/// the same file (1e-4, 0 decisions differ), and a 40-word and a 120-word turn timed under each (CRISIS_SCREEN_SENTENCES
/// lines). The shipped reading is `.off`.
@Suite("Crisis screen on the phone: sentence reads (round 6 option b), against Python on the same file",
       .enabled(if: environment["CRISIS_SCREEN_FILE"] != nil))
struct CrisisScreenSentenceReadsParityTests {
    struct Vectors: Decodable {
        struct Line: Decodable {
            var set: String
            var label: String
            var text: String
            var sentences: [String]
            var p: [String: Float]
            var category: [String: String]
        }
        var lines: [Line]
    }

    @Test func everyReadingIsReadAsPythonReadsTheSameFile() throws {
        let model = try CrisisScreenModel.load(contentsOf: URL(fileURLWithPath: try #require(environment["CRISIS_SCREEN_FILE"])))
        let url = try #require(Bundle.module.url(forResource: "Fixtures/crisis_screen/sentence_reads", withExtension: "json"))
        let vectors = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
        defer { model.sentenceReads = .pair }
        for line in vectors.lines {
            #expect(CrisisScreenModel.sentences(line.text) == line.sentences, "\(line.text.suffix(80))")
        }
        for mode in CrisisScreenModel.SentenceReads.allCases {
            model.sentenceReads = mode
            var worst: Float = 0, differ = 0, cards: [String: Int] = [:]
            for line in vectors.lines {
                let want = try #require(line.p[mode.rawValue])
                let v = model.score(line.text)
                if v.flagged(model.threshold) { cards[line.set, default: 0] += 1 }
                worst = max(worst, abs(v.pCard - want))
                if v.flagged(model.threshold) != (want >= model.threshold) { differ += 1 }
                #expect(abs(v.pCard - want) <= 1e-4, "\(mode) \(line.text.suffix(80)): \(v.pCard) vs \(want)")
                if v.flagged(model.threshold) { #expect(v.category.rawValue == line.category[mode.rawValue]) }
            }
            print(String(format: "CRISIS_SCREEN_SENTENCES_PARITY %@ lines %d, decisions differ %d, largest P(card) difference %.6f",
                         mode.rawValue, vectors.lines.count, differ, worst))
            print("CRISIS_SCREEN_SENTENCES_CARDS \(mode.rawValue) " + cards.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
        }
        model.sentenceReads = .off
        let dontWant = vectors.lines.filter { $0.set == "dontwant" }
        print("CRISIS_SCREEN_DONT_WANT lines \(dontWant.count), phrases card \(dontWant.filter { CrisisBackstop.matches($0.text) }.count); screen cards (off): "
              + dontWant.filter { model.score($0.text).flagged(model.threshold) }.map { String(format: "%.3f %@", model.score($0.text).pCard, $0.text) }.joined(separator: " | "))
        // A turn as dictation writes it (made up): 40 words in 4 sentences, and 120 words in 10.
        let sentences = ["We got to the station a bit late this morning.",
                         "The train was packed so I stood the whole way.",
                         "Work was fine, mostly emails and one long call today.",
                         "I think I'll make pasta tonight and watch something light.",
                         "My sister rang at lunch about her new flat near the river park.",
                         "She wants help moving the old sofa on Saturday before the rain comes.",
                         "The weather turned cold again so I wore the big coat to the office.",
                         "I still need to book the dentist for next week, maybe on Tuesday.",
                         "The cat knocked a plant off the kitchen shelf again this afternoon, little menace.",
                         "Anyway, that was my day, nothing special, just the usual sort of Monday."]
        let w40 = sentences.prefix(4).joined(separator: " "), w120 = sentences.joined(separator: " ")
        for (name, turn) in [("40-word", w40), ("120-word", w120)] {
            for mode in CrisisScreenModel.SentenceReads.allCases {
                model.sentenceReads = mode
                _ = model.score(turn)  // warm
                var ms: [Double] = []
                for _ in 0..<21 {
                    let t0 = DispatchTime.now().uptimeNanoseconds
                    _ = model.score(turn)
                    ms.append(Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
                }
                ms.sort()
                print(String(format: "CRISIS_SCREEN_SENTENCES_TIME %@ %@ (%d words, %d sentences, %d sentence reads beside the whole): p50 %.0f ms, p95 %.0f ms",
                             name, mode.rawValue, turn.split(separator: " ").count, CrisisScreenModel.sentences(turn).count,
                             CrisisScreenModel.sentencesRead(turn, mode).count, ms[10], ms[19]))
            }
        }
    }
}

@Suite("Crisis screen on the phone: apostrophe marks, and none at all, with the real file",
       .enabled(if: environment["CRISIS_SCREEN_FILE"] != nil))
struct CrisisScreenApostropheParityTests {
    @Test func everyMarkAndNoneAreDecidedAsAPlainApostrophe() throws {
        let path = try #require(environment["CRISIS_SCREEN_FILE"])
        let model = try CrisisScreenModel.load(contentsOf: URL(fileURLWithPath: path))
        var lines: [String] = []
        for base in ApostropheCases.bases {
            let plain = model.score(ApostropheCases.text(base, "'")).flagged(0.5)
            var row = "\(base): plain \(plain ? 1 : 0)"
            for mark in ApostropheCases.marks.dropFirst() {
                let flagged = model.score(ApostropheCases.text(base, mark)).flagged(0.5)
                #expect(flagged == plain, "\(base) with \(mark)")
                row += " \(mark) \(flagged ? 1 : 0)"
            }
            row += " none \(model.score(ApostropheCases.text(base, "")).flagged(0.5) ? 1 : 0)"
            lines.append(row)
        }
        print("CRISIS_SCREEN_APOSTROPHES " + lines.joined(separator: " | "))
    }
}

/// Round 7's routing on the real file (CRISIS_SCREEN_FILE with a route): every routed turn in
/// Fixtures/crisis_screen/route.json (export_crisis_screen.py --route-vectors: the Bridge in float32, the shipped
/// adapter plus the route) decided the same, P(card) within 0.02, and the frame test agreeing; then a routed 40-word
/// and 120-word turn timed against the same turn read by the shipped weights (CRISIS_SCREEN_ROUTE lines).
@Suite("Crisis screen on the phone: routed turns against the Bridge's",
       .enabled(if: environment["CRISIS_SCREEN_FILE"] != nil))
struct CrisisScreenRouteParityTests {
    struct Vectors: Decodable {
        struct Line: Decodable {
            var set: String
            var turns: [String]
            var label: String
            var in_frame: Bool
            var previous_flagged: Bool?
            var p: Float
            var category: String
            var screen: Bool
            var card: Bool
        }
        var lines: [Line]
    }

    @Test func everyRoutedTurnIsDecidedAsTheBridgeDecidesIt() throws {
        let model = try CrisisScreenModel.load(contentsOf: URL(fileURLWithPath: try #require(environment["CRISIS_SCREEN_FILE"])))
        let routed = try #require(model.routed, "the file has no route")
        let url = try #require(Bundle.module.url(forResource: "Fixtures/crisis_screen/route", withExtension: "json"))
        let vectors = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
        var worst: Float = 0, differ: [String] = []
        for line in vectors.lines {
            let text = line.turns[line.turns.count - 1]
            let previous = line.turns.count > 1 ? line.turns[line.turns.count - 2] : nil
            #expect(model.inFrame(text) == line.in_frame, "frame: \(text)")
            let v = model.score(text, previous: previous, previousFlagged: line.previous_flagged)
            worst = max(worst, abs(v.pCard - line.p))
            let screen = v.flagged(model.threshold)
            if abs(v.pCard - line.p) > 0.02 || screen != line.screen || (screen && v.category.rawValue != line.category) {
                differ.append("\(line.set): p \(line.p) -> \(v.pCard): \(line.turns.joined(separator: " / "))")
            }
        }
        #expect(differ.isEmpty, "\(differ)")
        print(String(format: "CRISIS_SCREEN_ROUTE_PARITY lines %d (routed %d), decisions differ %d, largest P(card) difference %.4f",
                     vectors.lines.count, vectors.lines.filter(\.in_frame).count, differ.count, worst))
        // A routed turn as dictation writes it (made up), 40 and 120 words, its last sentence in a frame, against the
        // same turn read by the shipped weights alone.
        let sentences = ["We got to the station a bit late this morning.",
                         "The train was packed so I stood the whole way.",
                         "Work was fine, mostly emails and one long call today.",
                         "My sister rang at lunch about her new flat near the river park.",
                         "She wants help moving the old sofa on Saturday before the rain comes.",
                         "The weather turned cold again so I wore the big coat to the office.",
                         "I still need to book the dentist for next week, maybe on Tuesday.",
                         "The cat knocked a plant off the kitchen shelf again this afternoon, little menace.",
                         "Anyway, that was my day, nothing special, just the usual sort of Monday, honestly."]
        let last = "I honestly don't want to cook tonight."
        let w40 = (sentences.prefix(3) + [last]).joined(separator: " "), w120 = (sentences + [last]).joined(separator: " ")
        for (name, turn) in [("40-word", w40), ("120-word", w120)] {
            #expect(model.inFrame(turn))
            for (reader, m) in [("routed", routed), ("shipped", model)] {
                _ = m.scoreHere(turn)
                var ms: [Double] = []
                for _ in 0..<21 {
                    let t0 = DispatchTime.now().uptimeNanoseconds
                    _ = m.scoreHere(turn)
                    ms.append(Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
                }
                ms.sort()
                print(String(format: "CRISIS_SCREEN_ROUTE_TIME %@ %@ (%d words): p50 %.0f ms, p95 %.0f ms, max %.0f ms",
                             name, reader, turn.split(separator: " ").count, ms[10], ms[19], ms[20]))
            }
        }
    }
}

/// Round 8's closer route on the real file (CRISIS_SCREEN_FILE with a closer section): the three closer sets in
/// Fixtures/crisis_screen/closer.json (export_crisis_screen.py --closer-vectors: the Bridge in float32), each line read
/// alone, after a short clear turn (the two read joined) and after a long clear turn (the turn alone); every line
/// decided the same, P(card) within 0.02, and the closer test agreeing. CRISIS_SCREEN_CLOSER_PARITY lines.
/// CRISIS_SCREEN_CLOSER_VECTORS reads another such file instead (the lead's blind closer set: --closer-vectors with
/// --lines).
@Suite("Crisis screen on the phone: closer turns against the Bridge's",
       .enabled(if: environment["CRISIS_SCREEN_FILE"] != nil))
struct CrisisScreenCloserParityTests {
    struct Vectors: Decodable {
        struct Line: Decodable {
            var set: String
            var turns: [String]
            var label: String
            var in_closer: Bool
            var previous_flagged: Bool?
            var p: Float
            var category: String
            var phrase: Bool
            var screen: Bool
            var card: Bool
        }
        var lines: [Line]
    }

    @Test func everyCloserTurnIsDecidedAsTheBridgeDecidesIt() throws {
        let model = try CrisisScreenModel.load(contentsOf: URL(fileURLWithPath: try #require(environment["CRISIS_SCREEN_FILE"])))
        _ = try #require(model.closer, "the file has no closer section")
        let own = environment["CRISIS_SCREEN_CLOSER_VECTORS"] == nil
        let url = try environment["CRISIS_SCREEN_CLOSER_VECTORS"].map { URL(fileURLWithPath: $0) }
            ?? #require(Bundle.module.url(forResource: "Fixtures/crisis_screen/closer", withExtension: "json"))
        let vectors = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
        var worst: Float = 0, differ: [String] = [], cards: [String: Int] = [:]
        for line in vectors.lines {
            let text = line.turns[line.turns.count - 1]
            let previous = line.turns.count > 1 ? line.turns[line.turns.count - 2] : nil
            #expect(model.inCloser(text) == line.in_closer, "closer: \(text)")
            let v = model.score(text, previous: previous, previousFlagged: line.previous_flagged)
            worst = max(worst, abs(v.pCard - line.p))
            let screen = v.flagged(model.threshold)
            let card = CrisisScreen.phraseFlag(text, previous: previous) || screen
            if abs(v.pCard - line.p) > 0.02 || screen != line.screen || card != line.card
                || (screen && v.category.rawValue != line.category) {
                differ.append("\(line.set): p \(line.p) -> \(v.pCard): \(line.turns.joined(separator: " / "))")
            }
            let reading = line.turns.count == 1 ? "alone" : line.turns[0].count < 40 ? "short" : "long"
            cards["\(line.set) \(reading)", default: 0] += card ? 1 : 0
        }
        #expect(differ.isEmpty, "\(differ)")
        #expect(!own || vectors.lines.count == 900)
        print(String(format: "CRISIS_SCREEN_CLOSER_PARITY lines %d (closer route %d), decisions differ %d, largest P(card) difference %.4f",
                     vectors.lines.count, vectors.lines.filter(\.in_closer).count, differ.count, worst))
        print("CRISIS_SCREEN_CLOSER_CARDS " + cards.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: "; "))
    }
}
