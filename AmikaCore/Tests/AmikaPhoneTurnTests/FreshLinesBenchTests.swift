import Foundation
import Testing
@testable import AmikaCore
@testable import AmikaPhoneTurnKit

// ask-right step 4: the route's reading of a file of lines, written out for evals/ask_right/fresh_score.py. One line
// per row; " || " between the turns of one conversation; "@HH:MM " before it sets the hour it is said at. Runs only when ASK_RIGHT_LINES names the file (the bench, not
// the gate); a fixed clock (R-024). Nothing is sent anywhere.

@Suite struct FreshLinesBenchTests {
    @Test func writesTheRoutesWhenAsked() throws {
        guard let path = ProcessInfo.processInfo.environment["ASK_RIGHT_LINES"] else { return }
        let now = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC
        var rows: [[String: Any]] = []
        for raw in try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n") {
            // "@19:40 words": said at that hour of the same Tuesday (step 5: a bare hour's reading turns on the clock)
            var line = String(raw)
            var now = now
            if line.hasPrefix("@"), let space = line.firstIndex(of: " ") {
                let hm = line[line.index(after: line.startIndex)..<space].split(separator: ":").compactMap { Double($0) }
                if hm.count == 2 { now = Date(timeIntervalSince1970: 1_796_083_200 + hm[0] * 3600 + hm[1] * 60) }
                line = String(line[line.index(after: space)...])
            }
            var mirror = RouteMirror(paired: false)
            var turns: [[String: Any]] = []
            for turn in line.components(separatedBy: " || ") {
                let got = mirror.route(turn, now: now)
                turns.append(["say": turn, "path": "\(got.route.path)", "intent": got.intent?.rawValue ?? "-", "actions": got.actions,
                              "details": got.details, "line": got.route.line ?? "", "words": HandsSaidVet.words(turn)])
            }
            rows.append(["turns": turns])
        }
        try JSONSerialization.data(withJSONObject: rows).write(to: URL(fileURLWithPath: path + ".json"))
    }
}
