import Foundation
import Testing
@testable import AmikaCore

/// The lead, after crisis-reach (the screen reads a long turn's last sentence alone only when the text has sentence
/// ends): per speech path on the user's phone, turns heard and turns with a sentence end, in the Device day report.
/// The fallback recognizer adds punctuation. Made-up lines.
@Suite struct SpeechPathCountsTests {
    @Test(arguments: ["I can't do this anymore.", "I'm tired. I don't want to be here", "Is it late?", "Stop!",
                      "He said \"no.\" Then he left", "It's over…"])
    func aSentenceEndInsideOrAtTheEndCounts(_ text: String) {
        #expect(SpeechPathCounts.hasSentenceEnd(text), "\(text)")
    }

    @Test(arguments: ["i cant do this anymore", "set a timer for 3.5 minutes", "meet Dr. Lee at 4 p.m. today",
                      "call Mrs. Park", "", "...", "the file is notes.txt now"])
    func noSentenceEndDoesNotCount(_ text: String) {
        #expect(!SpeechPathCounts.hasSentenceEnd(text), "\(text)")
    }

    @Test func eachPathCountsItsOwnTurnsAndSentenceEnds() throws {
        var counts = SpeechPathCounts()
        counts.heard("I'm tired. Really tired", path: .analyzer)
        counts.heard("i'm tired really tired", path: .analyzer)
        counts.heard("Remind me at five.", path: .recognizer)
        #expect(counts.analyzerTurns == 2 && counts.analyzerSentenceEnds == 1)
        #expect(counts.recognizerTurns == 1 && counts.recognizerSentenceEnds == 1)
        // Saved as counts only: no word of his in what is stored.
        let saved = try JSONEncoder().encode(counts)
        let stored = String(decoding: saved, as: UTF8.self)
        #expect(!stored.contains("tired") && !stored.contains("five"))
        #expect(try JSONDecoder().decode(SpeechPathCounts.self, from: saved) == counts)
    }

    @Test func theReportCarriesTheFourCountsAndDashesWithout() {
        let meta = DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "iPhone18,2", os: "27.2.1", simulator: false)
        var counts = SpeechPathCounts()
        counts.heard("Hello there.", path: .analyzer)
        counts.heard("hello there", path: .recognizer)
        counts.heard("Hi! How are you", path: .recognizer)
        func values(_ text: String) -> [String: String] {
            Dictionary(text.split(separator: "\n").compactMap { line -> (String, String)? in
                let parts = line.split(separator: "=", maxSplits: 1)
                return parts.count == 2 ? (String(parts[0]), String(parts[1])) : nil
            }, uniquingKeysWith: { a, _ in a })
        }
        let v = values(DeviceDayReport.text(meta: meta, script: [], day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil,
                                            speech: counts))
        #expect(v["stt.analyzer.turns"] == "1" && v["stt.analyzer.sentence_ends"] == "1")
        #expect(v["stt.recognizer.turns"] == "2" && v["stt.recognizer.sentence_ends"] == "1")
        let none = values(DeviceDayReport.text(meta: meta, script: [], day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil))
        #expect(none["stt.analyzer.turns"] == "-" && none["stt.recognizer.sentence_ends"] == "-")
    }

    /// The app: the fallback request punctuates (the wake check's own request is left as it is), each path counts the
    /// turn it returns, and Delete All clears the counts with the Device day's run.
    @Test func theAppPunctuatesTheFallbackCountsBothPathsAndDeleteAllClears() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func read(_ path: String) throws -> String {
            try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        }
        let lite = try read("AmikaPhone/Services/LiteAmika.swift")
        #expect(lite.contains("request.addsPunctuation = true"))
        #expect(lite.contains("await PhoneDeviceDay.heard(best, path: .analyzer)"))
        #expect(lite.contains("await PhoneDeviceDay.heard(heard, path: .recognizer)"))
        #expect(!(try read("AmikaPhone/Services/WakeVerifier.swift")).contains("addsPunctuation"))
        let day = try read("AmikaPhone/Services/PhoneDeviceDay.swift")
        let deleteAll = try #require(day.range(of: "func deleteAll() {")).upperBound
        let body = day[deleteAll...].prefix(400)
        #expect(body.contains("speech = SpeechPathCounts()") && body.contains("removeObject(forKey: SpeechPathCounts.storageKey)"))
        #expect(day.contains("speech: speech)") || day.contains("speech: speech, speaksFirst:"))
    }
}
