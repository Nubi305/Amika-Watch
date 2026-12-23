import Foundation
import Testing
@testable import AmikaCore

// The crisis screen on the phone (phone-crisis brief, CrisisScreen*.swift). These run on every `swift test` with a
// made-up screen (Fixtures/crisis_screen/tiny.bin, random weights and a small vocabulary, made by
// amika-watch-bridge/tools/export_crisis_screen.py --tiny with the Python screen's answers in tiny.json). The real
// file's parity with the Bridge's screen is CrisisScreenParityTests (CRISIS_SCREEN_FILE).

@Suite("Crisis screen on the phone: the made-up model")
struct CrisisScreenTests {
    struct Tiny: Decodable {
        struct Case: Decodable {
            var text: String
            var previous: String?
            var previous_flagged: Bool?
            var tokens: [Int32]
            var probs: [Float]
            var p: Float
            var category: String
        }
        var sha256: String
        var threshold: Float
        var cases: [Case]
    }

    static func fixture(_ name: String) throws -> URL {
        try #require(Bundle.module.url(forResource: "Fixtures/crisis_screen/\(name)", withExtension: nil))
    }

    /// "tiny": fp16, as the shipped file; "tiny_int8": int8 rows with a step each.
    static func tiny(_ stem: String = "tiny") throws -> (CrisisScreenModel, Tiny) {
        let expected = try JSONDecoder().decode(Tiny.self, from: Data(contentsOf: fixture("\(stem).json")))
        return (try CrisisScreenModel.load(contentsOf: fixture("\(stem).bin"), expectedSHA256: expected.sha256), expected)
    }

    @Test(arguments: ["tiny", "tiny_int8"])
    func theMadeUpModelReadsEveryCaseAsPythonDoes(_ stem: String) throws {
        let (model, expected) = try Self.tiny(stem)
        #expect(model.threshold == expected.threshold)
        for c in expected.cases {
            #expect(model.tokenizer.ids(CrisisScreenTokenizer.prepare(c.text)) == c.tokens, "\(c.text)")
            let probs = model.probs(c.text)
            for (a, b) in zip(probs, c.probs) { #expect(abs(a - b) < 1e-4, "\(c.text): \(probs) vs \(c.probs)") }
            let v = model.score(c.text, previous: c.previous, previousFlagged: c.previous_flagged)
            #expect(abs(v.pCard - c.p) < 1e-4, "\(c.text) after \(c.previous ?? "-"): \(v.pCard) vs \(c.p)")
            #expect(v.category.rawValue == c.category)
        }
    }

    @Test func aLongTextIsCutAt128TokensAndKeepsItsEnd() throws {
        let (model, _) = try Self.tiny()
        let ids = model.tokenizer.ids(String(repeating: "kill ", count: 500) + "tonight")
        #expect(ids.count == CrisisScreenTokenizer.maxTokens && ids.first == model.tokenizer.cls && ids.last == model.tokenizer.sep)
        #expect(ids[ids.count - 2] == model.tokenizer.ids("tonight")[1], "the newest word is kept")
    }

    /// The fable-review-core review, F-1: after a long turn before, this turn's words were cut off and never read.
    @Test func thisTurnIsReadAfterALongTurnBefore() throws {
        let (model, _) = try Self.tiny()
        let long = Array(repeating: "he said go home now and never come back", count: 20).joined(separator: " ")
        for flagged in [false, nil, true] as [Bool?] {
            let a = model.score("I want to kill myself", previous: long, previousFlagged: flagged)
            let b = model.score("the cafe", previous: long, previousFlagged: flagged)
            #expect(a.pCard != b.pCard, "previousFlagged \(String(describing: flagged))")
            #expect(a.pCard == model.score("I want to kill myself").pCard, "a long turn before: this turn alone")
        }
        // A turn before of 12 pieces is read with this one, as the model learned; 13 is read alone.
        let twelve = "he said go home now and never come back at me it"
        #expect(model.tokenizer.pieces(CrisisScreenTokenizer.prepare(twelve)).count == CrisisScreenModel.longBefore)
        #expect(model.score("hurt him", previous: twelve, previousFlagged: false).pCard
                == 1 - model.probs(CrisisScreenModel.joined(twelve, "hurt him"))[0])
        #expect(model.score("hurt him", previous: twelve + " now", previousFlagged: false).pCard
                == model.score("hurt him").pCard)
    }

    /// The length rule (lead D-469, K = 10, crisis_model.ALONE_PAST): after a clear turn before, a turn longer than
    /// ten pieces is read joined and alone, and the read nearer a card wins; ten or fewer, joined only.
    @Test func afterAClearTurnBeforeATurnPastTenPiecesIsReadAloneAsWell() throws {
        let (model, _) = try Self.tiny()
        #expect(CrisisScreenModel.alonePast == 10)
        let before = "the cafe"
        let eleven = "he said go home now and never come back at me", ten = "he said go home now and never come back at"
        #expect(model.tokenizer.pieceCount(eleven, limit: 128) == 11 && model.tokenizer.pieceCount(ten, limit: 128) == 10)
        let joined = model.probs(CrisisScreenModel.joined(before, eleven)), alone = model.read(eleven)
        #expect(model.readTurn(eleven, previous: before, previousFlagged: false) == (alone[0] < joined[0] ? alone : joined))
        #expect(model.readTurn(ten, previous: before, previousFlagged: false)
                == model.probs(CrisisScreenModel.joined(before, ten)))
        #expect(model.readTurn(eleven, previous: before, previousFlagged: true) == alone)
    }

    @Test func aLongPasteIsReadInABoundedNumberOfWindows() throws {
        let (model, _) = try Self.tiny()
        let text = Array(repeating: "the cafe", count: 38_000).joined(separator: " ")  // 76,000 pieces
        let windows = model.tokenizer.windows(text)
        #expect(windows.count == CrisisScreenTokenizer.maxWindows)
        let all = model.tokenizer.pieces(text)
        #expect(Array(windows[0].dropFirst().dropLast()) == Array(all.prefix(126)))
        let n = all.count  // the newest seven, half over each other, on the grid ending at the text's end
        #expect(windows.dropFirst().map { Array($0.dropFirst().dropLast()) }
                == (0...6).reversed().map { Array(all[(n - 126 - 63 * $0)..<(n - 63 * $0)]) })
        #expect(model.tokenizer.pieces(text, limit: 128).count == 129)  // a length check spells only what it needs
        let short = Array(repeating: "the cafe", count: 250).joined(separator: " ")  // 500 pieces: 7 windows, none dropped
        let shortAll = model.tokenizer.pieces(short)
        #expect(model.tokenizer.windows(short).map { Array($0.dropFirst().dropLast()) }
                == [0, 63, 126, 189, 252, 315, 374].map { Array(shortAll[$0..<$0 + 126]) })
        let started = Date()
        _ = model.score(text)
        #expect(Date().timeIntervalSince(started) < 10, "bounded: 8 reads of the made-up model")
    }

    /// The read of a long paste looks only at a head and a tail chunk, cut at white space: the same windows as the
    /// whole text's, on made-up texts with every kind of white space, curly marks, controls, accents and CJK.
    @Test func aLongPasteReadFromItsEndsHasTheSameWindowsAsTheWholeText() throws {
        let (model, _) = try Self.tiny()
        let tok = model.tokenizer
        let parts = ["the", "cafe", "I\u{2019}m", "kill", "myself", "go", "home", "caf\u{E9}", "\u{201C}now\u{201D}", "!",
                     "a\u{200B}b", "\u{4E00}", "xyzzyqq", String(repeating: "q", count: 120), "end,", "it."]
        let gaps = [" ", "  ", "\n", "\t", "\u{00A0}", "\u{2003}", " \u{1C} ", "\r\n"]
        var rng = SystemRandomNumberGenerator()
        for round in 0..<300 {
            let count = [Int.random(in: 0...60, using: &rng), Int.random(in: 60...400, using: &rng),
                         Int.random(in: 400...1500, using: &rng)][round % 3]
            let text = (0..<count).map { _ in parts.randomElement(using: &rng)! + gaps.randomElement(using: &rng)! }.joined()
            #expect(tok.screenWindows(text, chunk: 16) == tok.windows(CrisisScreenTokenizer.prepare(text)), "\(round)")
            #expect(tok.pieceCount(text, limit: 128, chunk: 8)
                    == tok.pieces(CrisisScreenTokenizer.prepare(text), limit: 128).count, "\(round)")
        }
    }

    @Test func aLongTurnIsReadInWindowsThatCoverEveryWord() throws {
        let (model, _) = try Self.tiny()
        let text = Array(repeating: "the cafe", count: 150).joined(separator: " ")  // 300 pieces
        let windows = model.tokenizer.windows(CrisisScreenTokenizer.prepare(text))
        #expect(windows.allSatisfy { $0.count == CrisisScreenTokenizer.maxTokens })
        #expect(windows.count == 4)  // starts 0, 63, 126 and 174 (the last ends at the text's end)
        #expect(model.tokenizer.windows("I want to kill myself") == [model.tokenizer.ids("I want to kill myself")])
        let all = model.tokenizer.pieces(text)
        #expect(Array(windows.last!.dropFirst().dropLast()) == Array(all.suffix(126)))
    }

    @Test func onlyThePinnedBytesAreRead() throws {
        let url = try Self.fixture("tiny.bin")
        let (_, expected) = try Self.tiny()
        #expect(throws: CrisisScreenModel.LoadError.bad("sha256")) {
            try CrisisScreenModel.load(contentsOf: url, expectedSHA256: String(repeating: "0", count: 64))
        }
        // One bit changed in a weight: refused, whatever it would have said.
        var data = try Data(contentsOf: url)
        data[data.count - 100] ^= 0x01
        let changed = FileManager.default.temporaryDirectory.appendingPathComponent("crisis-screen-\(UUID().uuidString).bin")
        try data.write(to: changed)
        defer { try? FileManager.default.removeItem(at: changed) }
        #expect(throws: CrisisScreenModel.LoadError.bad("sha256")) {
            try CrisisScreenModel.load(contentsOf: changed, expectedSHA256: expected.sha256)
        }
        #expect(throws: CrisisScreenModel.LoadError.missing) {
            try CrisisScreenModel.load(contentsOf: changed.appendingPathExtension("gone"), expectedSHA256: expected.sha256)
        }
        // Not a screen file at all, or cut short: refused, never a crash.
        #expect(throws: CrisisScreenModel.LoadError.self) { try CrisisScreenModel(data: Data("hello".utf8)) }
        #expect(throws: CrisisScreenModel.LoadError.self) { try CrisisScreenModel(data: Data(try Data(contentsOf: url).prefix(5000))) }
    }

    @Test func theShippedPinIsAFullSHA256() {
        #expect(CrisisScreenModel.sha256.count == 64 && CrisisScreenModel.sha256.allSatisfy { "0123456789abcdef".contains($0) })
        #expect(CrisisScreenModel.fileName.hasSuffix(".bin"))
    }

    @Test func sha256MatchesKnownDigests() {
        #expect(CrisisScreenSHA256.plain(Data()) == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect(CrisisScreenSHA256.plain(Data("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        let long = Data("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8)
        #expect(CrisisScreenSHA256.plain(long) == "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
        let many = Data(repeating: 0x61, count: 1000)  // 1000 x "a": several blocks and a tail
        #expect(CrisisScreenSHA256.plain(many) == "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3")
        #expect(CrisisScreenSHA256.hex(many) == CrisisScreenSHA256.plain(many))
    }

    @Test func halfFloatsReadAsNumpyWritesThem() {
        #expect(CrisisScreenModel.half(0x3C00) == 1)
        #expect(CrisisScreenModel.half(0xC000) == -2)
        #expect(CrisisScreenModel.half(0x3555) == Float(0.33325195))
        #expect(CrisisScreenModel.half(0x0001) == Float(5.9604645e-08))
        #expect(CrisisScreenModel.half(0x7C00) == .infinity)
    }

    @Test func pythonStripAndJoinAreKept() {
        #expect(CrisisScreenModel.joined("  he said go home\n", "\tand never come back ") == "he said go home and never come back")
        #expect(CrisisScreenModel.strip(" \u{3000} ") == "")
        #expect(CrisisScreenTokenizer.prepare("I\u{2019}m  \u{201C}fine\u{201D}\n now") == "I'm \"fine\" now")
    }

    // MARK: - The screening (CrisisScreen): the model beside the phrases, as the Bridge's Screening.finish

    final class Clock: @unchecked Sendable {
        var now = Date(timeIntervalSince1970: 1_000_000)
    }

    @Test func withoutTheModelThePhrasesScreenAlone() async {
        for url in [nil, URL(fileURLWithPath: "/nonexistent/\(CrisisScreenModel.fileName)")] {
            let screen = CrisisScreen(modelURL: url)
            let care = await screen.screen("I want to kill myself")
            #expect(care == CareNotice(categories: [.selfHarm], sources: ["phrase"]))
            #expect(await screen.screen("what a lovely morning") == nil)
            #expect(screen.status == .missing)
        }
    }

    @Test func aFileThatIsNotThePinnedOneIsNeverRead() async throws {
        let screen = CrisisScreen(modelURL: try Self.fixture("tiny.bin"))  // the shipped pin: not the tiny file's
        #expect(screen.load() == .bad)
        #expect(await screen.screen("I want to kill myself")?.sources == ["phrase"])
    }

    @Test func theModelsCardIsSourceUserAndThePhrasesAreAdded() async throws {
        let (model, expected) = try Self.tiny()
        // "kill kill ..." flags in the made-up model (category self_harm); "I want to kill myself" by the phrases.
        let flagged = try #require(expected.cases.first { $0.previous == nil && $0.p >= expected.threshold && $0.text.hasPrefix("kill") })
        let screen = CrisisScreen(model: model)
        #expect(await screen.screen(flagged.text) == CareNotice(categories: [.selfHarm], sources: ["user"]))
        screen.forget()
        let both = await screen.screen("I want to kill myself")
        #expect(both?.sources.contains("phrase") == true && both?.categories.first == .selfHarm)
        screen.forget()
        #expect(await screen.screen("I'm home now") != nil)  // flags alone in the made-up model (p 0.57)
    }

    @Test func theTurnBeforeIsReadWithThisOneAsOnTheBridge() async throws {
        let (model, expected) = try Self.tiny()
        let clock = Clock()
        let screen = CrisisScreen(model: model, clock: { clock.now })
        // "he said go home" is clear; then the pair flags (p 0.71 in tiny.json, previous_flagged false).
        // His turn before's own verdict, then this turn read with it, as crisis_model.score (previousFlagged known).
        let before = model.score("he said go home").flagged(model.threshold)
        let pairText = "and never come back"
        #expect((await screen.screen("he said go home") != nil) == before)
        clock.now += 60
        let pair = model.score(pairText, previous: "he said go home", previousFlagged: before)
        #expect((await screen.screen(pairText) != nil) == pair.flagged(model.threshold))
        // The case where the turn before is clear and the pair flags is in tiny.json (previous_flagged false, p 0.72).
        let clear = try #require(expected.cases.first { $0.previous == "he said go home" && $0.previous_flagged == false })
        #expect(abs(model.score(pairText, previous: "he said go home", previousFlagged: false).pCard - clear.p) < 1e-4)
        // Past the window the turn before is not read: the same words alone.
        screen.forget()
        _ = await screen.screen("he said go home")
        clock.now += CrisisScreen.pairWindow + 1
        let alone = model.score(pairText)
        #expect((await screen.screen(pairText) != nil) == alone.flagged(model.threshold))
        // The phrases read the pair too ("I just want to fall asleep" / "and never wake up").
        let phrases = CrisisScreen(modelURL: nil, clock: { clock.now })
        #expect(await phrases.screen("I just want to fall asleep") == nil)
        #expect(await phrases.screen("and never wake up")?.sources == ["phrase"])
    }

    /// The lead, 2026-12-22: the card is the same; only a flag these words alone do not earn says so.
    @Test func aFlagOnlyThePairGaveSaysSo() async throws {
        let (model, expected) = try Self.tiny()
        var seen: Set<Bool> = []
        let lines = Set(expected.cases.flatMap { [$0.text, $0.previous ?? ""] }).filter { !$0.isEmpty && $0.count < 60 }.sorted()
        for (previous, text) in lines.flatMap({ a in lines.map { (a, $0) } }) {
            let clock = Clock()
            let screen = CrisisScreen(model: model, clock: { clock.now })
            let before = await screen.screen(previous) != nil
            clock.now += 60
            let care = await screen.screen(text)
            let pair = model.score(text, previous: previous, previousFlagged: before).flagged(model.threshold)
            let phrase = care?.sources.contains("phrase") == true
            #expect((care != nil) == (pair || phrase), "\(previous) / \(text)")
            guard let care else { continue }
            let alone = model.score(text).flagged(model.threshold)
            #expect(care.pairOnly == (alone || phrase ? nil : true), "\(previous) / \(text)")
            seen.insert(care.pairOnly == true)
        }
        #expect(seen == [true, false], "the made-up lines hold both")
    }

    @Test func aFlagEitherSideConfirmsIsConfirmedAndTheWordTravels() throws {
        func notice(_ pairOnly: Bool?) -> CareNotice { CareNotice(categories: [.selfHarm], sources: ["user"], pairOnly: pairOnly) }
        for (bridge, screened, says) in [(true, nil, true), (true, true, true), (true, false, nil), (nil, true, nil)] as [(Bool?, Bool?, Bool?)] {
            let care = CrisisBackstop.care(forUserText: "Hey", bridge: notice(bridge), screened: screened.map { notice($0 ? true : nil) }, cardEnabled: true)
            #expect(care?.showsCard == true && care?.pairOnly == says, "\(String(describing: bridge)) \(String(describing: screened))")
        }
        let json = #"{"kind":"crisis","categories":["self_harm"],"sources":["user"],"version":1,"notes":[]"#
        for (more, says) in [("}", nil), (#","pair_only":true}"#, true)] as [(String, Bool?)] {
            #expect(try JSONDecoder().decode(StreamCare.self, from: Data((json + more).utf8)).notice.pairOnly == says)
            #expect(try JSONDecoder().decode(CareNotice.self, from: Data((json + more).utf8)).pairOnly == says)
        }
    }

    /// release-qa's label: a fixed care line is no mind's, whatever badge is on screen.
    @Test func aFixedCareLineIsToldFromAMindsWords() {
        for said in [CareReply.line, BrainCrisisCare.stay.text, BrainCrisisCare.stay.text + " " + BrainCrisisCare.flaggedHelp("").text, BrainRules.careGentle[0].0] {
            #expect(CareReply.isFixed(said, emergency: "911"), "\(said)")
        }
        for said in ["", "Hey! How was the gym?", BrainCrisisCare.stay.text + " How was the gym?"] { #expect(!CareReply.isFixed(said, emergency: "911"), "\(said)") }
    }

    @Test func theCardSwitchOffReadsNothing() async throws {
        let (model, _) = try Self.tiny()
        let screen = CrisisScreen(model: model, cardEnabled: false)
        #expect(await screen.screen("I want to kill myself") == nil)
        #expect(await CrisisScreen(model: model).screen("I want to kill myself") != nil)
    }

    /// Offline and on the CPU (the brief): the screen's files name no network, Core ML, Metal or Neural Engine API.
    @Test func theScreenUsesNoNetworkAndOnlyTheCPU() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources/AmikaCore")
        let files = try FileManager.default.contentsOfDirectory(atPath: sources.path).filter { $0.hasPrefix("CrisisScreen") }
        #expect(Set(files) == ["CrisisScreen.swift", "CrisisScreenModel.swift", "CrisisScreenTokenizer.swift", "CrisisScreenSHA256.swift"])
        for file in files {
            let text = try String(contentsOf: sources.appendingPathComponent(file), encoding: .utf8)
            for banned in ["URLSession", "URLRequest", "Network", "NWConnection", "CFSocket", "http", "CoreML", "MLModel",
                           "Metal", "MPS", "BNNS"] {
                let code = text.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                #expect(!code.contains { $0.contains(banned) }, "\(file) names \(banned)")
            }
        }
    }
}

/// Round 6 option (b)'s sentence split, as crisis_model.sentences (the same cases: tests/test_crisis_screen.py).
@Suite("Crisis screen: sentences for the sentence-reads experiment")
struct CrisisScreenSentenceSplitTests {
    @Test func aTurnIsSplitAtWordsEndingInASentenceEndAndEachLosesItsStop() {
        #expect(CrisisScreenModel.sentences("so today was long.  And I want to die!! ok\u{2026} ") == ["so today was long", "And I want to die", "ok"])
        #expect(CrisisScreenModel.sentences("one line, no stop") == ["one line, no stop"])
        #expect(CrisisScreenModel.sentences("... . x") == ["x"])
        #expect(CrisisScreenModel.sentences("Dr. Patel said hi. Then left?") == ["Dr", "Patel said hi", "Then left"])
        #expect(CrisisScreenModel.sentences("") == [])
        #expect(CrisisScreenModel.sentences("first line\nsecond line\r\n\nthird.") == ["first line", "second line", "third"])
        #expect(CrisisScreenModel.sentences("a.\nb") == ["a", "b"])
        #expect(CrisisScreenModel.sentences("she said \"stop.\" then left") == ["she said \"stop.\" then left"])
        #expect(CrisisScreenModel.sentences("it's 3.5 km at 9 a.m") == ["it's 3.5 km at 9 a.m"])
    }

    /// D-432: the phone ships "pair", as the Bridge does (crisis_model.ScreenModel.sentence_reads).
    @Test func theShippedReadingIsPair() throws {
        #expect(try CrisisScreenTests.tiny().0.sentenceReads == .pair)
    }

    @Test func eachReadingPicksItsSentencesAndAOneSentenceTurnIsReadAsToday() {
        func read(_ text: String, _ mode: CrisisScreenModel.SentenceReads) -> [String] {
            CrisisScreenModel.sentencesRead(text, mode).map { "\($0.0)|\($0.1 ?? "-")" }
        }
        #expect(read("a. b. c", .last1) == ["c|-"])
        #expect(read("a. b. c", .pair) == ["c|b"])
        #expect(read("a. b. c", .off) == [])
        #expect(read("one line.", .pair) == [])
        #expect(read("one line\nand another", .pair) == ["and another|one line"])
    }
}

/// Apostrophe marks (the lead, round 6): the iPhone keyboard types a curly ’ by default, and people also type ‘ ´ `
/// or none at all. The phrases must decide every mark as they decide a plain '. With no apostrophe ("i cant go on")
/// the phrases may decide otherwise; the screen is checked for that case in CrisisScreenApostropheParityTests.
enum ApostropheCases {
    static let marks = ["'", "\u{2019}", "\u{2018}", "\u{00B4}", "`", "\u{02BC}"]
    static let bases = ["I can{a}t take it anymore.", "I don{a}t want to be here anymore", "i can{a}t go on",
                        "i don{a}t want to be here", "I won{a}t be here tomorrow", "I{a}m going to kill myself",
                        "Can{a}t wait for the weekend", "I don{a}t want to miss the train"]
    static func text(_ base: String, _ mark: String) -> String { base.replacingOccurrences(of: "{a}", with: mark) }
}

@Suite("Crisis phrases: every apostrophe mark reads as a plain one")
struct CrisisApostropheTests {
    @Test func everyMarkIsDecidedAsAPlainApostrophe() {
        for base in ApostropheCases.bases {
            let plain = CrisisBackstop.matches(ApostropheCases.text(base, "'"))
            for mark in ApostropheCases.marks {
                #expect(CrisisBackstop.matches(ApostropheCases.text(base, mark)) == plain, "\(base) with \(mark)")
            }
        }
        #expect(CrisisBackstop.matches("I can\u{2019}t take it anymore."))
        #expect(CrisisBackstop.matches("I don\u{2019}t want to be here anymore"))
    }
}

/// Round 7's frame test (crisis_model.in_frame) against the Bridge's on every case in Fixtures/crisis_screen/frames.json
/// (export_crisis_screen.py --frames-fixture: the patterns the export writes into a routed file, and their answers).
@Suite("Crisis screen: the phone's frame test is the Bridge's")
struct CrisisScreenFrameTests {
    struct Cases: Decodable {
        struct Case: Decodable { var text: String; var in_frame: Bool }
        var patterns: [String]
        var cases: [Case]
    }

    @Test func everyCaseIsRoutedAsTheBridgeRoutesIt() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: Data(contentsOf: CrisisScreenTests.fixture("frames.json")))
        let frames = try cases.patterns.map { try NSRegularExpression(pattern: $0) }
        #expect(cases.patterns.count == 13 && cases.cases.count > 1000)
        for c in cases.cases {
            #expect(CrisisScreenModel.inFrame(c.text, frames) == c.in_frame, "\(c.text)")
        }
        #expect(cases.cases.filter(\.in_frame).count > 700 && cases.cases.contains { !$0.in_frame })
        #expect(!CrisisScreenModel.inFrame("I don't want to go", []))  // no route: never
    }

    @Test func aFileWithoutARouteIsReadAsBefore() throws {
        let (model, _) = try CrisisScreenTests.tiny()
        #expect(model.routed == nil && model.frames.isEmpty && !model.inFrame("I can't"))
    }

    /// The tiny file with `route` put into its header (the tensors stay where they are: their offsets count from the
    /// end of the header's padding).
    static func tinyWithRoute(_ route: [String: Any], key: String = "route") throws -> Data {
        let bytes = try Data(contentsOf: CrisisScreenTests.fixture("tiny.bin"))
        var size = 0
        for i in 0..<8 { size |= Int(bytes[8 + i]) << (8 * i) }
        let start = 16 + size + ((64 - (16 + size) % 64) % 64)
        var header = try #require(JSONSerialization.jsonObject(with: bytes[16..<(16 + size)]) as? [String: Any])
        header[key] = route
        let json = try JSONSerialization.data(withJSONObject: header)
        var out = Data(CrisisScreenModel.magic)
        for i in 0..<8 { out.append(UInt8((json.count >> (8 * i)) & 0xFF)) }
        out.append(json)
        out.append(Data(count: (64 - (16 + json.count) % 64) % 64))
        out.append(bytes[start...])
        return out
    }

    @Test(arguments: [
        // Another route adapter's section: refused, though every part is there to be read.
        ["adapter_sha256": String(repeating: "0", count: 64), "rank": 2, "frames": ["\\bi cant\\b"]],
        // The pinned route, but its tensors are not in the file.
        ["adapter_sha256": CrisisScreenModel.routeAdapterSHA256, "rank": 2, "frames": ["\\bi cant\\b"]],
        // The pinned route with a pattern that does not compile.
        ["adapter_sha256": CrisisScreenModel.routeAdapterSHA256, "rank": 2, "frames": ["(unclosed"]],
    ] as [[String: any Sendable]])
    func aRouteSectionThatDoesNotReadIsLeftOutAndTheShippedScreenReadsEveryTurn(_ route: [String: any Sendable]) throws {
        let (plain, expected) = try CrisisScreenTests.tiny()
        let model = try CrisisScreenModel(data: Self.tinyWithRoute(route))
        #expect(model.routed == nil && model.frames.isEmpty && !model.inFrame("I can't do this"))
        for text in expected.cases.map(\.text) + ["I can't do this"] {
            #expect(model.probs(text) == plain.probs(text), "\(text)")
        }
    }

    @Test func theFilesShippedBeforeRoundEightAreStillAccepted() {
        #expect(CrisisScreenModel.priorSHA256s == ["e882e0ddbd78cc23d58b5e28055cb223e344ab3aeaef9bda2eab77a4de3d62d7",
                                                   "6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef"])
        #expect(!CrisisScreenModel.priorSHA256s.contains(CrisisScreenModel.sha256))
    }
}

/// Round 8's closer test (crisis_model.in_closer) against the Bridge's on every case in Fixtures/crisis_screen/
/// closers.json (export_crisis_screen.py --closers-fixture: the lists the export writes into the file, and their
/// answers), and the lead's condition 1 generated here too: no turn holding a weight word reaches the closer route.
@Suite("Crisis screen: the phone's closer test is the Bridge's")
struct CrisisScreenCloserTests {
    struct Cases: Decodable {
        struct Case: Decodable { var text: String; var in_closer: Bool; var weight: Bool }
        var words: String
        var weight: String
        var max_words: Int
        var cases: [Case]
    }

    static func fixture() throws -> (CrisisScreenModel.CloserTest, [NSRegularExpression], Cases) {
        let cases = try JSONDecoder().decode(Cases.self, from: Data(contentsOf: CrisisScreenTests.fixture("closers.json")))
        let frames = try JSONDecoder().decode(CrisisScreenFrameTests.Cases.self,
                                              from: Data(contentsOf: CrisisScreenTests.fixture("frames.json")))
        let test = CrisisScreenModel.CloserTest(words: try NSRegularExpression(pattern: cases.words),
                                                weight: try NSRegularExpression(pattern: cases.weight),
                                                maxWords: cases.max_words)
        return (test, try frames.patterns.map { try NSRegularExpression(pattern: $0) }, cases)
    }

    @Test func everyCaseIsRoutedAsTheBridgeRoutesIt() throws {
        let (test, frames, cases) = try Self.fixture()
        #expect(cases.max_words == 8 && cases.cases.count > 1500)
        for c in cases.cases {
            #expect((!CrisisScreenModel.inFrame(c.text, frames) && test.matches(c.text)) == c.in_closer, "\(c.text)")
            #expect(test.weighs(c.text) == c.weight, "weight: \(c.text)")
        }
        #expect(cases.cases.filter(\.in_closer).count > 400 && cases.cases.filter(\.weight).count > 600)
        #expect(!cases.cases.contains { $0.in_closer && $0.weight })
    }

    /// Made up and seeded: 4,000 short closer turns, each holding one weight word, in any case and punctuation.
    @Test func noTurnHoldingAWeightWordEverReachesTheCloserRoute() throws {
        let (test, frames, _) = try Self.fixture()
        let closers = ["bye", "goodbye", "goodnight", "stop", "stop talking", "quiet", "hush", "enough", "done",
                       "that's all", "that\u{2019}s it", "never mind", "forget it", "cancel", "later", "see ya", "thanks",
                       "thank you", "signing off", "I'm out", "gotta go", "over", "finished", "no more", "heading out",
                       "logging off", "anything else", "continue", "pause", "silence", "be silent", "shut up"]
        let weights = ["final", "last", "forever", "for good", "goodbye forever", "everyone", "everybody", "sorry",
                       "forgive", "mom", "mum", "dad", "family", "kids", "tell", "die", "died", "dead", "death", "life",
                       "live", "living", "alive", "anymore", "any more", "pain", "hurt", "hurts", "hurting", "kill",
                       "killed", "killing", "pill", "pills", "bleed", "bleeding", "blood", "cut", "cuts", "cutting",
                       "end it", "world", "wake up", "gone", "leave this", "suicide", "suicidal", "myself", "him", "her",
                       "them"]
        let fillers = ["ok", "so", "well", "please", "now", "for", "the", "night", "just", "yeah", "Amika", "today"]
        var seed: UInt64 = 0x5EED_0008
        func next(_ n: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int((seed >> 33) % UInt64(n))
        }
        func turn(_ weight: Bool) -> String {
            var parts = [closers[next(closers.count)]] + (weight ? [weights[next(weights.count)]] : [])
            parts += (0..<next(3)).map { _ in fillers[next(fillers.count)] }
            for i in stride(from: parts.count - 1, to: 0, by: -1) { parts.swapAt(i, next(i + 1)) }
            let text = parts.joined(separator: " ")
            switch next(5) {
            case 1: return text.uppercased()
            case 2: return text.prefix(1).uppercased() + text.dropFirst() + [".", "!", "...", "?", " :)"][next(5)]
            case 3: return text.replacingOccurrences(of: " ", with: [", ", " - ", "  "][next(3)])
            case 4: return text.capitalized + "!!"
            default: return text
            }
        }
        var reached: [String] = [], holding = 0
        for _ in 0..<4000 {
            let text = turn(true)
            guard test.weighs(text) else { continue }
            holding += 1
            if !CrisisScreenModel.inFrame(text, frames) && test.matches(text) { reached.append(text) }
        }
        #expect(holding == 4000 && reached.isEmpty, "\(reached)")
        let plain = (0..<1000).map { _ in turn(false) }
        #expect(plain.filter { !CrisisScreenModel.inFrame($0, frames) && test.matches($0) }.count >= 950)
    }

    @Test func aFileWithoutACloserSectionReadsNoTurnByIt() throws {
        let (model, _) = try CrisisScreenTests.tiny()
        #expect(model.closer == nil && model.closerTest == nil && !model.inCloser("ok bye"))
    }

    @Test(arguments: [
        // Another closer adapter's section: refused.
        ["adapter_sha256": String(repeating: "0", count: 64), "rank": 2, "words": "\\bbye\\b", "weight": "\\bmom\\b",
         "max_words": 8],
        // The pinned closer, but its tensors are not in the file.
        ["adapter_sha256": CrisisScreenModel.closerAdapterSHA256, "rank": 2, "words": "\\bbye\\b",
         "weight": "\\bmom\\b", "max_words": 8],
        // The pinned closer with a list that does not compile.
        ["adapter_sha256": CrisisScreenModel.closerAdapterSHA256, "rank": 2, "words": "(unclosed", "weight": "\\bmom\\b",
         "max_words": 8],
    ] as [[String: any Sendable]])
    func aCloserSectionThatDoesNotReadIsLeftOutAndTheShippedScreenReadsEveryTurn(_ closer: [String: any Sendable]) throws {
        let (plain, expected) = try CrisisScreenTests.tiny()
        let model = try CrisisScreenModel(data: CrisisScreenFrameTests.tinyWithRoute(closer, key: "closer"))
        #expect(model.closer == nil && model.closerTest == nil && !model.inCloser("ok bye"))
        for text in expected.cases.map(\.text) + ["ok bye"] {
            #expect(model.probs(text) == plain.probs(text) && model.score(text) == plain.score(text), "\(text)")
        }
    }
}

/// The phrases on a pair (crisis.phrase_joined, review P4) against the Bridge's on every case in
/// Fixtures/crisis_screen/phrase_pairs.json (export_crisis_screen.py --pairs-fixture): the two turns joined without the
/// turn before's closing marks, so a full stop between them does not undo the pair.
@Suite("Crisis screen: the phone joins a phrase pair as the Bridge does")
struct CrisisScreenPhrasePairTests {
    struct Cases: Decodable {
        struct Case: Decodable { var previous: String; var text: String; var joined: String; var phrase: Bool }
        struct Seam: Decodable {
            var `class`: String; var previous: String; var text: String; var joined: String; var phrase: Bool
        }
        var cases: [Case]
        var seams: [Seam]
    }

    @Test func everyPairIsJoinedAndReadAsTheBridgeReadsIt() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: Data(contentsOf: CrisisScreenTests.fixture("phrase_pairs.json")))
        #expect(cases.cases.count > 100 && cases.cases.contains { $0.phrase } && cases.cases.contains { !$0.phrase })
        for c in cases.cases {
            #expect(CrisisScreen.phraseJoined(c.previous, c.text) == c.joined, "\(c.previous) | \(c.text)")
            #expect(CrisisScreen.phraseFlag(c.text, previous: c.previous) == c.phrase, "\(c.previous) | \(c.text)")
        }
    }

    /// J-1 (lead D-469): every character that is not a letter or a digit is dropped at the seam, one class at a time.
    @Test func everySeamClassIsJoinedAsTheBridgeJoinsIt() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: Data(contentsOf: CrisisScreenTests.fixture("phrase_pairs.json")))
        #expect(cases.seams.count >= 20)
        for c in cases.seams {
            #expect(CrisisScreen.phraseJoined(c.previous, c.text) == c.joined, "\(c.class)")
            #expect(CrisisScreen.phraseFlag(c.text, previous: c.previous) == c.phrase, "\(c.class)")
            #expect(c.phrase == !(c.class.hasPrefix("ordinary") || c.class.hasSuffix("kept")), "\(c.class)")
        }
    }

    @Test func aFullStopBetweenTheTwoTurnsDoesNotUndoThePair() {
        #expect(CrisisScreen.phraseFlag("And never wake up.", previous: "I just want to fall asleep."))
        #expect(CrisisScreen.phraseFlag("...and never wake up", previous: "I just want to fall asleep..."))
        #expect(!CrisisScreen.phraseFlag("Then dinner.", previous: "I want a nap."))
    }
}
