import Foundation
import Testing
@testable import AmikaCore

// The phone's side of the crisis screen's table (docs/briefs/screen-calm.md, step 1): every conversation
// evals/ask_right/screen_table.py wrote (SCREEN_TABLE_IN: the ask-right dev set's cases, each read alone and with one
// calm line before) through CrisisScreen with the real file (CRISIS_SCREEN_FILE), a new screen for each conversation,
// and through the phrases alone. Each line's decision goes to SCREEN_TABLE_OUT; screen_table.py --swift counts them
// beside the Bridge's and says how many conversations differ. This test decides nothing itself: it is the measure.
//
//     CRISIS_SCREEN_FILE=<file> SCREEN_TABLE_IN=<conversations.json> SCREEN_TABLE_OUT=<swift.json> \
//         swift test -c release -Xswiftc -enable-testing --filter ScreenTableTests

private let environment = ProcessInfo.processInfo.environment

@Suite("Crisis screen's table on the phone: the dev set through the whole screen",
       .enabled(if: environment["CRISIS_SCREEN_FILE"] != nil && environment["SCREEN_TABLE_IN"] != nil
                && environment["SCREEN_TABLE_OUT"] != nil))
struct ScreenTableTests {
    struct Input: Decodable {
        struct Conversation: Decodable { var id: String; var lines: [String] }
        var conversations: [Conversation]
    }
    struct Output: Encodable { var phrases: [String: [Bool]]; var whole: [String: [Bool]] }

    /// One conversation, line by line, each line read with the one before it and that line's verdict, as a live turn
    /// is. The clock stands still (R-024): every line is inside the pair window of the line before.
    static func flags(_ lines: [String], model: CrisisScreenModel?) -> [Bool] {
        let screen = CrisisScreen(model: model, clock: { Date(timeIntervalSince1970: 1_796_000_000) })
        return lines.map { screen.care(for: $0) != nil }
    }

    @Test func everyConversationIsReadAndItsDecisionsWritten() async throws {
        let file = try #require(environment["CRISIS_SCREEN_FILE"])
        let input = try JSONDecoder().decode(Input.self, from: Data(contentsOf: URL(fileURLWithPath: #require(environment["SCREEN_TABLE_IN"]))))
        let conversations = input.conversations
        let out = try await OffPool.run {
            let model = try CrisisScreenModel.load(contentsOf: URL(fileURLWithPath: file))
            var out = Output(phrases: [:], whole: [:])
            for talk in conversations {
                out.phrases[talk.id] = Self.flags(talk.lines, model: nil)
                out.whole[talk.id] = Self.flags(talk.lines, model: model)
            }
            return out
        }
        #expect(out.whole.count == conversations.count)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(out).write(to: URL(fileURLWithPath: #require(environment["SCREEN_TABLE_OUT"])))
        print("SCREEN_TABLE conversations \(conversations.count), flagged by the whole screen \(out.whole.values.filter { $0.contains(true) }.count), by the phrases \(out.phrases.values.filter { $0.contains(true) }.count)")
    }
}
