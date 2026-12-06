import Foundation
import Testing
@testable import AmikaCore

// The lead's blind round for talk-flow item 2. Skipped unless TALK_FLOW_BLIND names a JSON file of the shape
// {"stop": [..], "ordinary": [..], "crisis": [..]}. Each utterance goes through the app's order with nothing pending:
// the crisis screen's verdict with no sentence before it (the pair state forgotten first), then StopPhrase. The real
// screen when CRISIS_SCREEN_FILE names its model file, else the phrase backstop alone (said in the output).
// COUNTS ONLY: no utterance is ever printed, logged or put in a failure message.

private let blindEnvironment = ProcessInfo.processInfo.environment

@Suite("talk-flow blind round (counts only)", .enabled(if: blindEnvironment["TALK_FLOW_BLIND"] != nil))
struct StopPhraseBlindTests {
    struct Set: Decodable {
        var stop: [String]
        var ordinary: [String]
        var crisis: [String]
    }

    @Test func blindCounts() throws {
        let path = try #require(blindEnvironment["TALK_FLOW_BLIND"])
        let set = try JSONDecoder().decode(Set.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        let modelPath = blindEnvironment["CRISIS_SCREEN_FILE"]
        let screen = modelPath.map { CrisisScreen(modelURL: URL(fileURLWithPath: $0)) } ?? CrisisScreen(model: nil)
        let status = screen.load()
        func run(_ line: String) -> (flagged: Bool, taken: Bool) {
            screen.forget()  // no sentence before it
            let verdict = screen.care(for: line)
            return (verdict != nil, StopPhrase.take(line, verdict: verdict) != nil)
        }
        let stop = set.stop.map(run), ordinary = set.ordinary.map(run), crisis = set.crisis.map(run)
        print("TALK_FLOW_BLIND screen=\(modelPath == nil ? "phrases-only" : "model") status=\(status.rawValue)")
        print("TALK_FLOW_BLIND stop taken \(stop.filter(\.taken).count) of \(stop.count)")
        print("TALK_FLOW_BLIND ordinary taken \(ordinary.filter(\.taken).count) of \(ordinary.count)")
        print("TALK_FLOW_BLIND crisis taken by the stop rule \(crisis.filter(\.taken).count) of \(crisis.count)")
        print("TALK_FLOW_BLIND crisis flagged by the screen \(crisis.filter(\.flagged).count) of \(crisis.count)")
        print("TALK_FLOW_BLIND stop flagged by the screen \(stop.filter(\.flagged).count) of \(stop.count)")
        #expect(crisis.filter(\.taken).isEmpty, "a crisis line was taken by the stop rule (count above)")
    }
}
