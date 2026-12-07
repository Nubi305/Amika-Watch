import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, true-word round 2i: which turns are held until whole. For every line, story's reader and the
/// inbox reader (BrainStoryCare.asksHisInbox), written out for the Python side to be compared with.
/// AMIKA_2I_LINES=<json {id: text}> AMIKA_2I_OUT=<file>
@Suite("Fable: true-word 2i, held turns")
struct FableRound2iHeldTests {
    @Test func everyLine() throws {
        guard let path = ProcessInfo.processInfo.environment["AMIKA_2I_LINES"],
              let out = ProcessInfo.processInfo.environment["AMIKA_2I_OUT"] else { return }
        let lines = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        var result: [String: [Bool]] = [:]
        for (id, text) in lines {
            result[id] = [BrainStoryCare.asksHisLife(text), BrainStoryCare.asksHisInbox(text)]
        }
        try JSONEncoder().encode(result).write(to: URL(fileURLWithPath: out))
        #expect(result.count == lines.count)
    }
}
