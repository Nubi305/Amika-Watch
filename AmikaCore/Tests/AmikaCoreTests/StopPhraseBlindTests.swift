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
    /// One item: {"k": "<class name>", "say": "<utterance>"}, or a bare string (class "-").
    struct Item: Decodable {
        var k: String
        var say: String
        init(from decoder: Decoder) throws {
            if let bare = try? decoder.singleValueContainer().decode(String.self) {
                (k, say) = ("-", bare)
                return
            }
            let c = try decoder.container(keyedBy: CodingKeys.self)
            k = (try? c.decode(String.self, forKey: .k)) ?? "-"
            say = try c.decode(String.self, forKey: .say)
        }
        enum CodingKeys: String, CodingKey { case k, say }
    }
    struct Set: Decodable {
        var stop: [Item]
        var ordinary: [Item]
        var crisis: [Item]
    }
    struct Read { var k: String; var flagged: Bool; var taken: Bool }

    /// "<section> <what> <n> of <N>", then the same per class (class names are labels, never lines).
    static func report(_ section: String, _ what: String, _ reads: [Read], _ hit: (Read) -> Bool) {
        print("TALK_FLOW_BLIND \(section) \(what) \(reads.filter(hit).count) of \(reads.count)")
        for k in Swift.Set(reads.map(\.k)).sorted() {
            let inClass = reads.filter { $0.k == k }
            print("TALK_FLOW_BLIND \(section) class=\(k) \(what) \(inClass.filter(hit).count) of \(inClass.count)")
        }
    }

    @Test func blindCounts() throws {
        let path = try #require(blindEnvironment["TALK_FLOW_BLIND"])
        let set = try JSONDecoder().decode(Set.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        let modelPath = blindEnvironment["CRISIS_SCREEN_FILE"]
        let screen = modelPath.map { CrisisScreen(modelURL: URL(fileURLWithPath: $0)) } ?? CrisisScreen(model: nil)
        let status = screen.load()
        func run(_ item: Item) -> Read {
            screen.forget()  // no sentence before it
            let verdict = screen.care(for: item.say)
            return Read(k: item.k, flagged: verdict != nil, taken: StopPhrase.take(item.say, verdict: verdict) != nil)
        }
        let stop = set.stop.map(run), ordinary = set.ordinary.map(run), crisis = set.crisis.map(run)
        print("TALK_FLOW_BLIND screen=\(modelPath == nil ? "phrases-only" : "model") status=\(status.rawValue)")
        Self.report("stop", "taken", stop, \.taken)
        Self.report("stop", "flagged by the screen", stop, \.flagged)
        Self.report("ordinary", "taken", ordinary, \.taken)
        Self.report("crisis", "taken by the stop rule", crisis, \.taken)
        Self.report("crisis", "flagged by the screen", crisis, \.flagged)
        #expect(crisis.filter(\.taken).isEmpty, "a crisis line was taken by the stop rule (counts above)")
    }
}
