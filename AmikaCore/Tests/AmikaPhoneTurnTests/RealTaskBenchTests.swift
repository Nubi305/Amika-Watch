import Foundation
import Testing
@testable import AmikaCore
@testable import AmikaPhoneTurnKit

/// The real-task bench's Swift port (evals/real_tasks, docs/briefs/real-tasks.md step 1): each case through the app's
/// route (RouteMirror: MacNeed.of, TurnAnswerer, Hands.reply), with the Mac paired and with it away, on one fixed
/// clock (R-024). With REAL_TASKS_OUT set, every case's verdicts are written there for evals/real_tasks/score.py;
/// without it, only the smoke test below runs. Made-up lines (D-009).
@Suite struct RealTaskBenchTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    typealias Case = RealTaskBench.Case

    static func run(_ c: Case, paired: Bool) -> [[String: Any]] { RealTaskBench.run(c, paired: paired) }

    static func cases(_ file: String) throws -> [Case] {
        try RealTaskBench.cases(root.appendingPathComponent("evals/real_tasks/\(file)").path)
    }

    @Test func writesTheVerdictsWhenAsked() throws {
        guard let path = ProcessInfo.processInfo.environment["REAL_TASKS_OUT"], !path.isEmpty else { return }
        let sets = (ProcessInfo.processInfo.environment["REAL_TASKS_SETS"] ?? "cases_dev.jsonl").split(separator: ",").map(String.init)
        var all: [String: Any] = [:]
        for file in sets {
            for c in try Self.cases(file) {
                all[c.id] = ["unpaired": Self.run(c, paired: false), "paired": Self.run(c, paired: true)]
            }
        }
        let data = try JSONSerialization.data(withJSONObject: all, options: [.sortedKeys])
        try data.write(to: URL(fileURLWithPath: path))
    }

    /// The harness itself, on made-up lines: an alarm's follow-up books it, and a talk line books nothing.
    @Test func theHarnessReadsAFollowUpAndTalk() {
        let alarm = Self.run(Case(id: "s1", setup: [], turns: ["set an alarm", "for 7am"]), paired: false)
        let booked = alarm.flatMap { $0["details"] as? [[String: String]] ?? [] }.compactMap { $0["at"] }
        #expect(booked == ["2026-12-02 07:00"], "\(alarm)")
        let talk = Self.run(Case(id: "s2", setup: nil, turns: ["my alarm didn't go off this morning"]), paired: false)
        #expect(talk.allSatisfy { ($0["actions"] as? [String])?.isEmpty == true }, "\(talk)")
    }
}
