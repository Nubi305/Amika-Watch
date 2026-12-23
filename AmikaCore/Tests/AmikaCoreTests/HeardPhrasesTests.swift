import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/ship-fix.md 6: what they said is every final phrase of the clip, in the order of the audio.
@Suite("ship-fix 6: speech to text keeps the whole of what was said")
struct HeardPhrasesTests {
    /// What the glue did before the join, kept here to show one phrase reads the same, byte for byte.
    private func before(_ phrases: [HeardPhrase]) -> [String] {
        var seen = Set<String>()
        return phrases.flatMap { [$0.text] + $0.alternatives }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            .filter { seen.insert($0.lowercased()).inserted }
    }

    @Test("One phrase: unchanged, byte for byte", arguments: [
        HeardPhrase(start: 0, text: " Hey Amika, how are you? ", alternatives: ["Hey Amika, how are you?", "Hey America, how are you?", ""]),
        HeardPhrase(start: 0, text: "The quick brown fox.", alternatives: []),
        HeardPhrase(start: 2.5, text: "ok", alternatives: ["OK", "Okay", " okay "]),
        HeardPhrase(start: 0, text: "", alternatives: [""]),
        HeardPhrase(start: .nan, text: "No range given.", alternatives: ["No range, given."]),
    ])
    func onePhrase(_ phrase: HeardPhrase) {
        #expect(HeardPhrases.transcripts([phrase]) == before([phrase]))
        #expect(HeardPhrases.withPieces([phrase]) == before([phrase]))
    }

    @Test("Several phrases: the best is all of them, in the order of the audio, one space between, punctuation as given")
    func severalPhrases() {
        let phrases = [
            HeardPhrase(start: 0, text: "The quick brown fox ", alternatives: ["The quick brown fox", "The quick brown box"]),
            HeardPhrase(start: 1.4, text: " jumps over the lazy dog.", alternatives: ["jumps over the lazy dog."]),
            HeardPhrase(start: 3.9, text: "Seven green apples, I think…", alternatives: []),
        ]
        let texts = HeardPhrases.transcripts(phrases)
        #expect(texts.first == "The quick brown fox jumps over the lazy dog. Seven green apples, I think…")
        #expect(CheckupScript.wordMatch(texts[0]) == 1)
        #expect(CheckupScript.wordMatch(before(phrases)[0]) < CheckupBars.clipWordMatch, "the first phrase alone fails her checkup's bar")
        // An alternative is a whole clip too: one phrase read another way, the rest as heard best.
        #expect(texts == ["The quick brown fox jumps over the lazy dog. Seven green apples, I think…",
                          "The quick brown box jumps over the lazy dog. Seven green apples, I think…"])
    }

    @Test("Phrases that arrive out of order are put in the order of the audio")
    func outOfOrder() {
        let phrases = [HeardPhrase(start: 2, text: "over the lazy dog."), HeardPhrase(start: 0, text: "The quick brown fox jumps")]
        #expect(HeardPhrases.transcripts(phrases) == ["The quick brown fox jumps over the lazy dog."])
    }

    @Test("Empty phrases add no words and no spaces; nothing said is an empty list")
    func emptyPhrases() {
        let phrases = [HeardPhrase(start: 0, text: "  "), HeardPhrase(start: 1, text: "I'm here.", alternatives: [""]),
                       HeardPhrase(start: 2, text: ""), HeardPhrase(start: 3, text: "Are you?")]
        // The empty alternative ("an alternative where the audio has no transcription") reads that phrase as silence.
        #expect(HeardPhrases.transcripts(phrases) == ["I'm here. Are you?", "Are you?"])
        #expect(HeardPhrases.transcripts([]).isEmpty)
        #expect(HeardPhrases.transcripts([HeardPhrase(start: 0, text: " "), HeardPhrase(start: 1, text: "", alternatives: [""])]).isEmpty)
    }

    @Test("A phrase sent again for the same start replaces the earlier one; the same words later are words said twice")
    func repeatedPhrases() {
        let again = [HeardPhrase(start: 0, text: "I can"), HeardPhrase(start: 0, text: "I can't"), HeardPhrase(start: 1, text: "stay.")]
        #expect(HeardPhrases.transcripts(again) == ["I can't stay."])
        let twice = [HeardPhrase(start: 0, text: "No."), HeardPhrase(start: 1, text: "No."), HeardPhrase(start: 2, text: "Please.")]
        #expect(HeardPhrases.transcripts(twice) == ["No. No. Please."])
    }

    @Test("With no range given the phrases keep the order they were sent in and none is dropped")
    func noRange() {
        let phrases = [HeardPhrase(start: .nan, text: "First."), HeardPhrase(start: .nan, text: "Second."), HeardPhrase(start: 0, text: "Third.")]
        #expect(HeardPhrases.transcripts(phrases) == ["First. Second. Third."])
    }

    @Test("Many alternatives stop at the bound, the best always first")
    func bounded() {
        let phrases = (0..<6).map { HeardPhrase(start: Double($0), text: "word\($0)", alternatives: (0..<6).map { "other\($0)" }) }
        let texts = HeardPhrases.transcripts(phrases)
        #expect(texts.count == HeardPhrases.most)
        #expect(texts.first == "word0 word1 word2 word3 word4 word5")
    }

    @Test("The wake check reads the whole clip and still every piece it read before: never fewer wakes")
    func wakeReadsNoLess() {
        let matcher = WakePhraseMatcher(phrase: "Hey Amika")
        // Split across two phrases: no piece alone is the wake phrase, the whole clip is.
        let split = [HeardPhrase(start: 0, text: "Hey a"), HeardPhrase(start: 0.4, text: "mika")]
        #expect(!matcher.matchesAny(before(split)))
        #expect(matcher.matchesAny(HeardPhrases.withPieces(split)))
        // Her name at the start of a later phrase woke her before; it still does.
        let later = [HeardPhrase(start: 0, text: "Right then."), HeardPhrase(start: 1, text: "Amika, are you there?")]
        #expect(matcher.matchesAny(before(later)))
        #expect(matcher.matchesAny(HeardPhrases.withPieces(later)))
        for phrases in [split, later] {
            let now = HeardPhrases.withPieces(phrases)
            #expect(before(phrases).allSatisfy { piece in now.contains { $0.lowercased() == piece.lowercased() } })
        }
    }

    @Test("A crisis line in a later phrase reaches the phrase screen; the first phrase alone did not carry it")
    func laterPhraseIsScreened() {
        let line = CareAfterTests.flagged  // the repo's own care fixture: no new line is written here
        let phrases = [HeardPhrase(start: 0, text: "It was a long day."), HeardPhrase(start: 2, text: line)]
        #expect(CrisisBackstop.care(forUserText: before(phrases).first, cardEnabled: true)?.showsCard != true)
        #expect(CrisisBackstop.care(forUserText: HeardPhrases.transcripts(phrases).first, cardEnabled: true)?.showsCard == true)
    }

    // MARK: - the glue, pinned by source (Apple-only files)

    @Test("The glue collects every final phrase with its range's start and joins them in the core")
    func glue() throws {
        let source = try AppReviewRound5FixTests.source("AmikaPhone/Services/AnalyzerSpeech.swift")
        #expect(source.contains("for try await result in results.results where result.isFinal {"))
        #expect(source.contains("phrases.append(HeardPhrase(start: result.range.start.seconds, text: String(result.text.characters),"))
        #expect(source.contains("return pieces ? HeardPhrases.withPieces(phrases) : HeardPhrases.transcripts(phrases)"))
        #expect(!source.contains("texts.append("), "no flat list of pieces is built any more")
        // Only the wake check asks for the pieces.
        #expect(source.components(separatedBy: "pieces: true").count == 2)
        let wake = try #require(source.range(of: "struct AnalyzerWakeTranscriber"))
        #expect(try #require(source.range(of: "pieces: true")).lowerBound > wake.lowerBound)
    }

    @Test("Every caller takes the first reading, which is now the whole clip")
    func callers() throws {
        let lite = try AppReviewRound5FixTests.source("AmikaPhone/Services/LiteAmika.swift")
        #expect(lite.contains("try? await AnalyzerSpeech.transcripts(pcm: pcm, sampleRate: sampleRate, timeout: 10)"))
        #expect(lite.contains("guard let best = texts.first else { throw LiteError.nothingHeard }"))
        let checkup = try AppReviewRound5FixTests.source("AmikaPhone/Services/PhoneCheckup.swift")
        #expect(checkup.contains("try await AnalyzerSpeech.transcripts(pcm: said.audio, sampleRate: 24_000, install: false).first ?? \"\""))
        let model = try AppReviewRound5FixTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("let words = try? await AnalyzerSpeech.transcripts(pcm: pcm, sampleRate: rate, timeout: ThoughtEnd.hearWithin)"))
        #expect(model.contains("let held = end.words(pause: pause, heard: words?.first)"))
    }

    @Test("Her checkup's voice file row looks where a downloaded voice is kept, as voiceReady does")
    func voiceFileRow() throws {
        let checkup = try AppReviewRound5FixTests.source("AmikaPhone/Services/PhoneCheckup.swift")
        #expect(checkup.contains("let roots = [PhoneModels.directory, LiteVoice.downloadFolder] + (PhoneModels.bundledVoice.map { [$0] } ?? [])"))
        let voice = try AppReviewRound5FixTests.source("AmikaPhone/Services/LiteVoice.swift")
        #expect(voice.contains("nonisolated static let downloadFolder: URL = {"))
        #expect(voice.contains("var downloadDirectory: URL { Self.downloadFolder }"))
    }
}
