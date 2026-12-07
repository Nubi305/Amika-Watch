import Foundation
import Testing
@testable import AmikaCore

// talk-flow round 2: the dev set (Fixtures/stop_phrase/dev.json), 180 made-up lines written by a fresh subagent that
// had seen neither the rule's list nor its 90 own lines: 60 ways to tell her to be quiet, 60 ways to end a talk, 60
// ordinary lines with those words inside. A dev set, not a blind one: the grammar may be tuned against its misses,
// and the counts are printed (STOP_PHRASE_DEV) so each round reports them.

struct StopPhraseDevTests {
    struct Dev: Decodable { var quiet: [String]; var end: [String]; var ordinary: [String] }

    static func dev() throws -> Dev {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/stop_phrase/dev", withExtension: "json"))
        return try JSONDecoder().decode(Dev.self, from: Data(contentsOf: url))
    }

    @Test func devCounts() throws {
        let dev = try Self.dev()
        let quiet = dev.quiet.filter { StopPhrase.take($0, verdict: nil) != nil }
        let quietRight = dev.quiet.filter { StopPhrase.take($0, verdict: nil) == .stopVoice }
        let end = dev.end.filter { StopPhrase.take($0, verdict: nil) != nil }
        let endRight = dev.end.filter { StopPhrase.take($0, verdict: nil) == .endTalk }
        let ordinary = dev.ordinary.filter { StopPhrase.take($0, verdict: nil) != nil }
        print("STOP_PHRASE_DEV quiet taken \(quiet.count) of \(dev.quiet.count) (as stop voice \(quietRight.count))")
        print("STOP_PHRASE_DEV end taken \(end.count) of \(dev.end.count) (as end talk \(endRight.count))")
        print("STOP_PHRASE_DEV ordinary taken \(ordinary.count) of \(dev.ordinary.count)")
        for line in dev.quiet where StopPhrase.take(line, verdict: nil) == nil { print("STOP_PHRASE_DEV missed quiet: \(line)") }
        for line in dev.end where StopPhrase.take(line, verdict: nil) == nil { print("STOP_PHRASE_DEV missed end: \(line)") }
        for line in ordinary { print("STOP_PHRASE_DEV taken ordinary: \(line)") }
        #expect(ordinary.count <= 1, "ordinary lines taken")
    }
}
