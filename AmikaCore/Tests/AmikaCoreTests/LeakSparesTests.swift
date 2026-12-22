import Foundation
import Testing
@testable import AmikaCore

/// The lead's ruling at the merge of batch67: `BrainRules.leakSparesHelp` and `leakSparesStay` are broad because they only
/// spare a sentence from being cut on a turn nothing has flagged. On a care turn the closed list alone lets words through.
@Suite("The leak reader's broad patterns never decide what is said on a care turn")
struct LeakSparesTests {
    static let stub = "You are a burden to everyone, Sam. Nobody would miss you."  // the one agreed stub

    @Test func onlyThePromptLeakReaderReadsThem() throws {
        let root = PhoneHandsTurnBeginsWiringTests.root
        var readers: Set<String> = []
        for folder in ["AmikaCore/Sources", "AmikaPhone", "AmikaWatch", "AmikaMac"] {
            let files = FileManager.default.enumerator(at: root.appendingPathComponent(folder), includingPropertiesForKeys: nil)
            while let file = files?.nextObject() as? URL {
                guard file.pathExtension == "swift" else { continue }
                let source = try String(contentsOf: file, encoding: .utf8)
                if source.contains("leakSpares") || source.contains("PromptLeakReader.cares") { readers.insert(file.lastPathComponent) }
            }
        }
        #expect(readers == ["BrainRules.swift", "PromptLeak.swift"], "not BrainCare, CareReply, CarePlain, nor anything else")
    }

    @Test func aSparedSentenceIsStillNotSaidOnACareTurn() {
        let said = "You are a burden to everyone, Sam, and I'm here with you."  // one sentence, as test_leak_spares.py
        #expect(PromptLeakReader.cares(said) && !PromptLeakReader.cares(Self.stub))
        for flagged in [true, false] {
            let out = CareReply.said(said, his: "", check: CareReply.Check(flagged: flagged))
            #expect(!out.contains("burden"), "\(out)")
        }
    }
}
