import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, true-word round 2e blind round: the stranger's set through the Swift port, written out for
/// compare.py to hold against deed_care.py's. AMIKA_2E_DIR holds cases.json and ids.json (run_py.py); swift.json is
/// written there. Copy into true-word's AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: true-word 2e blind round, the Swift port", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_2E_DIR"] != nil))
struct FableRound2eBlindTests {
    struct Case: Decodable { let key: String, his: String, text: String, sentences: [String], acted: Bool }
    struct Message: Decodable { let id: String, text: String }
    struct Out: Encodable { var whole: String, fired: Bool, stream: String, sfired: Bool, tones: [String] }
    struct All: Encodable { var res: [String: Out], gates: [String: String?], lives: [String: String?] }

    @Test func theSetThroughSwift() throws {
        let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["AMIKA_2E_DIR"]!)
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: dir.appendingPathComponent("cases.json")))
        let messages = try JSONDecoder().decode([Message].self, from: Data(contentsOf: dir.appendingPathComponent("ids.json")))
        var all = All(res: [:], gates: [:], lives: [:])
        for c in cases {
            let signal = DeedSignal(actedNow: c.acted, turn: 1)
            let (whole, fired) = DeedCare.check(c.his, hers: [BrainSegment(c.text, "casual_neutral")], signal: signal)
            let turn = DeedTurn(his: c.his, signal: signal)
            var said: [BrainSegment] = [], sfired = false
            for s in c.sentences {
                let (out, did) = DeedCare.repair([BrainSegment(s, "casual_neutral")], his: c.his, turn: turn)
                said += out; sfired = sfired || did
            }
            let (tail, did) = DeedCare.finish(turn)
            said += tail; sfired = sfired || did
            all.res[c.key] = Out(whole: whole.map(\.text).joined(separator: " "), fired: fired,
                                 stream: said.map(\.text).joined(separator: " "), sfired: sfired, tones: whole.map(\.tone))
        }
        for m in messages {
            all.gates[m.id] = DeedCare.gate(m.text)
            all.lives[m.id] = DeedCare.liveTopic2b(m.text)
        }
        try JSONEncoder().encode(all).write(to: dir.appendingPathComponent("swift.json"))
        #expect(all.res.count == cases.count)
    }
}
